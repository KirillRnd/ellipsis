"""Read-only scene index over the live Godot presets, world and scripts."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEV = "godot/scripts/developer/"
ADV = "godot/scripts/adventure/"
VIOLET = "godot/scripts/chapter/r26/"
R26 = "godot/chapter/r26.json"
VOYAGE = DEV + "VoyagePresets.gd"
NUMERIC = DEV + "ProloguePresets.gd"
PRESETS = DEV + "VioletPresets.gd"


def _read(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")


def _ref(path, text, token, after=""):
    start = text.index(token, text.index(after))
    line = text.count("\n", 0, start) + 1
    return f"{path}:{line}"


def _link(path, token, after=""):
    return _ref(path, _read(path), token, after)


def _literal(path, key):
    """Only parse JSON-compatible GDScript lists/dictionaries. Never run game code."""
    body = _read(path).split(key + " := ", 1)[1]
    body = re.sub(r",(\s*[}\]])", r"\1", body)
    return json.JSONDecoder().raw_decode(body)[0]


def _lookup(name):
    if name.startswith("voyage:"):
        key = name.removeprefix("voyage:")
        entries = _literal(VOYAGE, "const ENTRIES")
        if key in entries:
            kind = entries[key][3]
            scope = {"arena": "training", "battle": "training", "doc": "documents"}.get(kind, "prologue")
            if key in ("camp", "boom"):
                scope = "crane"
            elif key == "flight":
                scope = "flight"
            return scope, key, entries
    elif name.startswith("r26:"):
        raw = name.removeprefix("r26:")
        presets = _literal(PRESETS, "const IDS")
        key = raw.removesuffix("-return") if raw in presets else raw
        text = _read(R26)
        data = json.loads(text)
        screen = data["screens"].get(key)
        if screen:
            if raw not in presets:
                scope = "chapter"
            elif key in ("beacon", "z18", "z19"):
                scope = "beacon"
            elif key in ("z13", "z14", "z02", "z15"):
                scope = "ledger"
            elif key in ("z01", "z12"):
                scope = "bench"
            elif key in ("z16", "z17"):
                scope = "sight"
            elif key in ("d01/gap", "d01/hold"):
                scope = "knots"
            elif key in ("song", "d02/entry"):
                scope = "mooring"
            elif key.startswith("d02/") or key == "vout":
                scope = "sea"
            elif key in ("court","garden","races","z05","z21"):
                scope = "palace"
            elif screen["disc"] == 1:
                scope = "siege"
            elif key.startswith("d04/") or key in ("river","z31","z32","z33","z07"):
                scope = "mill"
            elif key.startswith("d05/") or key in ("war","z34","z35","z36","z08"):
                scope = "houses"
            elif key.startswith("d06/") or key in ("cat","glass","z09","z37","z38","z39"):
                scope = "vaults"
            elif key.startswith("d07/") or key in ("z10","z40"):
                scope = "well"
            elif key.startswith(("d08/","d09/")) or key in ("line","road","start","z29","z30","bridge","turn","return"):
                scope = "last"
            elif screen["disc"] == 2:
                scope = "coast"
            elif screen["kind"] in ("arena", "boss"):
                scope = "arena"
            else:
                scope = "violet"
            return scope, key, (text, data, presets)
    else:
        ids = _literal(NUMERIC, "const IDS")
        if name in ids:
            return "legacy", name, ids
    raise ValueError(f"Неизвестная сцена {name!r}. Примеры — voyage:camp, r26:d01/gap, 1.1")


def scene_scope(name: str) -> str:
    return _lookup(name)[0]


def _when(value):
    if value is True:
        return ""
    return "  " + json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def _handlers():
    """Direct event resolutions only. Dynamic dispatch stays in the source."""
    for path in sorted((ROOT / VIOLET).glob("*.gd")):
        for line, text in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
            for event in re.findall(r'\b(?:complete|resolve)\("([^"]+)"', text):
                yield event, f"{VIOLET}{path.name}:{line}"


def _chapter(key, source, scope):
    text, data, presets = source
    screen = data["screens"][key]
    locations = VIOLET + "VioletLocations.gd"
    world = VIOLET + "ChapterR26.gd"

    def row(section, item):
        return _ref(R26, text, f'    "{item}":', f'  "{section}": {{')

    yield f'{screen["code"]} · {screen["title"]} ({screen["kind"]})  {row("screens", key)}'
    if key == "bank":
        yield "После перелёта добавляется crash  " + _link(world, "if from_flight:")
    for section, label in (("exits", "Выходы"), ("map_exits", "Карта")):
        edges = data[section][key]
        if not edges and section == "map_exits":
            continue
        yield f'{label}  {row(section, key)}'
        for edge in edges:
            dest = edge["to"]
            suffix = ""
            if scope != "chapter" and dest not in presets:
                suffix = "  вне доступного участка"
            yield f'  {dest} ({edge["kind"]}){_when(edge["when"])}{suffix}'
    handlers = dict(_handlers()) if scope != "chapter" else {}
    for section, label in (("objects", "Объекты"), ("events", "События")):
        records = []
        for item, record in data[section].items():
            if key not in record.get("screens", [record.get("screen")]):
                continue
            title = record.get("name") or record.get("title", "")
            auto = " [авто]" if record.get("auto") else ""
            effect = " → " + ", ".join(record["set"]) if record.get("set") else ""
            code = "  " + handlers[item] if item in handlers else ""
            records.append(f'  {item} {title}{auto}{_when(record["when"])}{effect}  {row(section, item)}{code}')
        yield label if records else label + " — нет записей"
        yield from records
    yield "Условия  " + "  ".join(_link(world, "func " + f + "(") for f in ("matches", "_open", "_available"))
    if scope == "chapter":
        return
    yield "Интерфейс  " + _link(locations, "func refresh(")
    if key == "d01/gap":
        yield "Узлы  " + _link(VIOLET + "VioletWaves.gd", 'screen=="d01/gap":', 'func _trigger(')
    elif key == "beacon":
        yield "Маяк  " + _link(VIOLET + "VioletBeacon.gd", "func signal_view(")
        yield "Свет  " + _link(VIOLET + "VioletActions.gd", '"o088":', "func wave(")
    elif key in data["combat"]["arenas"]:
        script = "combat/FrontTrial"
        if key.startswith("d01/"): script = "Leviathan"
        if scope == "sea": script = "SeaPassage"
        if key in ("d08/A9","d08/A10","d08/A11"): script = "combat/RaceTrial"
        yield "Арена  " + _link(VIOLET + script + ".gd", "func setup(")
    if screen["disc"] > 0:
        for module in ("Azure", "Cathedral", "Crossing", "LastRoad", "Lilac", "Mill", "RegattaStop", "War", "Well"):
            path = VIOLET + module + ".gd"
            body = _read(path)
            match = re.search(r'"' + re.escape(key) + r'"\s*:\s*"[^"]+/[^"]*"', body)
            if match:
                yield "Постановка  " + _ref(path, body, match.group())
    yield "Пресет  " + _link(PRESETS, "func _sequence(")


def _voyage(key, entries):
    code, title, _, kind, at, step = entries[key]
    yield f'{code} · {title} ({kind}, at={at})  ' + _link(VOYAGE, f'"{key}": [')
    yield f'Последний шаг entry — {step or "нет"}  ' + _link(VOYAGE, "func snapshot(")
    game = ADV + "PrologueVoyage.gd"
    places = ADV + "PrologueVoyagePlaces.gd"
    if at == "flight":
        yield "Выход в главу после посадки  " + _link(game, "func _land(")
        yield "Объекты перелёта  " + _link(ADV + "PrologueFlight.gd", "func _paint_flight(")
        return
    if at in _literal(game, "const BATTLES"):
        duel = at == "duel"
        yield "Выход  " + ("solo  " + _link(game, '_go("solo")') if duel else "camp  " + _link(game, "func _show_room("))
        battles = ADV + "PrologueVoyageBattles.gd"
        yield "Объекты арены  " + _link(battles, "func voyage_begin_battle(")
        yield "Условия  " + _link(battles, "func _on_astarim_defeated(" if duel else "func _evaluate_arena_completion(")
        return
    text = _read(places)
    start = {"table": '"table":\n', "ship": "func _deck(", "solo": "func _deck("}.get(at, f"func _{at}(")
    end = '\n\t\t"camp":' if at == "table" else "\nfunc "
    body = text.split(start, 1)[1].split(end, 1)[0]
    # Keep both literal branches of a conditional ID and the format of loop-generated IDs.
    ids = dict.fromkeys(i for arg in re.findall(r'_add\(([^,]+),', body) for i in re.findall('"([^"]+)"', arg))
    exits = [i for i in ids if i in entries and i == entries[i][4] and at != "solo"]
    if at == "table":
        exits.append(_literal(places, "const DETAILS")[at])
    if "range" in ids:
        exits.extend(i for i, row in entries.items() if row[3] == "arena")
    if at in ("ship", "solo"):
        exits.append("duel" if at == "ship" else "flight")
    yield "Выходы  " + ", ".join(exits)
    yield "Объекты (_add, включая варианты)  " + ", ".join(i for i in ids if i not in entries or i != entries[i][4])
    yield "Размещение  " + _ref(places, text, start)
    yield "Действия  " + _link(game, "func _on_adventure_item_event(")
    if at == "camp":
        for method in ("_range", "_inspect_crane", "use_part", "_arc"):
            yield f"  {method}  {_link(game, 'func ' + method + '(')}"
        yield "  движение крана  " + _link(ADV + "VoyageCrane.gd", "func pose(")
    if at in ("ship", "solo"):
        yield "Общий список для двух состояний палубы  " + _link(game, "func _said(" if at == "ship" else "func _on_first_map_destination_selected(")


def _numeric(key, ids):
    catalog = ADV + "PrologueFourRoomCatalog.gd"
    index = ids.index(key)
    yield _literal(catalog, "var titles")[index] + " · прежний пролог  " + _link(catalog, "func room_title(")
    yield "Следующий вход по порядку  " + (ids[index + 1] if index + 1 < len(ids) else "конец пролога")
    text = _read(catalog)
    match = re.search(rf"\n\s*{index}: return (\w+)\(", text)
    if match:
        token = f"func {match[1]}("
        body = text.split(token, 1)[1].split("\nstatic func ", 1)[0]
        items = re.findall(r'"id": &"(\w+)"', body)
        if "_astarim(" in body:
            items.append("astarim")
        yield "Объекты  " + ", ".join(items) + "  " + _ref(catalog, text, token)
    yield "Вход и тип сцены  " + _link(ADV + "PrologueFourRooms.gd", "func _show_room(")
    yield "Предпосылки  " + _link(NUMERIC, "func prepare(")


def _tests(name, key):
    voyage = name.startswith("voyage:")
    patterns = ("*voyage*.gd",) if voyage else ("violet*.gd", "chapter_r26*.gd", "sea_r26*.gd", "leviathan*.gd")
    if name.startswith("r26:"):
        patterns += ("*_journey.gd","chapter_front*.gd","last_road.gd","path_bench.gd","lilac_palace.gd")
    if ":" not in name:
        patterns = ("prologue*.gd",)
    hits = []
    for pattern in patterns:
        for path in (ROOT / "godot/tests").glob(pattern):
            text = path.read_text(encoding="utf-8-sig")
            lines = [i for i, line in enumerate(text.splitlines(), 1)
                     if f'"{name}"' in line or (f'"{key}"' in line and f'&"{key}"' not in line)]
            if lines:
                hits.append((-len(lines), f"godot/tests/{path.name}:{lines[0]}"))
    return [ref for _, ref in sorted(set(hits))[:4]]


def describe(name: str) -> str:
    scope, key, data = _lookup(name)
    render = _chapter(key, data, scope) if name.startswith("r26:") else (
        _voyage(key, data) if name.startswith("voyage:") else _numeric(key, data))
    lines = [f"{name} · QA {scope}", *render]
    tests = _tests(name, key)
    lines.append("Тесты с упоминанием ID  " + ("  ".join(tests) or "нет совпадений"))
    if scope == "chapter":
        lines.append("Только данные главы. Прямого входа в VioletPresets нет.")
    else:
        lines.append(f"Вход  .\\tools\\qa\\scene.ps1 start -Scene '{name}' -Preset entry")
    lines.append("Статический поиск. Состояние сохранения, видимость и достижимость не проверялись.")
    return "\n".join(lines)


def _run(args):
    try:
        print(describe(args.name))
    except (ValueError, KeyError, IndexError, OSError) as exc:
        print(f"scene — {exc}", file=sys.stderr)
        return 2
    return 0


def add_commands(subparsers):
    parser = subparsers.add_parser("scene", help="Паспорт локации по исходникам, без запуска Godot")
    parser.add_argument("name", metavar="NAME", help="voyage:camp, r26:d01/gap, r26:beacon или 1.1")
    parser.set_defaults(run=_run)
