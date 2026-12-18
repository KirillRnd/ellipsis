"""Recheck the playable routes from the published geography. Python 3.10+ and Node.js.
Run from the checkout with python tools/qa/chapter_routes_r26.py [--write]
The edited screen/object register is the r26-source block of chapter_one_geography_r26.html.
--write replaces just r26-report. No Godot data or legacy atlas input is used.
"""
from pathlib import Path
from collections import Counter, defaultdict, deque
from itertools import product, permutations
from statistics import mean
import argparse, hashlib, html, json, random, re, subprocess

ROOT = Path(__file__).resolve().parents[2]
DOC = ROOT / "docs"
ATLAS = DOC / "chapter_one_geography_r26.html"
QUEST = DOC / "chapter_one_quests_r26.html"
DUNGEON = DOC / "chapter_one_dungeons_r26.html"
# Same four axes as the original chapter study, updated actions and geography.
PROFILES = {
    "Путник": (0.18, 0.18, 0.20, 0.40),
    "Свидетель": (0.85, 0.30, 0.88, 0.92),
    "Механик": (0.48, 0.98, 0.28, 0.55),
    "Исследователь": (0.66, 0.64, 0.79, 0.65),
}
PATHS = {"g": "Золотой", "s": "Серый", "o": "Другой", "x": "Смешанный"}
ORDERS = list(permutations("WNE"))
CHOICES = "S1.1 L1 L2 S1.2 L3 L4 L5 L6 S1.3".split()
COLORS = {"endG": "g", "endS": "s", "endO": "o"}
ARENAS = ("arena", "quiet", "boss")
APPROACHES = ("stores", "song", "camp", "river", "war", "cat", "hub", "line")
FINALE = {"g": "line", "s": "bridge", "o": "start"}
EXTRACT = """
const fs=require('node:fs'),vm=require('node:vm'),t=fs.readFileSync(0,'utf8');
const street=t.slice(t.indexOf('const sheets = ['), t.indexOf('const thumbnails = '));
const rooms=t.slice(t.indexOf('const halls = new Map()'), t.indexOf('let inner=null;'));
const expr='JSON.stringify({loc:[...places.values()],edges,stops,halls:[...halls.values()].map(s=>({...s,nodes:[...s.nodes.values()]}))})';
process.stdout.write(vm.runInNewContext(street+'\\nconst get=k=>places.get(k);\\n'+rooms+'\\n'+expr,{}, {timeout:3000}));
"""


def block(src, name):
    return src.split('<script type="application/json" id="r26-' + name + '">', 1)[1].split(
        "</script>", 1
    )[0]


def plain(text):
    return html.unescape(re.sub("<[^>]*>", " ", text)).strip()


def compact(obj):
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":"), sort_keys=False).replace(
        "</", "<\\/"
    )


class World:
    def __init__(self, src, reg):
        self.reg = reg
        self.steps = reg["steps"]
        self.objects = reg["objects"]
        self.states = reg["states"]
        self.pickups = {n: s for s, t, n, *_ in self.objects if t == "item"}
        self.zooms = {a: b for a, b, *_ in reg["zooms"]}
        self.rooms = {}
        self.links = defaultdict(list)
        self.alias = {}
        self.quests = {}
        self.actions = {}
        self.ends = {}
        self.skip = {}
        self.by_step = defaultdict(list)
        self.by_room = defaultdict(list)
        self.hints = {}
        q = QUEST.read_text(encoding="utf-8-sig")
        raw = json.JSONDecoder().raw_decode(q.split("const data=", 1)[1].strip())[0]
        for x in raw:
            k = x["id"]
            self.quests[k] = x
            for n in x.get("nodes", []):
                ref = k + "/" + n[0]
                self.actions[ref] = [n[5], plain(n[6])]
                if n[3] in COLORS:
                    self.ends[ref] = COLORS[n[3]]
            self.skip.update({k + "/" + a: plain(t) for a, t in x.get("bypass", {}).items()})
            if k == "S2.1":
                for i, (who, desc, say) in enumerate(x["introLines"], 1):
                    self.actions[k + "/intro" + str(i)] = [
                        {"V": "Варн", "I": "Ирвель", "K": "Крон", "B": "Бесцветный"}[who],
                        desc + " " + say,
                    ]
                for n in x["topics"]:
                    self.actions[k + "/" + n["id"]] = [n["label"], n["ask"]]
            for key, vals in x.get("hints", {}).items():
                self.hints[k + "/" + key] = vals
        geo = json.loads(subprocess.check_output(["node", "-e", EXTRACT], input=src.encode()))
        self.stops = geo["stops"]
        for p in geo["loc"]:
            if p["kind"] == "link":
                self.alias[p["id"]] = p["to"]
            elif p["kind"] != "dng":
                self.rooms[p["id"]] = [p["code"], p["name"], p["disk"], p["kind"] or "street", ""]
        for e in geo["edges"]:
            a = e["a"]
            b = self.alias.get(e["b"], e["b"])
            if a in self.rooms and b in self.rooms:
                self.link(a, b, "gate" if e.get("late") else "walk", not e.get("one"))
        for hall in geo["halls"]:
            prefix = "d" + hall["num"] + "/"
            self.alias[hall["entrance"]] = prefix
            self.rooms[prefix] = ["№" + hall["num"], hall["title"], hall["disc"], "entry", ""]
            for n in hall["nodes"]:
                id = prefix + n["key"]
                if n["ext"]:
                    self.alias[id] = n["ext"]
                else:
                    self.rooms[id] = [n["label"], n["name"], hall["disc"], n["kind"], prefix]
            for e in hall["lines"]:
                a = self.canon(prefix + e["a"])
                b = self.canon(prefix + e["b"])
                if (
                    a in self.rooms
                    and b in self.rooms
                    and a != b
                    and not a.endswith("/")
                    and not b.endswith("/")
                ):
                    self.link(a, b, e["kind"], e.get("both"))
        for id, owner, name, _ in reg["zooms"]:
            p = self.canon(owner)
            self.rooms[id] = ["КП-" + id[1:], name, self.rooms[p][2], "zoom", p]
            self.link(p, id, "zoom", True)
        for ref, seq in self.steps.items():
            for n in seq.split():
                assert self.canon(n) in self.rooms, (ref, n)
        for i, (r, t, name, act, refs) in enumerate(self.objects):
            assert r in self.rooms and (self.rooms[r][3] not in ARENAS or t in ("use", "receiver")), (
                r,
                name,
            )
            self.by_room[r].append(i)
            for ref in refs.split():
                assert ref in self.actions, (r, name, ref)
                self.by_step[ref].append(i)
        for r, when, what, refs in self.states:
            assert r in self.rooms, (r, what)
            assert all(ref in self.actions for ref in refs.split()), (r, refs)
        self.optional = {k + "/" + n for k, x in self.quests.items() for n in x.get("optional", [])}
        self.arena = {k for k, v in self.rooms.items() if v[3] in ARENAS}
        self.skip_at = {k: reg["skipAt"].get(k, self.steps[k].split()[-1]) for k in self.skip}
        assert all(v in self.steps[k].split() for k, v in self.skip_at.items())
        assert len(self.arena) == 45 and len(self.skip) == 11 and len(self.ends) == 27
        assert all(r in self.rooms and self.by_room[r] for r in self.zooms)
        assert all(
            len([key for key in self.ends if key.split("/")[0] == k]) == (3 if k in CHOICES else 0)
            for k in self.quests
        )
        assert set(self.steps) == set(self.actions), set(self.steps) ^ set(self.actions)
        assert not any(self.canon(i) in self.arena for k in self.skip for i in self.steps[k].split())
        self.titles = {k: x["title"] for k, x in self.quests.items()}
        self.pairs = {k: {(e[0], e[1]) for e in x.get("edges", [])} for k, x in self.quests.items()}

        self.verify_entrances()
        self.verify_dungeons()

    def verify_entrances(self):
        # A hall label (dNN/) is a diagram link. Its entrance (dNN/entry) is a real
        # Adventure view, including the return to that same view after the last fight.
        exits = {a: {b for b, _ in edges} for a, edges in self.links.items()}
        for n, outside in enumerate(APPROACHES, 1):
            entry, first = f"d{n:02d}/entry", f"d{n:02d}/A1"
            assert self.rooms[entry][3] == "room", entry
            assert entry in exits[outside] and {outside, first} <= exits[entry], entry
        # The race already has its own Adventure starting line.
        direct = {(a, b) for a in exits if "/" not in a for b in exits[a] & self.arena}
        assert direct == {("start", "d08/A9")}, direct
        assert self.zooms["z07"] == "d04/entry"
        assert "vout" in exits["d02/entry"] and "vout" not in exits["song"]
        assert self.rooms["d09/entry"][3] == "room"
        assert {a for a in exits if "d09/entry" in exits[a]} == {*FINALE.values(), "d09/B1"}
        assert {a for a in exits if "d09/B1" in exits[a]} == {"d09/entry"}
        assert exits["d09/entry"] == {"d09/B1", "turn"}
        assert exits["d09/B1"] == {"d09/entry"}

    def verify_dungeons(self):
        # The first seven diagrams embed the same quest records. The finale is authored
        # separately in the dungeon document, with blocks per army and per route.
        src = DUNGEON.read_text(encoding="utf-8-sig")
        for field in ("dockData", "siegeData", "riverData", "bridgeData", "vaultData", "wellData"):
            data = json.JSONDecoder().raw_decode(src.split(field + "=", 1)[1].strip())[0]
            for item in data if isinstance(data, list) else [data]:
                q = self.quests[item["id"]]
                for key in ("nodes", "edges", "traces", "hints", "bypass"):
                    assert item.get(key) == q.get(key), (item["id"], key)
        a, b = src.split("add('B-D5'", 1)[1].split("add('B-D6'", 1)
        b = b.split("const fieldKey=", 1)[0]
        for num, text in [("08", a), ("09", b)]:
            common = re.findall(r"\bn\('([AB]\d+)'", text)
            for path in "gso":
                route = [id for id in common if (path == "o") == (id in ("A9", "A10", "A11"))]
                for ids in re.findall(r"lineBlock\('" + path + r"','([AB0-9 ]+)'", text):
                    route.extend(ids.split())
                q = "S1.3" if num == "08" else "S2.3"
                trace = next(t[3] for t in self.quests[q]["traces"] if t[0] == path)
                projected = [
                    s for r in trace.split() for s in self.steps[q + "/" + r].split() if s in self.arena
                ]
                assert projected == ["d" + num + "/" + s for s in route], (q, path, projected, route)

    def canon(self, r):
        while r in self.alias:
            r = self.alias[r]
        return r

    def link(self, a, b, t, both):
        if (b, t) not in self.links[a]:
            self.links[a].append((b, t))
        if both and (a, t) not in self.links[b]:
            self.links[b].append((a, t))

    def export(self):
        return dict(
            rooms=self.rooms,
            actions=self.actions,
            ends=self.ends,
            hints=self.hints,
            aliases=self.alias,
            titles=self.titles,
            traces={
                k: [[t[1], t[3]] for t in q.get("traces", []) if t[3]] for k, q in self.quests.items()
            },
            skip=self.skip,
            optional=sorted(self.optional),
            links={k: [list(e) for e in v] for k, v in self.links.items()},
            edges={k: [a[:3] for a in x.get("edges", [])] for k, x in self.quests.items()},
        )


class Player:
    """A policy selects intentions. Walking, visits and re-entry are resolved against real screen edges."""

    def __init__(self, w, profile, path, seed, **opts):
        self.w, self.profile, self.path, self.seed, self.o = w, profile, path, seed, opts
        self.rng = random.Random(seed)
        self.local, self.gear, self.attention, self.chat = PROFILES[profile]
        self.order = "".join(ORDERS[seed % 6])
        self.cross = set()
        self.color = set()
        self.events = []
        self.flags = set()
        self.results = {}
        self.seen = Counter()
        self.bag = set()
        self.picked = {}
        self.used = {}
        self.used_tools = Counter()
        self.seen_refs = set()
        self.cleared = set()
        self.visited_items = set()
        self.score = Counter()
        self.rewards = {}
        self.location = ""
        self.recent = ""
        self.phase = ""
        self.intent = ""
        self.skip_used = set()
        self.arena_visits = Counter()
        self.map_stops = set()
        self.fast = 0
        self.fight = ""

    def has(self, key):
        return key in self.seen_refs

    def choose(self, rate):
        return self.rng.random() < rate

    def route(self, k):
        if k in self.o:
            return self.o[k]
        return self.rng.choice("gso") if self.path == "x" else self.path

    def opt(self, key, rate):
        if key in self.o:
            return self.o[key]
        return self.o.get("all", self.choose(rate))

    def allow(self, a, b, t, target):
        f = self.flags
        if b in self.w.zooms:
            return b == target
        if a in self.w.zooms:
            return True
        if b in self.w.arena and b != target and b not in self.cleared:
            return False
        if b.startswith("d") and "/" in b and not b.startswith("d0" + self.phase + "/"):
            return False
        if a == "ferry" and b == "shore":
            return self.intent.startswith("S1.1/0")
        if b == "vout":
            return a == "d02/entry" and self.results.get("L2") in ("g", "s")
        if b == "d02/A1" and a == "d02/entry":
            return self.has("L2/O1") and "L2" not in self.results
        if a == "vout" and b == "beacon":
            return self.has("L2/C1")
        if a == "d02/A3" and b == "beacon":
            return self.intent == "L2/13"
        if a == "beacon" and b == "camp":
            return self.has("0.2/M1")
        if a == "d03/entry" and b == "d03/A1":
            return "Письмо" in self.bag
        if {a, b} == {"camp", "gates"}:
            return "field" in f
        if a == "camp" and b == "town":
            return self.has("S1.2/O2")
        if {a, b} == {"market", "town"}:
            return self.has("S1.2/S4")
        if {a, b} == {"parade", "town"}:
            return self.has("S1.2/G4")
        if a == "iout" and b == "hub":
            return "S1.2" in self.results
        if a == "cat" and b == "road":
            return "L6" in self.results
        if a == "line" and b == "bridge":
            return False
        if a == "d08/B8" and b in ("line", "bridge"):
            return b == ("line" if self.fight == "g" else "bridge")
        if b == "d09/entry":
            if a == "d09/B1":
                return a in self.cleared
            return "d09/B1" not in self.cleared and a == FINALE.get(self.results.get("S1.3"))
        if a == "d09/entry":
            if "d09/B1" not in self.cleared:
                return b == "d09/B1"
            return b == "turn" and self.has("S2.3/P1")
        if b.startswith("d08/"):
            if "ready" not in f or "Лодка" not in self.bag or len(self.cross) != 3:
                return False
            if a == "d08/entry" and b == "d08/A1":
                return "d08/A3" not in self.cleared and "d08/A9" not in self.cleared
            if b == "d08/A4":
                return (
                    "d08/A3" in self.cleared
                    and self.has("S1.3/D1")
                    and self.fight == {"gold": "g", "grey": "s"}.get(t)
                )
            if b == "d08/A9":
                return "d08/A1" not in self.cleared and self.fight == "o"
        if a in ("roads", "strait") or b in ("roads", "strait"):
            return self.intent.startswith("S2.2/")
        if {a, b} == {"stores", "d01/gap"}:
            return "sling" in f and "L1" not in self.results
        if (a, b) == ("d01/entry", "port"):
            return "d01/B6" in self.cleared
        if b == "d04/deck" and a in ("red", "d04/entry"):
            return "deck" in f
        if b == "d04/A6" and "water" in f:
            return False
        if b == "d04/barge":
            return "deck" in f and self.has("L4/G2")
        if b == "d04/machine" and a == "d04/barge":
            return "d04/B8" in self.cleared
        if b == "d04/plate":
            return "water" not in f and "d04/B8" in self.cleared
        if b == "d04/machine":
            return "water" in f
        if b == "river" and a == "d04/plate":
            return self.has("L4/S3")
        if b == "river" and a == "d04/machine":
            return self.has("L4/G5")
        if b == "d05/helm":
            return self.has("L5/B2") and "peace" not in f
        if b == "d05/workers" and a == "d05/entry":
            return self.has("L5/G2")
        if b == "d05/light":
            return not self.has("L5/S1")
        if b == "d05/remains":
            return self.has("L5/S1")
        if {a, b} == {"glass", "d06/lift"}:
            return "ladder" in f
        if b == "d06/rose":
            return self.has("L6/G1") and self.has("L6/M1")
        if b == "d06/mould":
            return self.has("L6/S2")
        if b == "d06/down":
            return self.has("L6/O1")
        if a == "hub" and b == "d07/pane":
            return "pane" in f and "varn" not in f
        if b == "d07/still":
            return "varn" in f
        if a == "d07/B6" and b == "hub":
            return self.intent == "P3/P8"
        if a == "d07/entry" and b == "d07/A1" and "pane" in f:
            return False
        return True

    def walk(self, dest):
        dest = self.w.canon(dest)
        if self.location == dest:
            return
        if not self.location:
            assert dest == "bank"
            self.enter(dest, "start")
            return
        prev = {self.location: ("", "")}
        pending = deque([self.location])
        while pending and dest not in prev:
            a = pending.popleft()
            for b, t in self.w.links[a]:
                if b not in prev and self.allow(a, b, t, dest):
                    prev[b] = (a, t)
                    pending.append(b)
        if dest not in prev:
            raise ValueError(
                (self.intent, self.location, "→", dest, self.phase, self.results, self.events[-3:])
            )
        route = []
        s = dest
        while s != self.location:
            a, t = prev[s]
            route.append((s, t))
            s = a
        for b, t in reversed(route):
            self.enter(b, t)

    def travel(self, dest):
        assert dest in self.map_stops and self.location not in self.w.arena and "ready" not in self.flags
        if self.location in self.w.zooms:
            self.walk(self.w.zooms[self.location])
        self.enter(dest, "map")
        self.fast += 1

    def enter(self, s, how):
        self.location = s
        self.seen[s] += 1
        self.events.append([s, how, [], []])
        if s in self.w.stops:
            self.map_stops.add(s)
        # A glance at the second bench and back is still the same visit for
        # incidental inspections. Do not reroll the tabletop or advance the RNG.
        if how == "zoom" and (s == "z41" or (len(self.events) > 1 and self.events[-2][0] == "z41")):
            return
        if s in self.w.arena:
            self.arena_visits[s] += 1
            if s not in self.cleared:
                self.cleared.add(s)
                self.note("Пройти арену")
            else:
                self.note("Пройденный участок")
        if not self.o.get("bare") and s not in self.w.arena:
            for i in self.w.by_room[s]:
                obj = self.w.objects[i]
                if (
                    i not in self.visited_items
                    and obj[1] == "look"
                    and not obj[4]
                    and self.choose(self.attention)
                ):
                    self.note("Осмотр · " + obj[2])
                    self.visited_items.add(i)
        if s == "district" and "browse" in self.flags and not self.has("0.4/P4"):
            self.reward(5)

    def reward(self, threshold):
        if threshold in self.rewards:
            return
        eligible = [path for path in self.score if self.score[path] >= threshold]
        if not eligible:
            return
        path = self.path if self.path in eligible else max(eligible, key=self.score.get)
        self.rewards[threshold] = path
        if threshold == 1:
            assert self.location == "vh" and self.has("S2.1/intro4")
            self.note("Ирвель · выбрать подсказки · " + PATHS[path])
        elif threshold == 3:
            assert self.location == "garden"
            self.visited_items.update(
                i for i in self.w.by_room["garden"] if self.w.objects[i][2] == "Три изделия старшей наследницы"
            )
            self.note("Верстак наследницы · выбрать фактуру · " + PATHS[path])
        else:
            assert threshold == 5 and self.location == "district"
            self.note("Подойти ко второму верстаку")
            self.walk("z41")
            self.visited_items.update(self.w.by_room["z41"])
            self.note("Уложить основание и пластины · поставить перемычку " + {"g": "З1", "s": "С1", "o": "Д5"}[path])
            self.tool("Ф/Ф")
            self.note("Совместить риски и повторить залп Ф/Ф")
            self.tool("Ф/Ф")
            self.take("Путевой усилитель")
            self.walk("district")

    def note(self, msg):
        if msg not in self.events[-1][3]:
            self.events[-1][3].append(msg)

    def take(self, name):
        if name in self.bag:
            return
        source = {
            "Ребро · полоса": "Собранный усилитель",
            "Ребро · отражение": "Вставка под плитой",
            "Центр · возврат волн": "Центральный усилитель",
            "Ребро · повтор": "Вставка с двумя соловьями",
            "Лён": "Льняная прядь",
            "Расписка": "Первая расписка",
            "Роза": "Маленькая роза",
            "Осколки": "Сросшиеся осколки",
            "Первый Синий": "Первый Синий резонатор",
            "Письмо": "Запечатанное письмо",
        }.get(name, name)
        expected = "z28" if name == "Лодка" else self.w.pickups[source]
        assert self.location == expected, (name, expected, self.location)
        self.picked[name] = self.location
        self.bag.add(name)
        self.note("+ " + name)

    def use(self, name):
        assert name in self.bag, (name, self.intent)
        self.used.setdefault(name, []).append(self.location)
        self.note("Применить · " + name)

    def tool(self, name):
        self.used_tools[name] += 1
        self.note(name)

    def action(self, ref, screen=None):
        self.intent = ref
        w = self.w
        assert ref in w.steps, ref
        k, key = ref.split("/")
        self.phase = {
            "L1": "1",
            "L2": "2",
            "S1.2": "3",
            "L4": "4",
            "L5": "5",
            "L6": "6",
            "P3": "7",
            "S1.3": "8",
            "S2.3": "9",
            "S2.4": "9",
        }.get(k, "0")
        if ref in w.optional and self.o.get("bare"):
            raise ValueError(ref)
        # One physical item, even if it is picked up before its quest starts.
        if ref == "L1/K02" and "Мерная полоска" not in self.bag:
            self.walk("z02")
            self.note("Не хватает мерной полоски")
            self.walk("z01")
            self.take("Мерная полоска")
        if ref == "L4/K07" and not self.use_bar:
            self.walk("z07")
            self.note("Обнаружить течь")
            self.walk("river")
            self.take("Лён")
        if ref == "L5/B2":
            self.flags.add("defeated")
        if ref == "P3/R1":
            self.flags.add("varn")
        if ref == "L4/G3":
            self.flags.add("water")
        route = (screen or w.steps[ref]).split()
        if ref == "S1.3/P1" and self.location == "z30":
            route = ["z30"]
        if ref == "L6/P3":
            route = ["cat"]
        skip = ref in w.skip and self.use_bar and not (ref == "L1/K03" and not self.sling)
        for s in route:
            self.walk(s)
            if skip and s == w.skip_at[ref]:
                assert s not in w.arena
                self.tool("К↷ " + ref)
                self.skip_used.add(ref)
            if ref == "L4/G4":
                if s == "d04/machine":
                    self.take("Голубой маяк")
                if s == "d04/mill":
                    self.use("Голубой маяк")
            if ref == "L6/M1" and s == "z09":
                self.take("Осколки")
            if ref not in self.events[-1][2]:
                self.events[-1][2].append(ref)
            if k == "L2":
                part = {
                    "P1": "H1",
                    "O1": "O1",
                    "G1": "G1",
                    "G2": "G1",
                    "G3": "G2",
                    "K1": "S1",
                    "S2": "S2",
                    "A1": "A1",
                    "A2": "A2",
                    "A3": "A3",
                    "P3": "P3",
                    "C1": "C1",
                }.get(key)
                if part:
                    pair = "0.1/" + part
                    if pair not in self.events[-1][2]:
                        self.events[-1][2].append(pair)
                    self.seen_refs.add(pair)
            for i in w.by_step[ref]:
                if w.objects[i][0] == self.location:
                    self.visited_items.add(i)
        if skip:
            assert ref in self.skip_used
        self.seen_refs.add(ref)
        self.effects(ref)
        if ref in w.ends:
            assert k not in self.results, (ref, self.results)
            self.results[k] = w.ends[ref]
            self.score[w.ends[ref]] += 1
        if ref.startswith("S2.1/I"):
            self.reward(1)
        if self.location == "garden" and "browse" in self.flags:
            # L3/17 can earn the third point while still at the bench.
            self.reward(3)
        if self.recent and self.recent.split("/")[0] == k and k not in ("S2.1",):
            prev = self.recent.split("/")[1]
            assert (prev, key) in w.pairs[k] or (self.recent, ref) in {
                ("P3/P5", "P3/T1"),
                ("L2/G1", "L2/G3"),
            }, (self.recent, ref)
        self.recent = ref

    def seq(self, k, ids):
        for key in ids.split():
            self.action(k + "/" + key)

    def trace(self, k, name, index=0):
        match = next(t[3] for t in self.w.quests[k]["traces"] if t[0] == name)
        return match.split("|")[index]

    def effects(self, r):
        b = r in self.skip_used
        if r == "S1.1/J1":
            self.flags.add("journal")
            self.take("Журнал")
        if r in ("S1.1/G1", "P1/F1", "P1/F2"):
            self.tool("Ф/Ф")
        if r in ("S1.1/S1", "L3/O1", "L4/S3", "L5/O1", "L6/O2"):
            self.tool("Ковырялка · штатно")
        if r == "L1/K03" and self.sling:
            self.flags.add("sling")
            self.note("Печати двух домов · запись")
        if r == "L1/P10":
            self.take("Гирька Ладьи")
        if r == "L1/K02":
            self.use("Гирька Ладьи")
            self.use("Мерная полоска")
        if r == "L1/P11" and not b:
            self.note("Сравнить нить у тюка")
        if r == "L1/P9":
            self.take("Расписка")
        if r == "L1/09":
            self.use("Расписка")
        if r == "0.2/R1":
            self.take("Первый Синий")
        if r == "0.2/P2":
            self.use("Первый Синий")
            self.tool("С · сигнал")
        if r == "P2/K1" or r == "P4/W3":
            self.use("Первый Синий")
            self.tool("Ф/С" if r == "P2/K1" else "Два Ф/С")
        if r == "P1/R1":
            self.take("Ребро · полоса")
        if r == "P2/B1":
            self.take("Ребро · отражение")
        if r == "P4/K3":
            self.take("Ребро · повтор")
        if r == "P3/P5":
            self.take("Центр · возврат волн")
        if r == "S1.2/P1":
            self.take("Письмо")
        if r in ("S1.2/G2", "S1.2/O1", "S1.2/S4"):
            self.use("Письмо")
        if r == "S1.2/S2":
            self.take("Железный палец")
            self.use("Железный палец")
        if r == "S1.2/D1":
            self.flags.add("field")
            self.use("Письмо")
        if r == "L3/S1":
            self.take("Походные печати")
        if r == "L3/S2":
            self.use("Походные печати")
        if r == "L4/K07" and not b:
            self.use("Лён")
        if r == "L4/P3":
            self.flags.add("deck")
        if r == "L5/28":
            self.flags.add("peace")
        if r == "L6/P2":
            self.flags.add("ladder")
        if r == "L6/K1":
            self.take("Роза")
        if r == "L6/M1":
            if "Роза" not in self.bag:
                self.take("Роза")
            self.use("Роза")
        if r in ("L6/G1", "L6/S1"):
            self.use("Осколки")
        if r == "P3/P4":
            self.flags.add("pane")
        if r == "S2.2/N2":
            self.take("Рулевое весло")
        if r == "S2.2/N3":
            self.use("Рулевое весло")
            self.take("Лодка")
        if r == "S2.2/N4":
            self.take("Второй Синий")
        if r in ("S2.2/W2", "S2.2/E2", "S2.2/N2"):
            color = {"W": "s", "N": "o", "E": "g"}[r[-2]]
            if color not in self.color:
                self.score[color] += 1
                self.color.add(color)
                self.note("+1 · " + PATHS[color])
        if r in ("S2.2/W4", "S2.2/N4", "S2.2/E4"):
            self.cross.add(r[-2])
            self.note("Журнал · × " + str(len(self.cross)))
        if r == "0.4/P1":
            assert len(self.cross) == 3
        if r == "0.4.4/K42":
            assert len(self.cross) == 3 and "Лодка" in self.bag
            self.flags.add("ready")
        if r == "S1.3/O1":
            self.use("Лодка")
        if r == "S1.3/23":
            self.take("Лента победителя")
        if r == "S2.3/O2":
            self.note("Лента остаётся у Бесцветного")
        if r == "P2/F1":
            self.tool("Ф · левый круг")
        if r == "P1/R1":
            self.note("Чертёж · полоса на ребре")
        if r in ("P4/K1", "P4/K2"):
            self.tool("Ф/С · проба")
        if r == "L6/G3":
            self.tool("Волна · перемычка")
        if r == "S1.3/O4":
            self.tool("Волна · последний маяк")
        if r == "L1/P8":
            self.use("Журнал")
        if r == "S2.4/K1" and self.has("P3/T1"):
            self.note("Вопрос о второй строке в книге Тиу")
        if r == "P4/W1" and not b:
            self.tool("Волна · ветки")
        if r == "L6/G1":
            self.tool("Волна · стекло")
        if r == "S2.2/J1":
            self.use("Журнал")

    def play(self):
        o = self.o
        self.use_bar = o.get(
            "bar",
            self.choose(
                {"Путник": 0.32, "Свидетель": 0.12, "Исследователь": 0.55, "Механик": 0.82}[self.profile]
            ),
        )
        self.sling = False
        attention = not o.get("bare") and self.choose(self.attention)
        advice = not o.get("bare") and self.choose(self.chat)
        if attention:
            self.flags.add("browse")
        self.seq("S1.1", self.trace("S1.1", self.route("S1.1")))
        self.seq("S2.1", "intro1 intro2 intro3 intro4")
        if advice:
            voice = self.rng.choice("IVK")
            self.seq("S2.1", voice + "4 " + voice + "5")
            for n in self.w.quests["S2.1"]["topics"]:
                if n["when"] not in ("new", "alive") and self.choose(self.chat):
                    self.seq("S2.1", n["id"])
        if attention:
            self.seq("0.1", "M1")
        if self.opt("bench", self.gear):
            self.seq("P1", "W0 T1 K1 K2 F1 K3 F2 R1")
        if o.get("early", attention):
            self.walk("z01")
            self.take("Мерная полоска")
        memory = self.opt("memory", self.gear)
        late = memory and self.seed % 5 == 1
        if memory and not late:
            self.seq("P2", "T1 F1" if attention else "T1")
        self.seq("0.1", "P1")
        if self.opt("treasury", self.local):
            way = self.route("L1")
            self.sling = way != "g"
            if way == "g":
                self.seq("L1", "P4 A1 A2 A3 P2")
                self.action("L1/K03", "d01/gap")
                self.seq("L1", "A4 A5 B6 07 P5")
            else:
                if way == "o" and self.choose(0.36) and not o.get("bare"):
                    way = "t"
                seq = self.trace(
                    "L1", way, o.get("variants", {}).get("L1", 1 if way == "o" and advice else 0)
                )
                if way == "s" and advice and not self.use_bar:
                    a, b = seq.split(" P11")
                    self.seq("L1", a)
                    self.walk("port")
                    self.note("Подсказка красильщика")
                    self.seq("L1", "P11" + b)
                else:
                    self.seq("L1", seq)
        elif attention:
            self.seq("L1", "P4 X1")
        sea = self.route("L2")
        first = "P1 "
        if sea != "o" and o.get("retreat"):
            first += "O1 " + " ".join(["A1", "A2", "A3"][: int(o["retreat"])]) + " P1 "
        if sea == "g":
            if attention:
                self.walk("port")
                self.note("Запомнить ответ грузчиков")
            self.seq("L2", first + ("G1 G3" if attention else "G1 G2 G3") + " 11 C1 P3")
        elif sea == "s":
            self.seq("L2", first + ("S1 " if advice else "") + "K1 S2 12 C1 P3")
        else:
            self.seq("L2", "P1 O1 A1 A2 A3 13 P3")
        self.seq("0.2", "P1 K1 K2 B1 R1")
        delayed = memory and not late and self.seed % 3 == 0
        if memory and delayed:
            self.seq("P2", "M1 X1")
        if memory and not delayed:
            if not late:
                self.seq("P2", "M1")
            self.travel("vh")
            if late:
                self.seq("P2", "T1 L1")
            else:
                self.action("P2/R1", "z12")
            self.seq("P2", "K1 B1")
            self.travel("beacon")
        self.seq("0.2", "P2 M1 P3")
        siege = self.route("S1.2")
        if siege == "o" and o.get("after_field"):
            siege = "late"
        prefix = self.trace("S1.2", siege).removesuffix(" P5")
        if advice and siege in ("g", "s"):
            prefix = prefix.replace("D1 ", "D1 K1 ")
        self.seq("S1.2", prefix)
        garden = self.opt("garden", self.gear)
        if self.opt("court", self.local):
            self.seq("S1.2", "U1")
            heir = self.route("L3")
            seq = self.trace("L3", heir, self.seed % 2)
            if garden:
                pre, post = seq.split("P2 ")
                self.seq("L3", pre + "P2")
                self.birds(advice)
                self.seq("L3", post)
            else:
                self.seq("L3", seq)
        elif garden:
            self.birds(advice)
        self.seq("S1.2", "P5")
        self.seq("S2.2", "P1 M1 J0")
        if delayed:
            self.travel("vh")
            self.action("P2/R1", "z12")
            self.seq("P2", "K1 B1")
            self.travel("hub")
        if attention:
            self.walk("z31")
            self.tool("Волна · водомер")
            self.visited_items.update(self.w.by_room["z31"])
        tasks = []
        if self.opt("river", self.local):
            tasks.append("L4")
        if self.opt("war", self.local):
            tasks.append("L5")
        if self.opt("cat", self.local):
            tasks.append("L6")
        if self.opt("well", self.gear):
            tasks.append("P3")
        self.rng.shuffle(tasks)
        if o.get("orderly"):
            tasks.sort()
        for i, k in enumerate(self.order):
            while tasks and (i == 2 or self.choose(0.53)):
                self.detour(tasks.pop(0), advice)
            self.crossing(k, advice)
            if i < 2:
                self.action("S2.2/J0", self.location)
        assert len(self.cross) == 3 and self.color == set("gso")
        self.action("S2.2/P3", self.location)
        self.seq("0.4", "P1 P2 K1 P3 P4")
        var = "V2" if "varn" in self.flags else "V1" if "pane" in self.flags else "V0"
        self.seq("0.4.4", "P1 " + var + " P2 P3 " + ("I1 " if attention else "") + "P4 K42")
        self.fight = self.route("S1.3")
        self.seq("S1.3", self.trace("S1.3", self.fight))
        self.seq("S2.3", self.trace("S2.3", self.fight))
        self.seq("S2.4", "R1 W1 P1 K1 P2 P3")
        assert self.location == "return" and "journal" in self.flags and self.seen["d09/B1"] == 1
        assert "Первый Синий" in self.bag and "Второй Синий" in self.bag
        assert sum(self.score.values()) == len(self.results) + 3
        assert self.seen["z41"] == int(5 in self.rewards) == int("Путевой усилитель" in self.bag)
        assert ("d08/A9" in self.cleared) == (self.fight == "o") and ("d08/A1" in self.cleared) == (
            self.fight != "o"
        )
        self.verify_transitions()
        if o.get("bare"):
            assert not (self.seen_refs & self.w.optional)
        return self

    def verify_transitions(self):
        screens = [event[0] for event in self.events]
        for n in range(1, 9):
            first = f"d{n:02d}/A1"
            if first in self.cleared:
                assert screens[screens.index(first) - 1] == f"d{n:02d}/entry", first
        if "d01/B6" in self.cleared:
            i = screens.index("d01/B6")
            assert screens[i + 1 : i + 3] == ["d01/entry", "port"]
        if "vout" in self.seen:
            assert screens[screens.index("vout") - 1] == "d02/entry"
        if self.fight == "o":
            assert screens[screens.index("d08/A9") - 1] == "start"
        else:
            i, j = screens.index("d08/A3"), screens.index("d08/A4")
            assert screens[i + 1 : j] == ["d08/entry", "line", "z30", "line", "d08/entry"]
        i = screens.index("d09/B1")
        assert screens[i - 2 : i + 3] == [
            FINALE[self.fight],
            "d09/entry",
            "d09/B1",
            "d09/entry",
            "turn",
        ]
        assert "S2.3/P1" in self.events[i + 1][2]

    def birds(self, advice):
        self.seq("S1.2", "U2")
        self.seq("P4", "P1 W1 " + ("K1 K2 " if advice else "") + "W2 W3 K3 R1")

    def crossing(self, k, advice):
        # The crosses are automatic on the current screen, never a trip back to the model.
        ids = {
            "E": "E1 E2 E3 E4" if advice else "E2 E3 E4",
            "N": "N1 N2 N3 N4",
            "W": "W1 W2 W3 W4" if advice else "W2 W3 W4",
        }
        self.seq("S2.2", ids[k])
        self.action("S2.2/J1", self.location)

    def detour(self, k, advice):
        if k == "P3":
            mode = self.o.get("varn", self.rng.choice(["win", "win", "later", "back", "lost", "leave"]))
            start = "J0" if self.has("S2.1/V2") else ("P1" if advice else "H1")
            self.seq("P3", start + " P6 P7 P2 P4")
            if mode in ("back", "later"):
                self.seq("P3", "P8")
            if mode == "back":
                return
            if mode == "later":
                self.seq("P3", "J1 P4")
            self.seq("P3", "I1 B6")
            if mode == "lost":
                self.cleared.discard("d07/B6")
                self.note("Поражение")
                self.seq("P3", "P8")
                return
            self.seq("P3", "R1")
            if mode == "leave":
                self.seq("P3", "X1 T1 P5")
            else:
                self.seq("P3", "P5 T1" if advice else "P5")
            self.walk("hub")
            return
        way = self.route(k)
        opt = 0
        if k == "L4" and way == "s" and (advice or self.o.get("repair")):
            opt = 1
        if k == "L6" and way in ("s", "g") and self.seed % 2:
            opt = 1
        if k in self.o.get("variants", {}):
            opt = self.o["variants"][k]
        ids = self.trace(k, way, opt)
        if k == "L4" and way == "o" and advice:
            ids = ids.replace("O1 O3", "O1 O2 O3")
        self.seq(k, ids)

    def useful(self):
        history = set()
        for s, kind, refs, ops in self.events:
            back = s in history and (kind != "zoom" or s in self.w.zooms)
            productive = back and bool(refs or any(x.startswith(("+ ", "Применить", "К↷")) for x in ops))
            yield productive
            history.add(s)

    def metrics(self):
        return [
            len(self.events),
            len(self.seen),
            sum(v for k, v in self.seen.items() if k in self.w.zooms),
            len(self.arena_visits),
            len(self.picked),
            len(self.used),
            sum(self.useful()),
            len(self.skip_used),
            self.fast,
            sum(e[1] == "short" for e in self.events),
            len(self.results),
            len(self.visited_items),
        ]

    def example(self):
        return dict(
            profile=self.profile,
            path=self.path,
            seed=self.seed,
            order=self.order,
            stats=self.metrics(),
            events=[a + [int(b)] for a, b in zip(self.events, self.useful())],
            outcomes=self.results,
            gear=[[x, s, self.used.get(x, [])] for x, s in self.picked.items()],
            tools=dict(self.used_tools),
            score=dict(self.score),
        )


def experiment(w, seeds=36):
    metrics = []
    tests = []
    examples = []
    screens = defaultdict(Counter)
    refs = Counter()
    outcomes = Counter()
    rewards = Counter()
    skips = Counter()
    rep = Counter()

    def tally(p):
        for s in p.seen:
            screens[s]["runs"] += 1
            screens[s]["visits"] += p.seen[s]
        for (r, how, steps, ops), reason in zip(p.events, p.useful()):
            screens[r]["business"] += int(reason)
            screens[r]["transit"] += int(not steps and not ops)
        refs.update(p.seen_refs)
        rewards.update(p.rewards.items())
        skips.update(p.skip_used)
        for k, r in p.results.items():
            outcomes[k + "/" + r] += 1

    for i, profile in enumerate(PROFILES):
        for j, path in enumerate(PATHS):
            rows = []
            for n in range(seeds):
                p = Player(w, profile, path, n).play()
                rows.append(p.metrics())
                tally(p)
                if n == i + 2 * j:
                    examples.append(p.example())
            metrics.append([profile, path] + [round(mean(col), 2) for col in zip(*rows)])
    count = seeds * len(PROFILES) * len(PATHS)
    assert set(screens) == {s for s, v in w.rooms.items() if v[3] != "entry"}
    assert set(refs) == set(w.actions)
    assert len(outcomes) == 27 and set(skips) == set(w.skip)
    assert set(rewards) == set(product((1, 3, 5), "gso"))
    hints, textures, amps = (sum(rewards[n, p] for p in "gso") for n in (1, 3, 5))
    assert amps == screens["z41"]["visits"] < count
    assert max(hints, textures, amps) <= count
    tests.append(
        [
            "Политики движения",
            count,
            "Все девять троек исходов встречаются в выборке. На каждом пороге представлены все три Пути. "
            f"Прохождения с подсказками Ирвеля — {hints}, с фактурой — {textures}, с путевым усилителем — {amps}.",
        ]
    )
    shortest = None
    cnt = 0
    for variant in product("gso", repeat=4):
        for i in range(len(ORDERS)):
            p = Player(
                w,
                "Путник",
                "x",
                i,
                **dict(zip(("S1.1", "L2", "S1.2", "S1.3"), variant)),
                all=False,
                bare=True,
                bar=False,
            ).play()
            assert len(p.results) == 4 and len(p.cleared) == 1 + (3 if variant[1] == "o" else 0) + (
                3 if variant[2] != "o" else 0
            ) + (8 if variant[3] != "o" else 3)
            assert not p.skip_used and not p.has("P3/P4") and not p.rewards
            if not shortest or len(p.events) < len(shortest.events):
                shortest = p
            cnt += 1
    tests.append(
        [
            "Основная дорога без советов",
            cnt,
            "Все 81 сочетание переправы, моря, осады и финала в шести порядках трёх закрытых дорог. Без местных историй, усилений и обходов.",
        ]
    )
    examples.append(dict(shortest.example(), title="Только сюжет"))
    no_hints = Counter()
    for path in "gso":
        for seed in range(len(ORDERS)):
            p = Player(
                w, "Исследователь", path, seed, all=True, bare=True, bar=False, varn="win", repair=True
            ).play()
            assert len(p.results) == 9 and all(v == path for v in p.results.values())
            assert (
                not p.skip_used
                and p.has("P1/R1")
                and p.has("P2/B1")
                and p.has("P4/K3")
                and p.has("P3/P5")
            )
            no_hints.update(p.results.items())
    assert len(no_hints) == 27
    tests.append(
        [
            "Полный обход без советов",
            18,
            "Все три пути в шести порядках. В каждом случае пройдены девять историй и доступны три рёберных усилителя и центральная вставка. Обходы К↷ отключены.",
        ]
    )
    largest = Player(
        w,
        "Механик",
        "s",
        6,
        **{"L2": "o", "L1": "g", "all": True, "repair": True, "varn": "win", "bar": False},
    ).play()
    assert len(largest.cleared) == 42 and all(largest.seen[f"d{n:02d}/entry"] for n in range(1, 10))
    examples.append(dict(largest.example(), title="42 арены"))
    tests.append(
        [
            "Длинный маршрут",
            1,
            "Все девять входов и 42 разные арены, включая сердце Левиафана, море, нижний ход, Варна и бой в камере-обскуре.",
        ]
    )
    pairs = []
    bypass = Counter()
    for path in "gso":
        for seed in range(6):
            opts = dict(all=True, repair=True, varn="win", orderly=True)
            regular, bar = [
                Player(w, "Механик", path, seed, bar=b, **opts).play() for b in (False, True)
            ]
            assert (
                regular.results == bar.results
                and regular.score == bar.score
                and regular.cleared == bar.cleared
            )
            bypass.update(bar.skip_used)
            pairs.append([path, seed, len(regular.events), len(bar.events), len(bar.skip_used)])
    assert set(bypass) == set(w.skip), bypass
    tests.append(
        [
            "Ковырялка и обычное решение",
            len(pairs) * 2,
            "В 18 парах меняется только применение К↷. Проверены все 11 обходов, состав арен, очки и исходы совпали внутри каждой пары.",
        ]
    )
    cases = []

    def case(title, **opts):
        p = Player(
            w,
            "Исследователь",
            "g",
            len(cases),
            **{"all": True, "bar": False, "varn": "win", "orderly": True, **opts},
        ).play()
        cases.append([title, len(p.events), len(p.arena_visits), sum(p.useful())])
        return p

    for n in (1, 2, 3):
        p = case("Разворот с A" + str(n) + " в порт", retreat=n)
        assert p.seen["vout"] == 1 and p.seen["song"] > 1
        path = [event[0] for event in p.events]
        i = path.index(f"d02/A{n}")
        assert path[i + 1 : i + 3] == ["d02/entry", "song"]
    p = case("Вернуть письмо после обстрела", after_field=True, **{"S1.2": "o"})
    assert p.seen["camp"] >= 2 and p.results["S1.2"] == "o"
    case("Обратно в трюм после A5", **{"L1": "turn"})
    p = case("Вернуться со склада по стропу", variants={"L1": 1}, **{"L1": "turn"})
    assert p.seen["z03"] == 2 and p.results["L1"] == "o"
    for name, key, ix in [
        ("От ворота вниз", "gs", 0),
        ("К барже после A6", "sg", 0),
        ("К барже после A7", "sg", 1),
        ("К барже после победы", "late", 0),
        ("За ремонтом с настила", "fix", 0),
    ]:
        p = case(name, variants={"L4": ix}, **{"L4": key})
        assert p.arena_visits["d04/B8"] == 1
        if key == "fix":
            path = [event[0] for event in p.events]
            i = path.index("d04/deck")
            j = path.index("d04/deck", i + 1)
            assert path[i + 1] == path[j - 1] == "d04/entry" and "z07" in path[i:j]
        if key == "late":
            examples.append(dict(p.example(), title="Шлюз · смена пути"))
    for i in range(next(t[3] for t in w.quests["L4"]["traces"] if t[0] == "boat").count("|") + 1):
        p = case("К лодке · вариант " + str(i + 1), variants={"L4": i}, **{"L4": "boat"})
        assert p.results["L4"] == "o"
    for k, i, t in [
        ("sg", 0, "От застёжки к миру"),
        ("gs", 0, "От переговоров к бою"),
        ("ret", 0, "К реликвиям после рассвета"),
        ("ret", 1, "К реликвиям от застёжки"),
    ]:
        case("Мосты · " + t, variants={"L5": i}, **{"L5": k})
    for key in ["back", "lost", "leave", "later"]:
        p = case(
            "Колодец · "
            + {
                "back": "уход до встречи",
                "lost": "поражение",
                "leave": "вернуться за вставкой",
                "later": "отложенный бой",
            }[key],
            varn=key,
        )
        assert all(p.arena_visits[f"d07/A{j}"] == 1 for j in (1, 2, 3))
        assert p.seen["d07/entry"] == 1
        assert ("Центр · возврат волн" in p.bag) == (key in ("leave", "later"))
        assert p.has("0.4.4/V1" if key in ["back", "lost"] else "0.4.4/V2")
        if key == "leave":
            examples.append(dict(p.example(), title="Колодец · за вставкой"))
    tests.append(
        [
            "Смена пути и повторные визиты",
            len(cases),
            "Проходы от берега до титров с отдельной проверкой развилок внутри подземелий.",
        ]
    )
    return dict(
        count=count,
        seeds=seeds,
        stats=metrics,
        tests=tests,
        examples=examples,
        cases=cases,
        pairs=pairs,
        screens=screens,
        uses=dict(sorted(refs.items())),
        skips=dict(sorted(skips.items())),
        rewards={str(n): [rewards[n, p] for p in "gso"] for n in (1, 3, 5)},
        ends=outcomes,
    )


def run(src):
    w = World(src, json.loads(block(src, "source")))
    assets = json.loads(block(src, "assets"))
    assert set(w.pickups) == set(w.reg["pickups"])
    assert len({(a["path"], a["old"]) for a in assets}) == len(assets)
    for a in assets:
        assert all(w.canon(s) in w.rooms for s in a["targets"]), a["path"]
        assert a["jpg"].startswith("data:image/jpeg;base64,")
    report = w.export()
    report["profiles"] = {k: [round(p * 100) for p in v] for k, v in PROFILES.items()}
    report["sim"] = experiment(w)
    report["hashes"] = {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in (QUEST, DUNGEON)}
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write", action="store_true", help="Regenerate the embedded report in the atlas"
    )
    args = parser.parse_args()
    src = ATLAS.read_text(encoding="utf-8-sig")
    report = run(src)
    chunk = block(src, "report")
    if args.write:
        start = src.index('<script type="application/json" id="r26-report">') + len(
            '<script type="application/json" id="r26-report">'
        )
        ATLAS.write_bytes((src[:start] + compact(report) + src[start + len(chunk) :]).encode())
    elif json.loads(chunk) != report:
        raise SystemExit("The published report differs. Review changed inputs and rerun with --write.")
    for title, n, _ in report["sim"]["tests"]:
        print(title, n)
    print("OK", len(report["actions"]), "steps,", len(report["sim"]["ends"]), "outcomes")


if __name__ == "__main__":
    main()
