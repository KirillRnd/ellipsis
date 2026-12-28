"""Export a Git snapshot, never the dirty working project, to Windows x86-64."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r"(?m)^(?:SCRIPT ERROR|ERROR):|Export failed|Failed to export")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", default="9.3")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--engine", type=Path, default=ROOT / "Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe")
    parser.add_argument("--templates", type=Path, default=Path(os.environ.get("APPDATA", "")) / "Godot/export_templates/4.7.stable")
    parser.add_argument("--prepare-only", action="store_true", help="Import an index tree or commit before tagging; do not export.")
    args = parser.parse_args()
    revision = git("rev-parse", "--verify", args.ref + "^{tree}")
    commit = None if args.prepare_only else git("rev-parse", "--verify", args.ref + "^{commit}")
    engine = args.engine.resolve(strict=True)
    # Read the version from the exact tree being built, including older tags.
    config = git("show", f"{revision}:godot/project.godot")
    match = re.search(r'^config/version="(\d+\.\d+)\.0"$', config, re.MULTILINE)
    if not match:
        raise SystemExit("Expected a major.minor.0 release in project.godot")
    release = match.group(1)
    label = "v9" if release == "9.0" else release
    title = f"Ellipse-{release}"
    notes = f"docs/releases/RELEASE_{release.replace('.', '_')}.md"
    # A development snapshot can contain the complete chapter even though its
    # project version still matches the previous public release.
    through = bool(git("ls-tree", "--name-only", revision, "godot/tests/chapter_through.gd"))
    snapshot = through and args.ref not in (label, f"refs/tags/{label}")
    if snapshot:
        label = f"chapter-{(commit or revision)[:8]}"
        title = f"Ellipse-{label}"
        notes = "docs/chapter_one_godot.md"
    extra_docs = ["docs/ellipse_gdd_v8_0.md"] if release == "8.0" else []
    out = (args.output or ROOT / "build/releases" / label).resolve()
    if out.exists():
        raise SystemExit(f"Output exists; choose a new directory (no files overwritten): {out}")
    out.mkdir(parents=True)
    source = out / "source"
    source.mkdir()
    payload = out / "Windows"
    payload.mkdir()
    logs = out / "logs"
    logs.mkdir()
    profile = out / "isolated_profile"
    templates = profile / "Godot/export_templates/4.7.stable"
    templates.mkdir(parents=True)
    for name in ("windows_release_x86_64.exe", "windows_debug_x86_64.exe"):
        shutil.copy2(args.templates / name, templates / name)
    archive = out / "source.zip"
    subprocess.run([
        "git", "archive", "--format=zip", f"--output={archive}", revision,
        "godot", notes, *extra_docs,
        "docs/v8/narrative/PROLOGUE_STORY09/r6/handoff.json",
    ], cwd=ROOT, check=True)
    with zipfile.ZipFile(archive) as bundle:
        for member in bundle.infolist():
            target = (source / member.filename).resolve()
            if not target.is_relative_to(source):
                raise RuntimeError(f"Archive escapes source directory: {member.filename}")
        bundle.extractall(source)
    env = os.environ.copy()
    env.update(APPDATA=str(profile), LOCALAPPDATA=str(profile))
    version = subprocess.check_output([str(engine), "--version"], env=env, text=True).strip()
    steps = []

    def run(name: str, command: list[str], timeout: int = 900) -> None:
        started = time.monotonic()
        result = subprocess.run(command, cwd=source, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        text = result.stdout.decode("utf-8", errors="replace")
        (logs / f"{name}.log").write_text(text, encoding="utf-8")
        step = {"name": name, "exit_code": result.returncode, "seconds": round(time.monotonic() - started, 3), "errors": bool(ERROR.search(text))}
        steps.append(step)
        (out / "steps.json").write_text(json.dumps(steps, indent=2), encoding="utf-8")
        print(json.dumps(step), flush=True)
        if result.returncode or step["errors"]:
            raise RuntimeError(f"{name} failed; inspect {logs / (name + '.log')}")

    project = str(source / "godot")
    common = [str(engine), "--headless", "--path", project]
    run("import", common + (["--import"] if through else ["--editor", "--quit"]))
    checks = ["v8_suppression_equivalence", "scene_ui_contract", "story09_binding", "story09_resume", "prologue_announcement_resume", "main_menu"]
    if (source / "godot/tests/trio_no_aim_smoke.gd").is_file():
        checks.append("trio_no_aim")
    if release == "9.3":
        checks.append("arena_shared_resonance")
    for check in checks:
        run(check, common + ["--script", f"res://tests/{check}_smoke.gd"], 120)
        if "PASS" not in (logs / f"{check}.log").read_text(encoding="utf-8"):
            raise RuntimeError(f"Missing PASS marker in {check}")
    if through or release in ("9.2", "9.3"):
        route_checks = []
        if through:
            route_checks.append(("chapter_r26_smoke", r"Chapter r26: [1-9]\d* arenas, [1-9]\d* checks, 0 failures"))
            route_checks.append(("chapter_knowledge", r"chapter_knowledge: failures=0"))
        if through or release == "9.3":
            route_checks.extend([
                ("prologue_voyage_battles", r"prologue_voyage_battles: [1-9]\d* checks, 0 failed"),
                ("leviathan_input", r"Leviathan: [1-9]\d* checks, 0 failed"),
                ("leviathan_contact", r"r26 contacts: [1-9]\d* checks, 0 failed"),
                ("prologue_voyage_route", r"voyage route [1-9]\d* checks, 0 failed"),
            ])
        route_checks.extend([
            ("chapter_handoff", r"chapter_handoff: [1-9]\d* checks, 0 failures"),
            ("violet_journey", r"violet_journey: [1-9]\d* checks, [1-9]\d* lines, 0 failures"),
            ("violet_checkpoint", r"violet checkpoint: [1-9]\d* checks, 0 failed"),
        ])
        for check, summary in route_checks:
            run(check, common + ["--fixed-fps", "30", "--script", f"res://tests/{check}.gd"], 300)
            if not re.search(summary, (logs / f"{check}.log").read_text(encoding="utf-8")):
                raise RuntimeError(f"Incomplete release check: {check}")
        if through:
            run("chapter_through", common + ["--fixed-fps", "30", "--script",
                "res://tests/chapter_through.gd", "--", "race"], 600)
            route_log = (logs / "chapter_through.log").read_text(encoding="utf-8")
            for milestone in ("arrival", "lilac", "model", "stone", "tower3", "light3", "credits"):
                if f"Прохождение {milestone} ·" not in route_log:
                    raise RuntimeError(f"Chapter route did not reach {milestone}")
    elif release == "9.0":
        run("chapter_handoff", common + ["--script", "res://tests/chapter_handoff.gd"], 120)
        run("chapter_routes", common + ["--fixed-fps", "30", "--script",
            "res://tests/chapter_routes_play.gd", "--", "full"], 300)
        handoff = (logs / "chapter_handoff.log").read_text(encoding="utf-8")
        routes = (logs / "chapter_routes.log").read_text(encoding="utf-8")
        if not re.search(r"chapter_handoff: [1-9]\d* checks, 0 failures", handoff):
            raise RuntimeError("Chapter handoff did not complete")
        # The test in the selected tree enforces its own expected total (v9: 24, 9.1: 27).
        victories = re.search(r"(?m)^Full trial victories via input: ([1-9]\d*) / \1\r?$", routes)
        summary = re.search(r"(?m)^chapter_routes_play: .*?, (\d+) trial starts, 0 failed routes\r?$", routes)
        if not victories or not summary or victories[1] != summary[1]:
            raise RuntimeError("Full chapter routes did not complete")
    if args.prepare_only:
        print(f"Prepared tree {revision}; checks passed. No export or tag created.")
        return
    exe = payload / f"{title}.exe"
    run("export", common + ["--export-release", "Windows Desktop", str(exe)])
    if not exe.is_file() or exe.stat().st_size < 10_000_000:
        raise RuntimeError("Missing or implausibly small Windows executable")
    # Isolated user://; never open or change the author's profiles.
    # Validate the actual Windows renderer/audio path. The release template's
    # dummy headless audio driver can retain an MP3 playback on forced exit;
    # that diagnostic is recorded in RELEASE_8_0, not silently treated as PASS.
    run("exe_graphical_startup", [str(exe), "--windowed", "--resolution", "1280x720", "--quit-after", "240", "--log-file", str(logs / "exe_engine.log")], 120)
    if release == "8.0":
        shutil.copy2(source / "docs/ellipse_gdd_v8_0.md", payload / "GDD-8.0.md")
    if snapshot:
        (payload / "README.txt").write_text(
            f"Эллипс · рабочая сборка первой главы\n{commit}\n\n"
            f"Запуск — {exe.name}\n"
            "Начните новую игру в свободном слоте. Существующие слоты используются и в редакторе.\n"
            "Это локальная сборка для проверки. Номер версии в меню соответствует последнему релизу.\n",
            encoding="utf-8-sig",
        )
    else:
        shutil.copy2(source / notes, payload / f"RELEASE-{release}.md")
    # A local project launcher alongside the extracted snapshot. The standalone
    # Windows download works without the repository, editor or wrapper.
    wrapper = ROOT / "tools/godot.cmd"
    if wrapper.drive.lower() == out.drive.lower():
        wrapper_path = "%~dp0" + os.path.relpath(wrapper, out)
    else:
        wrapper_path = str(wrapper)
    (out / f"Play-{label}.cmd").write_text(
        '@echo off\ncall "' + wrapper_path + '" --path "%~dp0source\\godot" %*\nexit /b %errorlevel%\n',
        encoding="utf-8",
    )
    files = [{"path": p.relative_to(payload).as_posix(), "bytes": p.stat().st_size, "sha256": sha256(p)} for p in sorted(payload.rglob("*")) if p.is_file()]
    manifest = {"version": release, "ref": args.ref, "commit": commit, "tree": revision, "builder_sha256": sha256(Path(__file__)), "engine": version, "engine_sha256": sha256(engine), "template_sha256": sha256(templates / "windows_release_x86_64.exe"), "platform": "Windows x86_64", "embedded_pck": True, "signed": False, "checks": steps, "files": files}
    (payload / "BUILD_MANIFEST.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    zip_path = out / f"{title}-Windows-x64.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(payload.rglob("*")):
            if path.is_file():
                bundle.write(path, title + "/" + path.relative_to(payload).as_posix())
    (out / "SHA256SUMS.txt").write_text(f"{sha256(zip_path)}  {zip_path.name}\n{sha256(exe)}  Windows/{exe.name}\n", encoding="utf-8")
    print(f"READY: {zip_path}\nCOMMIT: {commit}\nEXE: {exe}", flush=True)


if __name__ == "__main__":
    main()
