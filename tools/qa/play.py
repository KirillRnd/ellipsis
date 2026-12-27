"""Replay a small JSON input script through the existing Godot QA entry."""
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
QA = ROOT / "tools/qa"
MODES = ("none", "final", "selected", "video", "debug")
COMMANDS = {
    "start": "scene preset language", "goto": "scene preset",
    "click": "x y button", "hover": "x y", "drag": "x y toX toY duration button",
    "key": "key phase duration", "action": "action phase duration",
    "wait": "duration", "checkpoint": "name", "restore": "name",
}
ENUM = {"button": ("left", "right"), "phase": ("down", "up", "tap", "hold"),
        "preset": ("entry", "interactive"), "language": ("ru", "en")}


def number(value, lower, upper):
    return type(value) in (float, int) and lower <= value <= upper


def plan(data, mode):
    if mode not in MODES or type(data) is not list or not 1 <= len(data) <= 100:
        raise ValueError("Нужен массив из 1–100 шагов.")
    result = []
    for i, step in enumerate(data):
        if not isinstance(step, dict):
            raise ValueError(f"Шаг {i+1} должен быть объектом.")
        cmd = step.get("cmd")
        if not isinstance(cmd, str) or cmd not in COMMANDS or (cmd == "start") != (i == 0):
            raise ValueError(f"Шаг {i+1}. Нужен один start в начале, затем команды scene.ps1.")
        allowed = set(COMMANDS[cmd].split())
        unknown = step.keys() - allowed - {"cmd", "shot", "expect", "clip"}
        if unknown:
            raise ValueError(f"Шаг {i+1}. Неизвестные параметры {sorted(unknown)}")
        args = {"command": cmd, "timeout": 60}
        for key in allowed:
            if key not in step and key in {*ENUM, "duration"}:
                continue
            v = step.get(key)
            if key in ENUM:
                valid = v in ENUM[key]
            elif key in ("x", "toX", "y", "toY"):
                valid = number(v, 0, 1279.999 if key.lower().endswith("x") else 719.999)
            elif key == "duration":
                valid = number(v, 0, 30)
            else:
                valid = isinstance(v, str) and re.fullmatch(r"[a-zA-Z0-9_:+./ -]{1,80}", v) and v.strip()
            if not valid:
                raise ValueError(f"Шаг {i+1}. Проверьте {key}.")
            args[key] = v
        label = step.get("shot", "")
        if not isinstance(label, str) or not re.fullmatch(r"[A-Za-z0-9_-]{0,40}", label):
            raise ValueError(f"Шаг {i+1}. shot — короткое имя из латиницы, цифр, _ и -.")
        expected = step.get("expect", {})
        if not isinstance(expected, dict) or any(not re.fullmatch(r"[\w.-]+", k) for k in expected):
            raise ValueError("expect должен содержать поля статуса и ожидаемые значения.")
        if "clip" in step:
            if cmd not in ("click", "key", "hover", "action", "wait", "drag") or not number(step["clip"], 0.25, 8):
                raise ValueError(f"Шаг {i+1}. clip допустим для ввода или ожидания, 0.25–8 с.")
            if mode == "video":
                args["clipSeconds"] = step["clip"]
        args["noCapture"] = not (mode == "debug" or mode == "final" and i == len(data)-1
                                 or mode in ("selected", "video") and label)
        result.append((args, label or cmd, expected))
    if mode == "video" and not any("clipSeconds" in args for args, _, _ in result):
        raise ValueError("Для video укажите шаг с clip в секундах.")
    return result


def verify(status, expected):
    for field, value in expected.items():
        current = status
        for key in field.split("."):
            if not isinstance(current, dict) or key not in current:
                raise ValueError(f"Нет поля {field}")
            current = current[key]
        if current != value or isinstance(current, bool) != isinstance(value, bool):
            raise ValueError(f"{field} ожидалось {str(value)[:100]}, получено {str(current)[:100]}")


def sample_indices(req_id, info):
    times, end = info["times_ms"], info["length_ms"]
    if (not re.fullmatch("[a-f0-9]{32}", req_id) or not number(end, 250, 8000)
            or not 2 <= len(times) <= 260 or not all(number(t, 0, end-1) for t in times)
            or any(t >= u for t, u in zip(times, times[1:]))):
        raise ValueError("Повреждены метки времени клипа.")
    # Sample actual wall time at 30 Hz. A slow draw holds its frame until the
    # next one. ffconcat otherwise quantizes still images to 25 Hz.
    i = 0
    indices = []
    for frame in range(round(end * .03)):
        middle = (frame + .5) * 1000 / 30
        while i+1 < len(times) and times[i+1] <= middle:
            i += 1
        indices.append(i)
    return indices


def encode(folder, target, req_id, info):
    frames = sample_indices(req_id, info)
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-xerror", "-f", "image2pipe", "-framerate", "30",
           "-vcodec", "mjpeg", "-i", "pipe:0", "-an",
           "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2", "-c:v", "libx264",
           "-pix_fmt", "yuv420p", "-crf", "17", "-movflags", "+faststart", str(target)]
    with tempfile.TemporaryFile(dir=folder) as source:
        for i in frames:
            source.write((folder/f"{req_id}_{i:04d}.jpg").read_bytes())
        source.seek(0)
        p = subprocess.run(cmd, stdin=source, capture_output=True, timeout=90)
    if p.returncode:
        raise ValueError("ffmpeg: " + p.stderr.decode("utf-8", "replace")[:320])


def transact(proc, options):
    proc.stdin.write(json.dumps(options) + "\n")
    proc.stdin.flush()
    line = proc.stdout.readline()
    if not line:
        raise ValueError("Сеанс прерван. Перед повтором проверьте журнал и квитанцию ввода.")
    reply = json.loads(line)
    if reply.get("ok") is not True:
        raise ValueError(str(reply.get("error", "ошибка драйвера"))[:360])
    return reply


def confirm_stop(reply, directory):
    if reply.get("forced"):
        raise ValueError("Godot остановлен принудительно после таймаута")
    if not reply.get("stopped") or reply.get("already_exited"):
        raise ValueError("Сеанс не подтвердил штатную остановку")
    # host.ps1 writes the exit code after draining both streams.
    code = directory / "exit.json"
    deadline = time.monotonic() + 3
    while time.monotonic() < deadline:
        if code.is_file():
            try:
                status = json.loads(code.read_text(encoding="utf-8-sig"))
            except json.JSONDecodeError:
                pass  # The host may still be writing the small result.
            else:
                if status.get("exit_code") != 0:
                    raise ValueError(f"Godot завершился с кодом {status.get('exit_code')}")
                return
        time.sleep(.05)
    raise ValueError("Процесс не подтвердил код завершения")


def play(steps, session, out):
    shell = shutil.which("pwsh") or shutil.which("powershell.exe")
    if sys.platform != "win32" or not shell:
        raise ValueError("Требуется PowerShell на Windows.")
    if any("clipSeconds" in req for req, _, _ in steps) and not shutil.which("ffmpeg"):
        raise ValueError("Для video требуется ffmpeg в PATH.")
    directory = QA / "sessions" / session
    shots = directory / "captures"
    records = []
    clips = []
    error = ""
    out.mkdir(parents=True, exist_ok=False)
    print("Сеанс", session, "·", out.relative_to(ROOT), flush=True)
    with subprocess.Popen([shell, "-NoProfile", "-NonInteractive", "-File", str(QA/"play_bridge.ps1"), session],
                          cwd=ROOT, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          text=True, encoding="utf-8") as proc:
        try:
            for i, (options, label, expected) in enumerate(steps, 1):
                prefix = f"{i:02d}-{label}"
                reply = transact(proc, options)
                status = reply["status"]
                record = {k: status[k] for k in ("scene", "at", "hand", "hover", "tutorial", "dialogue",
                                                 "overlay", "placed_count", "pointer") if k in status}
                record.update(id=reply["id"], step=i, command=options["command"])
                records.append(record)
                if not options["noCapture"]:
                    frame = Path(reply["capture"]["frame"]).resolve()
                    if not reply["capture"]["fresh"] or frame.parent != shots.resolve() or frame.suffix != ".jpg":
                        raise ValueError("Нет свежего кадра.")
                    record["frame"] = prefix + ".jpg"
                    shutil.copyfile(frame, out/record["frame"])
                if "clipSeconds" in options:
                    info = reply["clip"]
                    clips.append((prefix, reply["id"], info, record))
                verify(status, expected)
                record["checked"] = list(expected)
        except (ValueError, KeyError, OSError) as exc:
            error = f"Шаг {i} ({label}): {exc}"
        finally:
            # Closing the input pipe lets the bridge stop only its own session.
            # Do not retry an uncertain input or launch a replacement session.
            if not error:
                try:
                    confirm_stop(transact(proc, {"command": "stop"}), directory)
                except (ValueError, OSError) as exc:
                    error = str(exc)
            proc.stdin.close()
    if proc.returncode and not error:
        error = "Драйвер завершился с ошибкой."
    for prefix, req_id, info, record in clips:
        try:
            encode(shots, out/(prefix+".mp4"), req_id, info)
            record.update(video=prefix+".mp4", samples=len(info["times_ms"]), duration_ms=info["length_ms"])
        except (OSError, ValueError, subprocess.TimeoutExpired) as exc:
            error = (error + " " + str(exc)).strip()
    report = {"session": session, "ok": not error, "error": error, "steps": records}
    (out/"report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    if error:
        raise ValueError(error + ". Автоповтора нет.")
    print(f"Шагов {len(records)}, условий {sum(len(r['checked']) for r in records)}, "
          f"JPEG {sum('frame' in r for r in records)}, клипов {len(clips)}. Итог {records[-1].get('scene','—')}")
    return 0


def run(args):
    source = Path(args.file)
    if not source.is_file() or source.stat().st_size > 128*1024:
        raise ValueError("Укажите файл сценария JSON до 128 КиБ.")
    steps = plan(json.loads(source.read_text(encoding="utf-8-sig")), args.capture)
    session = "play_" + uuid.uuid4().hex[:12]
    return play(steps, session, ROOT/"build"/"ellipse-play"/session)


def add_commands(subparsers):
    p = subparsers.add_parser("play", help="Сценарий ввода Godot из JSON, сводка и выбранные кадры")
    p.add_argument("file", help="массив шагов, первая команда start")
    p.add_argument("--capture", choices=MODES, default="selected")
    p.set_defaults(run=run)
