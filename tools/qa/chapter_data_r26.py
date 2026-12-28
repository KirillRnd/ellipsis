"""Compile r26 from the diagrams and the Violet dialogue book. Python 3.10+ and Node.js."""
import argparse
import json
import re
import subprocess
from collections import Counter

if __package__:
    from . import chapter_routes_r26 as model, r26_gates as gates, r26_world as world
else:
    import chapter_routes_r26 as model
    import r26_gates as gates
    import r26_world as world

DEST = model.ROOT / "godot/chapter/r26.json"


def scene_dialogues(events):
    """Keep author directions out of spoken lines. The quest text owns the wording."""
    out = {}

    def add(ref, owner, *parts):
        lines = []
        for field, speakers, when, optional in parts:
            quotes = re.findall(r"«([^»]+)»", events[ref][field])
            assert len(quotes) == len(speakers.split()), (ref, field, quotes)
            for idx, (speaker, text) in enumerate(zip(speakers.split(), quotes), 1):
                if not text.endswith(("?", "!", "…", ".")):
                    text += "."
                lines.append(
                    dict(id=f"{ref}/{field}/{idx}", speaker=speaker, text=text, when=when, optional=optional)
                )
        out[ref] = dict(owner=owner, lines=lines, scene=True)

    add("P3/I1", "varn", ("action", "varn varn", True, False))
    add("P3/R1", "player", ("text", "player player", True, False))
    add(
        "0.4.4/P2",
        "kron",
        ("action", "kron knight player", True, False),
        ("consequence", "knight player kron", True, False),
    )
    add(
        "S2.3/P1",
        "kron",
        ("action", "player kron player kron", "flag:wait", False),
        ("consequence", "player kron", world.no("flag:wait"), False),
    )
    add(
        "S2.4/P1",
        "kron",
        ("action", "kron player kron player", True, False),
        ("consequence", "kron", True, False),
    )
    add(
        "S2.4/K1",
        "kron",
        ("text", "player kron player", True, False),
        ("action", "kron", True, False),
        ("consequence", "player kron", "step:P3/T1", True),
    )
    return out


def reward_data():
    # Read just the literal authored for the three reward locations.
    q = model.QUEST.read_text(encoding="utf-8-sig")
    literal = q.split("const prizePlaces=", 1)[1].split(";\nconst prizeURL", 1)[0]
    script = """const vm=require('node:vm'),fs=require('node:fs');
    let rows=vm.runInNewContext(fs.readFileSync(0,'utf8'),{faces:{I:''}},{timeout:2000});
    process.stdout.write(JSON.stringify(rows));"""
    data = {}
    for row in json.loads(subprocess.check_output(["node", "-e", script], input=literal.encode())):
        key = str(row["need"])
        data[key] = dict(
            screen="z41" if key == "5" else row["room"],
            title=row["title"],
            when=world.INTRO if key == "1" else True,
            choices={p: a for p, (a, b) in zip("gso", row["rewards"])},
            descriptions={p: b for p, (a, b) in zip("gso", row["rewards"])},
            interaction=model.plain(row["action"]),
            outcome=model.plain(row["outcome"]),
        )
    return data


def compile_data(w, combat):
    screens = {
        i: dict(code=code, title=name, disc=disc, kind=kind, parent=p)
        for i, (code, name, disc, kind, p) in w.rooms.items()
        if kind != "entry"
    }
    for id in w.arena:
        screens[id]["kind"] = {"boss": "boss", "quiet": "quiet"}.get(combat["arenas"][id]["type"], "arena")
    exits = {
        a: [
            {"to": b, "kind": t, "when": w.gates[a, b, t], "set": gates.effects(a, b, t)}
            for b, t in w.links[a]
            if w.gates[a, b, t] is not False
        ]
        for a in screens
    }
    travel = {
        a: [
            {"to": b, "kind": "map", "when": w.map_gates[a, b], "set": []}
            for b in w.stops
            if w.map_gates[a, b] is not False
        ]
        for a in screens
    }
    events = world.build_events(w)
    quests = {}
    dialogue = {}
    for key, q in w.quests.items():
        quests[key] = dict(
            title=q["title"],
            events=[i for i in w.actions if i.startswith(key + "/")],
            edges=[
                [key + "/" + a, key + "/" + b, model.plain(text)] for a, b, text, *_ in q.get("edges", [])
            ],
        )
        for node in q.get("nodes", []):
            ref = key + "/" + node[0]
            events[ref].update(action=model.plain(node[7]), consequence=model.plain(node[8]))
        for i, (speaker, desc, text) in enumerate(q.get("introLines", []), 1):
            ref = f"{key}/intro{i}"
            dialogue[ref] = dict(owner=speaker, intro=True, lines=[[speaker, text]])
        for t in q.get("topics", []):
            dialogue[key + "/" + t["id"]] = dict(owner=t["owner"], ask=t["ask"], lines=t["lines"])
    for ref, hints in w.hints.items():
        events[ref]["hints"] = hints
    for ref in w.optional:
        events[ref]["optional"] = True
    micro = {
        r + "/" + key: dict(screen=r, title=name, text=effect, refs=refs.split(), signal=(signal or ["Ф"])[0])
        for r, key, name, effect, refs, *signal in w.reg["micro"]
    }
    objects = {
        id: dict(screen=r, name=name, kind=t, text=act, refs=refs.split())
        for r, t, name, act, refs, id in w.reg["objects"]
    }
    actors = world.bind_objects(objects, events)
    speakers = dict(K="kron", V="varn", I="irvel", B="player")
    for ref, entry in dialogue.items():
        entry["owner"] = speakers[entry["owner"]]
        entry["lines"] = [
            dict(id=ref + "/" + str(i), speaker=speakers[s], text=text)
            for i, (s, text) in enumerate(entry["lines"], 1)
        ]
    dialogue.update(scene_dialogues(events))
    inventory = {
        world.NAMES.get(o["name"], o["name"]): dict(source=i, name=o["name"])
        for i, o in objects.items()
        if o["kind"] == "item"
    }
    inventory["Лодка"] = dict(event="S2.2/N3", name="Личная лодка")
    locks = {
        k: {p: n if n.startswith("fight:") else "step:" + k + "/" + n for p, n in zip("gso", row)}
        for k, row in world.LOCKS.items()
    }
    return dict(
        schema=1,
        start="bank",
        screens=screens,
        exits=exits,
        stops=w.stops,
        map_exits=travel,
        commitments=locks,
        map_notes=world.MAP_NOTES,
        tasks=world.TASKS,
        quests=quests,
        events=events,
        dialogue=dialogue,
        actors=actors,
        objects=objects,
        inventory=inventory,
        observations=world.OBSERVATIONS,
        states=world.build_states(w.reg),
        micro=micro,
        combat=combat,
        equipment=world.EQUIPMENT,
        rewards=reward_data(),
    )


def check(data):
    """Catch dangling IDs, unproducible conditions, mixed layers and disappearing choices."""
    combat = data["combat"]
    screens, events = data["screens"], data["events"]
    arenas = combat["arenas"]
    assert {i for i, s in screens.items() if s["kind"] in model.ARENAS} == set(arenas)
    assert Counter(row["type"] for row in arenas.values()) == dict(combat=30, route=6, quiet=3, boss=6)
    assert all(
        len(data[key]) == n
        for key, n in dict(
            screens=154, objects=303, states=200, micro=31, dialogue=28, quests=21, rewards=3
        ).items()
    )
    assert set(data["commitments"]) == set(model.CHOICES)
    assert set(combat["resonances"]) == {"ff", "fs", "ss", "kk", "gold_gold", "yy"}
    assert combat["rules"]["controls"] == dict(bpm=72, place_seconds=0.55, volley_beats=1, hp=30)
    assert sum("bypass" in e for e in events.values()) == 11
    produced = {
        "battle:active",
        "battle:defeat",
        "equipped:varn",
        "flag:posts_clear",
        "item:Путевой усилитель",
        *data["observations"],
    }
    for tier, rule in data["rewards"].items():
        assert set(rule["choices"]) == set("gso") and rule["screen"] in screens
        produced.update(f"reward:{tier}:{p}" for p in "gso")
        produced.add("threshold:" + tier)
    for id, screen in screens.items():
        produced.add("visited:" + id)
        if screen["kind"] == "zoom":
            assert screen["parent"] in screens
            assert data["exits"][id][0]["to"] == screen["parent"]
        for edge in data["exits"][id] + data["map_exits"][id]:
            assert edge["to"] in screens
            produced.update(edge["set"])
        if id in arenas:
            produced.add("clear:" + id)
            arena = arenas[id]
            assert (
                arena["retreat_mode"] in combat["rules"]["retreat"]
                and arena["cleared"] in combat["rules"]["cleared"]
            )
            assert arena["fallback"] in screens if arena["retreat_mode"] != "none" else not arena["fallback"]
            assert arena["win"] in combat["rules"]["win"]
            assert arena["retry"] and arena["revisit"] and arena["finish"]
            if arena["type"] == "quiet":
                assert set(arena["participants"]) <= {"broken"}
                assert not arena["sources"] and arena["defeat"] == "none"
            for variant in [arena, *arena.get("variants", {}).values()]:
                assert set(variant.get("participants", [])) <= set(combat["bestiary"])
                assert set(variant.get("resonances", [])) <= set(combat["resonances"])
                for emitter in variant.get("sources", []):
                    assert emitter["color"] in {"equipped", "blue", "violet", "gold", "yellow", "red"}
                    assert emitter["actor"] in combat["bestiary"] or emitter["actor"] == "player"
    for ref, event in events.items():
        assert event["screens"] and set(event["screens"] + event["route"]) <= set(screens)
        if "bypass" in event:
            site = event["bypass"]["screen"]
            assert site in event["screens"] and site not in arenas and not event["auto"]
        produced.add("step:" + ref)
        produced.update(event["set"])
    for key in ("objects", "states", "micro", "observations"):
        for o in data[key].values():
            assert o["screen"] in screens and set(o.get("refs", [])) <= set(events)
    for id, dialogue in data["dialogue"].items():
        assert id in events and dialogue["owner"] in data["actors"]
        assert all(line["speaker"] in data["actors"] for line in dialogue["lines"])
    for q in data["quests"].values():
        assert all(a in events and b in events for a, b, *_ in q["edges"])
    for name in data["inventory"]:
        assert "item:" + name in produced, name
    for fact in ("cross:N", "cross:W", "cross:E", "flag:ready", "flag:credits"):
        assert sum(fact in event["set"] for event in events.values()) == 1
    assert {f for f in produced if f.startswith("point:")} == {"point:E:g", "point:W:s", "point:N:o"}
    assert not any("item:Второй Синий" in e["set"] for r, e in events.items() if r != "S2.2/N4")
    assert set(combat["arenas"]["d09/B1"]["variants"]) == set("gso")
    assert "yy" in arenas["d07/B6"]["resonances"]

    def condition(expr):
        if isinstance(expr, bool):
            return
        if isinstance(expr, str):
            assert expr in produced, expr
            return
        assert isinstance(expr, dict) and len(expr) == 1
        op, sub = next(iter(expr.items()))
        assert op in ("all", "any", "not")
        for part in [sub] if op == "not" else sub:
            condition(part)

    for key in ("exits", "map_exits"):
        for items in data[key].values():
            for e in items:
                condition(e["when"])
    for key in ("objects", "events", "states", "observations", "rewards"):
        for e in data[key].values():
            condition(e["when"])
            if "bypass" in e:
                condition(e["bypass"]["when"])
            for name in e.get("remove", []):
                condition(name)
    for key in ("commitments", "equipment"):
        for group, values in data[key].items():
            if group != "initial":
                for value in values.values():
                    condition(value)
    for row in [*data["tasks"].values(), *data["map_notes"].values()]:
        condition(row["when"])
        condition(row.get("closed", True))
    for talk in data["dialogue"].values():
        for line in talk["lines"]:
            condition(line.get("when", True))


def atlas_data(data):
    """Small projection for the standalone HTML. Text and art already live there."""

    def subset(row, fields):
        return {k: row[k] for k in fields.split() if k in row}

    return dict(
        exits=data["exits"],
        stops=data["stops"],
        travel={i: [e["to"] for e in edges] for i, edges in data["map_exits"].items() if edges},
        journal={
            i: dict(text=e["journal"], screens=e["screens"])
            for i, e in data["events"].items()
            if e["journal"]
        },
        locks=data["commitments"],
        rewards=data["rewards"],
        actors=data["actors"],
        tasks=data["tasks"],
        notes=data["map_notes"],
        observations=data["observations"],
        objects={i: e["when"] for i, e in data["objects"].items() if e["when"] is not True},
        states={i: e["when"] for i, e in data["states"].items()},
        arenas={
            i: subset(a, "type finish retry retreat revisit fallback variants")
            for i, a in data["combat"]["arenas"].items()
        },
        counts={
            key: len(data[key]) for key in ("screens", "events", "objects", "actors", "dialogue", "states")
        },
    )


def violet_copy(data):
    """Apply the approved dialogue book after compiling the design atlas.

    Source line numbers in the book are historical. Join on stable story IDs.
    """
    book = (model.ROOT / "docs/chapter_one_violet_texts.html").read_text(encoding="utf-8")

    def section(key):
        return json.loads(book.split(f'id="{key}">', 1)[1].split("</script>", 1)[0])

    edits = {**section("passData")["ed"], **section("editionData")}
    labels = data["known_exits"] = {}
    for row in section("records"):
        key = row["id"]
        row.update(edits.get(key, {}))
        if not row["src"].startswith("godot/chapter/r26.json#") or "proposed" not in row:
            continue
        kind, text, ref = row["kind"], row["proposed"], row.get("ref", "")
        if kind == "Переход":
            origin, dest = ref.split(" → ")
            labels.setdefault(origin, {})[dest] = text
        elif kind == "Журнал":
            event = data["events"][ref]
            if key.startswith("J.07."):
                event["title"], text = text.split("\n", 1)
            event["journal"] = text
        elif kind == "Карта":
            data["map_notes"][ref]["title"] = text
        elif kind in ("Точка", "Нижняя строка"):
            obj = {"ferry.01": "o001", "ferry.05": "o003"}.get(ref, key.split(".")[-1])
            data["objects"][obj]["name" if kind == "Точка" else "text"] = text
        elif ref.startswith("rewards/"):
            _, level, path = ref.split("/")
            data["rewards"][level]["descriptions"][path] = f"«{text}»"
        elif kind == "Выбор":
            data["dialogue"][ref]["ask"] = text
        elif kind == "Реплика":
            lines = data["dialogue"][ref.rsplit("/", 1)[0]]["lines"]
            next(line for line in lines if line["id"] == ref)["text"] = text
        else:
            raise ValueError(key)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Rebuild the atlas projection and runtime JSON")
    parser.add_argument(
        "--replay", action="store_true", help="Replay simulated routes against the exported conditions"
    )
    args = parser.parse_args()
    src = model.ATLAS.read_text(encoding="utf-8-sig")
    w = model.World(src, json.loads(model.block(src, "source")))
    combat = json.loads(model.block(model.DUNGEON.read_text(encoding="utf-8-sig"), "combat"))
    data = compile_data(w, combat)
    check(data)
    if args.replay:
        if __package__:
            from .r26_replay import verify_routes
        else:
            from r26_replay import verify_routes
        print(verify_routes(w, data))
    old = model.block(src, "world")
    projection = model.compact(atlas_data(data))
    violet_copy(data)
    payload = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    if args.write:
        tag = '<script type="application/json" id="r26-world">'
        model.ATLAS.write_text(
            src.replace(tag + old + "</script>", tag + projection + "</script>"),
            encoding="utf-8",
            newline="\n",
        )
        DEST.write_text(payload, encoding="utf-8", newline="\n")
    else:
        assert (
            old == projection and DEST.read_text(encoding="utf-8") == payload
        ), "Stale atlas or Godot data. Run python tools/qa/chapter_data_r26.py --write"
    print("r26", atlas_data(data)["counts"], "arenas", len(combat["arenas"]))


if __name__ == "__main__":
    main()
