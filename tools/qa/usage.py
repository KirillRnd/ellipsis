"""One local Codex rollout snapshot. Never execute logged commands or print log fields."""
from collections import Counter, defaultdict
import json
import os
from pathlib import Path
import re
import sys
from tempfile import NamedTemporaryFile
from urllib.request import url2pathname

if __package__:
    from .worktree import ROOT
else:
    from worktree import ROOT


UUID = re.compile(r"[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}", re.I)
READ = re.compile(
    r"""(?ix)(?:^|[;|\n(&])\s*(?:Get-Content|cat|gc|head|tail)\s+
        (?:(?:-LiteralPath|-Path|-Raw|-Encoding\s+\S+|-(?:TotalCount|First|Tail|n)\s+\d+)\s+)*
        (?:"([^"]+)"|'([^']+)'|([^\s;,|)]+))""")
TEST = re.compile(
    r"""(?ix)(?:-m\s+(?:pytest|unittest)\b|(?:^|[;|\n&])\s*(?:pytest\b|\S*verify\.ps1\b)
        |(?:--script|-s)\s+["']?(?:res://)?(?:godot/)?tests/|ellipse\.py\s+qa\b[^;\n|]*--run\b
        |ellipse\.py\s+play\s+(?!-)|(?:^|[;|\n&])\s*(?:\S*[/\\])?run_v8_checks\.ps1\b)""")
TRUNCATED = re.compile(r"\b(?:\d+\s+(?:tokens|lines|characters) truncated|output (?:was )?truncated)\b", re.I)


def _project_path(path):
    """Compare local paths lexically. Do not follow paths found in the log."""
    if path.startswith("file:///"):
        path = url2pathname(path[7:])
    return Path(os.path.normpath(path.removeprefix("\\\\?\\")))


def _rollout(thread):
    home = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex")
    matches = list((home / "sessions").glob(f"*/*/*/rollout-*-{thread}.jsonl"))
    if len(matches) != 1:
        raise ValueError("Нет однозначного локального журнала для --thread.")
    return matches[0]


def _command(command, cwd, counts, reads):
    if not cwd.is_relative_to(ROOT):
        return
    if isinstance(command, list):
        # PowerShell wrappers contain the script as the final argument.
        command = command[-1] if "-Command" in command or "-c" in command else " ".join(command)
    counts["tests"] += bool(TEST.search(command))
    for match in READ.finditer(command):
        name = next(part for part in match.groups() if part)
        if not any(c in name for c in "$*?") and not name.startswith("-"):
            path = _project_path(str(cwd / name))
            if path.is_relative_to(ROOT):
                reads[path] += 1


def _tokens(bucket, usage):
    total, cache = usage.get("input_tokens"), usage.get("cached_input_tokens")
    bucket["calls"] += 1
    if type(total) is not int or type(cache) is not int or not 0 <= cache <= total:
        bucket["unknown"] += 1
        return
    if bucket["calls"] == 1:
        bucket["first"] = total
    bucket["new"] += total - cache
    bucket["cache"] += cache


def _scan(thread, target, parent=None):
    """Prefer response records per turn. Legacy token_count mirrors them, often repeatedly."""
    counts, reads = Counter(), Counter()
    modern, legacy = defaultdict(Counter), defaultdict(Counter)
    children, turns, finished, responses = set(), set(), set(), set()
    active = first = previous = None
    selected = False
    with _rollout(thread).open("rb") as stream:
        header = json.loads(stream.readline())
        meta = header["payload"]
        if (header["type"] != "session_meta" or meta.get("id") != thread
                or _project_path(meta["cwd"]) != ROOT):
            raise ValueError("Журнал не принадлежит этому проекту.")
        if parent:
            spawn = meta["source"]["subagent"]["thread_spawn"]
            if spawn["parent_thread_id"] != parent:
                raise ValueError("Не подтверждена связь с помощником.")
        for line in stream:
            try:
                record = json.loads(line)
            except (ValueError, RecursionError):
                counts["broken"] += 1
                continue
            kind, data = record["type"], record["payload"]
            if not isinstance(data, dict):
                continue
            event = data.get("type") if kind == "event_msg" else kind
            if event == "turn_context" and data.get("cwd") and _project_path(data["cwd"]) != ROOT:
                raise ValueError("В журнале есть ход другого проекта.")
            if event == "task_started" or (event == "turn_context" and data.get("turn_id") != active):
                active = data["turn_id"]
                first = first or active
                selected = not target or target == (data.get("root_turn_id") if parent else active)
                if selected:
                    turns.add(active)
            if event in ("task_complete", "turn_aborted"):
                turn = data.get("turn_id", active)
                if turn in turns and turn not in finished:
                    finished.add(turn)
                    ms = data.get("duration_ms")
                    if type(ms) is int and ms >= 0:
                        counts["ms"] += ms
                        counts["timed"] += 1
                if turn == active:
                    selected, active = False, None
                continue
            if event == "token_usage_record" and data.get("thread_id", thread) == thread:
                turn = data["turn_id"]
                if target and target != (data.get("root_turn_id") if parent else turn):
                    continue
                turns.add(turn)
                first = first or turn
                response = data.get("response_id")
                if response and response not in responses:
                    responses.add(response)
                    _tokens(modern[turn], data["usage"])
            if event == "token_count" and data.get("info"):
                info = data["info"]
                last = info.get("last_token_usage")
                # Keep the previous snapshot across turn boundaries, including excluded turns.
                snapshot = info.get("total_token_usage") or last
                if selected and last and snapshot != previous:
                    _tokens(legacy[active], last)
                previous = snapshot
            if not selected or data.get("turn_id", active) != active:
                continue
            if event == "compacted":
                counts["compactions"] += 1
            elif event == "item_completed":
                item = data["item"]
                if item["type"] == "SubAgentActivity":
                    child = item.get("agent_thread_id")
                    if isinstance(child, str) and UUID.fullmatch(child):
                        children.add(child)
                elif item["type"] == "CommandExecution" and item.get("command"):
                    _command(item["command"], _project_path(item.get("cwd") or str(ROOT)), counts, reads)
            elif event == "response_item" and data.get("type") in ("function_call_output", "custom_tool_call_output"):
                output = data.get("output")
                blocks = output if isinstance(output, list) else [{"text": output}]
                counts["images"] += sum(b.get("type") in ("input_image", "image") for b in blocks)
                counts["truncated"] += any(TRUNCATED.search(b.get("text") or "") for b in blocks)
    for turn in turns:
        usage = modern.get(turn) or legacy[turn]
        if turn not in modern:
            counts["legacy"] += usage["calls"]
        if parent and turn == first and "first" in usage:
            counts["starts"] += 1
            counts["startup"] += usage["first"]
        for field in ("calls", "new", "cache", "unknown"):
            counts[field] += usage[field]
    counts["turns"] = len(turns)
    counts["reads"] = sum(reads.values())
    counts["repeats"] = counts["reads"] - len(reads)
    return counts, children


def _summary(title, counts):
    c = counts
    legacy = f" (из них ≈{c['legacy']} по token_count)" if c["legacy"] else ""
    elapsed = f"{c['ms']/1000:.1f} с" if c["timed"] else "пока не измерена"
    lines = [
        f"{title} · ходов {c['turns']} · длительность {elapsed} (измерено ходов {c['timed']})",
        f"  Ответы модели {c['calls']}{legacy} · вход новый {c['new']} · кеш {c['cache']}",
        f"  Сжатия {c['compactions']} · изображения в результатах {c['images']}",
        f"  Оценки · повторные чтения {c['repeats']} из {c['reads']} · усечённые возвраты {c['truncated']} · команды тестов {c['tests']}",
    ]
    if c["unknown"] or c["broken"]:
        lines.append(f"  Пропущено строк {c['broken']}, записей без разбивки входа {c['unknown']}")
    return lines


def report(thread, turn=None, agents=False):
    if not UUID.fullmatch(thread) or (turn is not None and not UUID.fullmatch(turn)):
        raise ValueError("Идентификаторы чата и хода должны быть UUID.")
    thread, turn = thread.lower(), turn and turn.lower()
    main, children = _scan(thread, turn)
    if not main["turns"]:
        raise ValueError("В журнале нет подходящих ходов.")
    lines = _summary("Основной чат", main)
    if agents:
        totals, seen = Counter(), {thread}
        startup = []
        pending = [(thread, child) for child in children]
        while pending:
            parent, child = pending.pop()
            if child in seen:
                continue
            seen.add(child)
            try:
                counts, nested = _scan(child, turn, parent)
            except (ValueError, OSError, TypeError, KeyError, AttributeError):
                totals["missing"] += 1
                continue
            if counts["turns"]:
                totals["agents"] += 1
                totals.update(counts)
                if counts["starts"]:
                    startup.append(counts["startup"])
                pending.extend((child, sub) for sub in nested)
        lines.extend(_summary(f"Помощники {totals['agents']} · недоступно {totals['missing']}", totals))
        lines.append(f"  Первый вход {totals['startup']} токенов у {totals['starts']} помощников (включён в сумму)")
        if startup:
            lines.append(f"  На одного помощника от {min(startup)} до {max(startup)} токенов при старте")
        lines.append(f"Всего · ответы {main['calls']+totals['calls']} · вход новый {main['new']+totals['new']} · кеш {main['cache']+totals['cache']}")
    return "\n".join(lines)


def _run(args):
    try:
        text = report(args.thread, args.turn, args.agents)
        print(text)
        if args.save:
            folder = ROOT / "build" / "ellipse-prep"
            folder.mkdir(parents=True, exist_ok=True)
            with NamedTemporaryFile("w", dir=folder, prefix="usage-", suffix=".txt",
                                    encoding="utf-8", delete=False) as out:
                out.write(text + "\n")
            print(Path(out.name).relative_to(ROOT).as_posix())
        return 0
    except (ValueError, OSError, TypeError, KeyError, AttributeError):
        print("Проверьте UUID, доступность журнала проекта и формат данных.", file=sys.stderr)
        return 2


def add_commands(subparsers):
    parser = subparsers.add_parser("usage", help="Локальная сводка расходов выбранного чата Codex")
    parser.add_argument("--thread", required=True, metavar="UUID", help="Чат этого проекта")
    parser.add_argument("--turn", metavar="UUID", help="Ограничиться одним ходом")
    parser.add_argument("--agents", action="store_true", help="Учесть связанных помощников отдельно")
    parser.add_argument("--save", action="store_true", help="Записать сводку без текстов в build/ellipse-prep/")
    parser.set_defaults(run=_run)
