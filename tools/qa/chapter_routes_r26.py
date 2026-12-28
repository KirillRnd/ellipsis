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

if __package__:
    from . import r26_gates as gates
    from .r26_world import LOCKS
else:
    import r26_gates as gates
    from r26_world import LOCKS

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
# Sample contacts, not the number of stamps or coordinates for the final artwork.
MARKS = gates.MARKS
EYES = ("борт корабля", "камень мола", "перекладина")
PROCESSION = ("near", "middle", "far")
NIGHTINGALES = ("left", "right")
BLUE_MICRO = (
    ("z06", "С"), ("quay", "С"), ("z26", "Ф"), ("wharf", "С/С"),
    ("z31", "С/С"), ("red", "С"), ("war", "Ф"), ("z08", "С/С"),
    ("glass", "С"), ("cat", "С"), ("start", "С"),
)
INDIGO_GATES = {
    "0.2/P2": "signal", "0.2/M1": "signal",
    "S1.2/G4": "procession", "S1.2/14": "procession",
    "L3/G3": "audience", "L3/17": "audience", "L3/18": "seals",
    "P4/W3": "fruit", "P4/K3": "fruit",
}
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
        self.objects = [o[:5] for o in reg["objects"]]
        self.states = [s[:4] for s in reg["states"]]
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
        self.micro = defaultdict(dict)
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
        for r, key, name, effect, refs, *signal in reg["micro"]:
            assert self.rooms[r][3] in ("street", "scene", "hub", "zoom") and name and effect
            assert key not in self.micro[r] and len(self.micro[r]) < 2
            assert all(ref in self.actions for ref in refs.split()), (r, refs)
            trigger = signal[0] if signal else "Ф"
            assert len(signal) <= 1 and trigger in ("Ф", "С", "Ф/С", "С/С", "Ф или С", "Любая волна")
            self.micro[r][key] = (name, trigger)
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
        self.gates = {
            (a, b, t): gates.conditions(self, a, b, t)
            for a, exits in self.links.items() for b, t in exits
        }
        self.map_gates = {
            (a, b): gates.map_conditions(self, a, b) for a in self.rooms for b in self.stops
        }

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
                for key in ("nodes", "edges", "traces", "hints", "bypass", "asideItem"):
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
        self.lit = set()
        self.knots = {}
        self.membrane_beat = 0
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
        self.decisions = {}
        self.rewards = {}
        self.location = ""
        self.recent = ""
        self.intent = ""
        self.skip_used = set()
        self.arena_visits = Counter()
        self.defeat_at = None
        self.fast = 0
        self.fight = ""
        self.blue_slots = 0
        self.echoes = set()
        self.pending_glass = ""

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

    def allow(self, a, b, t):
        return gates.matches(self.w.gates.get((a, b, t), False), self)

    def allow_map(self, a, b):
        return gates.matches(self.w.map_gates.get((a, b), False), self)

    def plan_step(self, a, b, t, dest):
        # Agent policy only. A wandering player sees all legal exits, even when
        # the shortest route to a chosen objective would never use one of them.
        if b in self.w.zooms and b != dest:
            return False
        if b in self.w.arena and b != dest and b not in self.cleared:
            return False
        if "/" in b:
            hall = b.split("/")[0] + "/"
            if not any(self.w.zooms.get(s, s).startswith(hall) for s in (dest, self.location)):
                return False
        if b == "d08/A4":
            return t == ("grey" if self.intent == "S1.3/S1" else "gold")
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
                if b not in prev and self.allow(a, b, t) and self.plan_step(a, b, t, dest):
                    prev[b] = (a, t)
                    pending.append(b)
        if dest not in prev:
            raise ValueError(
                (self.intent, self.location, "→", dest, self.results, self.events[-3:])
            )
        route = []
        s = dest
        while s != self.location:
            a, t = prev[s]
            route.append((s, t))
            s = a
        for b, t in reversed(route):
            assert self.allow(self.location, b, t), (self.location, b, t)
            self.enter(b, t)

    def travel(self, dest):
        if self.location in self.w.zooms:
            self.walk(self.w.zooms[self.location])
        assert self.allow_map(self.location, dest), (self.location, dest)
        self.enter(dest, "map")
        self.fast += 1

    def enter(self, s, how):
        self.knots.clear()
        self.membrane_beat = 0
        for fact in gates.effects(self.location, s, how):
            kind, key = fact.split(":", 1)
            if kind == "flag":
                self.flags.add(key)
            else:
                assert kind == "fight" and not self.fight
                self.fight = key
        self.location = s
        self.seen[s] += 1
        self.events.append([s, how, [], []])
        # A glance at the second bench and back is still the same visit for
        # incidental inspections. Do not reroll the tabletop or advance the RNG.
        if how == "zoom" and (s == "z41" or (len(self.events) > 1 and self.events[-2][0] == "z41")):
            return
        if s in self.w.arena:
            self.arena_visits[s] += 1
            if s == self.defeat_at:
                self.defeat_at = None
                self.note("Поражение")
            elif s not in self.cleared:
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
        # A curious player may send a probing wave. Merely entering never gives
        # an interaction. Keep this policy independent of the route RNG.
        if s in self.w.micro and not self.o.get("bare"):
            probe = "browse" in self.flags and (self.seed + len(s)) % 3 != 0
            if self.w.rooms[s][2] == 2:
                # The dock and the chronicle only respond on a later visit.
                if self.o.get("probe_b", probe):
                    self.probe_blue()
            elif self.seen[s] != 1:
                return
            elif self.w.rooms[s][2] == 1:
                if self.o.get("probe_bv", probe):
                    self.probe_indigo()
            elif self.o.get("probe", probe):
                targets = EYES if s == "song" else self.w.micro[s]
                self.violet({t: i for i, t in enumerate(targets)})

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
            if self.blue_slots == 2:
                self.equip_blue(1)
            self.tool("Ф/Ф")
            self.note("Совместить риски и повторить залп Ф/Ф")
            self.tool("Ф/Ф")
            self.take("Путевой усилитель")
            self.walk("district")

    def note(self, msg):
        if msg not in self.events[-1][3]:
            self.events[-1][3].append(msg)

    def remember_reply(self):
        assert self.location == "port"
        self.flags.add("heard_reply")
        self.note("Запомнить ответ грузчиков")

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

    def violet(self, *fronts, after=1):
        """One salvo. Each Ф maps the targets it reached to their arrival times.

        Equal times mean simultaneous contacts at the fixed game rhythm. The
        model consumes hits, not screen coordinates or simulated combat frames.
        Stamps remember hits permanently. Membrane contacts expire after three
        beats. 'after' measures beats since the start of the preceding salvo.
        """
        assert 1 <= len(fronts) <= 3
        hits = defaultdict(lambda: defaultdict(set))
        for instrument, front in enumerate(fronts):
            for target, at in front.items():
                hits[at][target].add(instrument)
        s = self.location
        touched = {target for front in fronts for target in front}
        micro = self.w.micro.get(s, {})
        for key, (name, _) in micro.items():
            if key == "plate" and self.has("P2/K1"):
                continue
            if key == "eyes" and self.has("L2/G3"):
                continue
            targets = EYES if key == "eyes" else (key,)
            if touched.intersection(targets):
                if key == "balance":
                    name += " · " + ("равновесие" if self.has("L1/K02") else "виден перекос")
                self.note("Отклик Ф · " + name)
        if s == "d01/hold":
            self.tool("Ф · клейма")
            self.lit.update(touched.intersection(MARKS))
            ready = self.lit.issuperset(MARKS)
            self.note("Весь ряд горит. Виден пролом" if ready else "В ряду ещё есть тёмные клейма")
            return ready
        if s == "d01/gap":
            self.membrane_beat += after
            struck = set()
            for at, contacts in sorted(hits.items()):
                now = self.membrane_beat + at
                self.knots = {side: until for side, until in self.knots.items() if until > now}
                for side in ("left", "right"):
                    if len(contacts[side]) >= 2 and side not in struck:
                        self.knots[side] = now + 3
                        struck.add(side)
                if len(self.knots) == 2:
                    self.tool("Два Ф/Ф · мембрана")
                    self.flags.add("membrane")
                    self.note("Оба узла отпустили. Открыт ход в желудок")
                    return True
            self.tool("Ф/Ф · один узел" if struck else "Ф · у мембраны")
            if struck:
                self.note("Край мембраны отходит на три такта")
            return False
        if s == "song" and touched.intersection(EYES):
            self.tool("Ф · глаза гавани")
            for at in sorted(hits):
                together = [eye for eye in EYES if eye in hits[at]]
                if len(together) == 3 and self.has("L2/G3") and "L2" not in self.results:
                    self.flags.add("eyes")
                    self.note("Три глаза вспыхнули разом. Преемница подхватывает запев")
                    return True
                if together:
                    self.note("Вспышка · " + ", ".join(together))
        elif micro:
            self.tool("Ф · свободный залп")
        return False

    def violet_action(self, ref):
        # Representative attempts. A failed trial stays on this Adventure screen.
        if ref == "L1/P2" and not self.lit.issuperset(MARKS):
            if not self.violet({t: 1 for t in MARKS[:-1]}):
                self.note("Переставить Ф к тёмному концу ряда")
                if not self.violet({MARKS[-1]: 1}):
                    raise ValueError(ref)
        if ref == "L1/G1" and "membrane" not in self.flags:
            if self.o.get("trial"):
                self.violet({"left": 1}, {"left": 1})
                self.note("Успеть переставить приборы к другому узлу и дать второй залп")
                if not self.violet({"right": 1}, {"right": 1}, after=2):
                    raise ValueError(ref)
            elif not self.violet({"left": 1, "right": 1}, {"left": 1}, {"right": 1}):
                raise ValueError(ref)
        if ref == "L2/G4" and "eyes" not in self.flags:
            if not self.has("L2/G3"):
                raise ValueError("Сначала собрать песню")
            if self.o.get("trial"):
                self.violet(dict(zip(EYES, (1, 3, 2))))
                self.note("Переставить Ф вдоль борта ближе к носу, на равное расстояние от трёх глаз")
            if not self.violet(dict.fromkeys(EYES, 1)):
                raise ValueError(ref)
        if ref == "L2/11" and not ("eyes" in self.flags and self.has("L2/G4")):
            raise ValueError("Три глаза ещё не вспыхнули вместе")

    def probe_indigo(self):
        """An optional shot at the details the player noticed on this visit."""
        purple, blue = {}, {}
        for key, (_, trigger) in self.w.micro[self.location].items():
            target = PROCESSION[0] if key == "eyelids" else key
            if trigger != "С":
                purple[target] = 1
            if trigger in ("С", "Ф/С") and "Первый Синий" in self.bag:
                blue[target] = 1
        if purple or blue:
            self.indigo(*((purple,) if purple else ()), blue=blue or None)

    def indigo(self, *purple, blue=None):
        """Resolve ONE salvo from up to three sources, including at most one С.

        A front maps a target to its arrival time, as in violet(). Only targets
        reached at the same time by both colours have a mixed resonance. There
        is no stored charge from another salvo, except for physical scene changes.
        """
        assert 1 <= len(purple) + (blue is not None) <= 3
        if blue is not None:
            if "Первый Синий" not in self.bag:
                raise ValueError("Синий ещё в фонаре плавучего маяка")
            self.equip_blue(1)
            self.use("Первый Синий")
        blue = blue or {}
        touched = set().union(*purple)
        mixed = {k: t for k, t in blue.items() if any(front.get(k) == t for front in purple)}
        room = self.location
        for key, (name, trigger) in self.w.micro.get(room, {}).items():
            targets = PROCESSION if key == "eyelids" else (key,)
            for target in targets:
                if trigger == "Ф/С":
                    if target in mixed and not (key == "peacock" and self.has("L3/G2")):
                        self.note("Отклик Ф/С · " + name)
                    continue
                if key in ("reflector", "eyelids") and target in mixed:
                    continue  # The full response supersedes a momentary twitch.
                for color, hits in (("Ф", touched), ("С", blue)):
                    if target in hits and trigger in (color, "Ф или С", "Любая волна"):
                        self.note("Отклик " + color + " · " + name)

        f = self.flags
        if room == "beacon":
            if "glass" in blue:
                f.add("glass")
                self.note("С · стекло горит")
            if "glass" in f and "reflector" in mixed:
                f.add("signal")
                self.tool("Ф/С · отражатель направил луч за стену")
                self.note("Ответила башня у гавани")
                return
            if "glass" in blue:
                self.tool("С · свет упал на стену")
                return
        if room == "parade" and any(k in mixed for k in PROCESSION):
            bows = sorted((k for k in PROCESSION if k in mixed), key=mixed.get)
            self.tool("Ф/С · поклоны за залп · " + str(len(bows)) + " из 3")
            if len(bows) == 3 and self.has("S1.2/G3"):
                f.add("procession")
                if len({mixed[k] for k in bows}) == 3:
                    self.note("Птицы поклонились по очереди")
                self.note("Путь свиты открыт")
            else:
                self.note("Птицы выпрямились")
            return
        if room == "garden":
            if "peacock" in mixed:
                f.add("fan")
                self.tool("Ф/С · раскрыть зеркальный хвост")
            # Only the last step of travel is modelled for each branch. The
            # number of preceding notches depends on the final scene artwork.
            for branch in ("branch_left", "branch_right"):
                if branch in touched or branch in blue:
                    f.add(branch)
            if {"branch_left", "branch_right"} <= f:
                f.add("branches")
            if "branches" in f and all(k in mixed for k in NIGHTINGALES):
                if mixed["left"] == mixed["right"]:
                    f.add("fruit")
                    self.tool("Два Ф/С · клювы одновременно раскрыли плод")
                    return
                self.note("Клювы ударили вразнобой. Плод снова закрылся")
            if any(k in mixed for k in NIGHTINGALES):
                self.tool("Ф/С · проба соловьёв")
                return
            if {"branch_left", "branch_right"} & (touched | blue.keys()):
                self.tool("Волна · ветки")
                return
            if "peacock" in mixed:
                return
        kind = "Ф/С" if mixed else "Ф и С" if blue and purple else "С" if blue else "Ф"
        self.tool(kind + " · свободный залп")

    def indigo_action(self, ref, skip):
        """Choose representative shots. Validate their result before recording a step."""
        f = self.flags
        if ref == "0.2/R1" and not self.has("0.2/B1"):
            raise ValueError("Фонарь ещё закрыт")
        if ref == "0.2/P2" and "signal" not in f:
            if self.o.get("split_post"):
                self.indigo(blue={"glass": 1})
            signal = {"reflector": 2}
            if "glass" not in f:
                signal["glass"] = 1
            self.indigo({"reflector": 2}, blue=signal)
        elif ref == "S1.2/G4" and "procession" not in f:
            if self.o.get("trial_bv"):
                self.indigo({"near": 1}, blue={"near": 1, "middle": 2, "far": 3})
                self.note("Переставить Ф и С симметрично по сторонам от ряда")
            row = dict(zip(PROCESSION, (1, 2, 3)))
            self.indigo(row, blue=row)
        elif ref == "L3/G3":
            if not (self.has("L3/G1") and self.has("L3/G2")):
                raise ValueError("Сначала предложить личный приём по свитку")
            if "fan" not in f:
                self.indigo({"peacock": 1}, blue={"peacock": 1})
            else:
                self.note("Раскрытый ранее хвост остался на месте")
            if "fan" in f:
                f.add("audience")
                self.note("В отражении виден проситель. Наследница согласна вести приём")
        elif ref == "L3/S2" and self.location == "z05":
            assert "Походные печати" in self.bag
            self.note("Собрать матрицы и рукояти по меткам. Проверить оттиски на воске")
            f.add("seals")
        elif ref == "P4/W1":
            if skip:
                f.update(("branch_left", "branch_right", "branches"))
            else:
                self.indigo({"branch_left": 1})
                self.indigo({"branch_right": 1})
        elif ref in ("P4/K1", "P4/K2"):
            bird = "left" if ref == "P4/K1" else "right"
            self.indigo({bird: 1}, blue={bird: 1})
        elif ref == "P4/W3" and "fruit" not in f:
            if self.o.get("trial_bv"):
                late = {"left": 1, "right": 2}
                self.indigo(late, blue=late)
            both = dict.fromkeys(NIGHTINGALES, 1)
            if self.o.get("single_pair"):
                self.note("Ф и С · одна пара достаёт обе груди одновременно")
                self.indigo(both, blue=both)
            else:
                self.note("Ф и С · один Синий на двух Фиолетовых")
                self.indigo({"left": 1}, {"right": 1}, blue=both)
        needed = INDIGO_GATES.get(ref)
        if needed and needed not in f:
            raise ValueError((ref, needed))

    def equip_blue(self, count):
        """A player decision on the drawing. Picking up an instrument never equips it."""
        owned = int("Первый Синий" in self.bag) + int("Второй Синий" in self.bag)
        if not 1 <= count <= owned:
            raise ValueError("Для этой расстановки не хватает Синих")
        if self.blue_slots != count:
            self.blue_slots = count
            self.note("Чертёж · " + ("Ф–С–С" if count == 2 else "Ф–Ф–С"))

    def blue_salvo(self, *blues, purple=None):
        """One front per physical source. Contacts are arrival times in the same salvo."""
        if not (blues or purple) or len(blues) > self.blue_slots:
            raise ValueError("Проверить расстановку на Чертеже")
        assert self.location not in self.w.arena
        for item in ("Первый Синий", "Второй Синий")[:len(blues)]:
            self.use(item)
        purple = purple or {}
        hits = set().union(*blues)
        mixed = {k for b in blues for k, t in b.items() if purple.get(k) == t}
        double = {k for k in hits if len(blues) == 2 and k in blues[0] and blues[0][k] == blues[1].get(k)}
        targets = {"Ф": purple, "С": hits, "Ф/С": mixed, "С/С": double}
        room, f = self.location, self.flags
        if room == "wharf" and "М4" in hits and "М4" not in double:
            self.note("Стекло едва светится. Трасса не видна")
        for key, (name, trigger) in self.w.micro.get(room, {}).items():
            if key in targets[trigger] and (key != "М8" or "peace" in f):
                self.echoes.add(key)
                self.note("Отклик " + trigger + " · " + key + " · " + name)

        if room == "z26" and "ship" in mixed:
            f.add("berth")
            self.tool("Ф/С · клеймо судна Астарима проявило место в караване")
        elif room == "z06" and "plate" in double and "aligned" in f:
            f.add("imprint")
            self.tool("С/С · оставить контур берегов на неподвижном стекле")
        elif room == "d04/mill" and "lamp" in mixed and "mounted" in f:
            if "gardens" in f:
                f.add("canal")
                self.tool("Ф/С · огни дошли до садов")
            else:
                f.discard("canal")
                self.tool("Ф/С · огни оборвались у засыпанного канала")
        elif room == "z08" and "outposts" in mixed and "cleared_tablet" in f:
            f.add("meeting")
            self.tool("Ф/С · между знаками видны обе заставы на пути к встрече")
        elif room in ("z38", "d06/rose") and "joint" in hits:
            model = room == "z38"
            if ("shards" if model else "graft") not in f:
                return
            if "joint" in double:
                f.add("arch" if model else "span")
                self.tool("С/С · " + ("дуга сохранилась в зеркале" if model else "перейти по живой перемычке"))
            else:
                self.tool("С · нити тянутся навстречу и втягиваются обратно")
        elif room == "z31" and (hits or purple):
            self.tool("Волна · водомер")
            self.note("Сегодняшний уровень · " + {
                "g": "вода в отводах к садам", "s": "вода за стеной", "o": "вода у верхних дверей",
            }.get(self.results.get("L4"), "ниже прежней линии"))
        else:
            kind = next((k for k in ("С/С", "Ф/С", "С", "Ф") if targets[k]), "Промах")
            self.tool(kind + " · свободный залп")

    def probe_blue(self):
        for key, (_, signal) in self.w.micro[self.location].items():
            if key in self.echoes or (key == "М8" and "peace" not in self.flags):
                continue
            if signal == "С/С":
                if "Второй Синий" not in self.bag:
                    if key == "М4" and self.seen["wharf"] == 1:
                        self.blue_salvo({key: 1})
                    continue
                self.equip_blue(2)
                self.blue_salvo({key: 1}, {key: 1})
            elif signal == "Ф":
                self.blue_salvo(purple={key: 1})
            else:
                self.blue_salvo({key: 1})

    def imprint(self):
        assert self.location == "z06" and self.has("S2.2/M1")
        self.note("Совместить берега в положении Сближения")
        self.flags.add("aligned")
        self.equip_blue(2)
        self.blue_salvo({"plate": 1}, {"plate": 1})

    def blue_action(self, ref):
        room, f = self.location, self.flags
        if ref == "S2.2/E2" and room == "z26":
            self.blue_salvo({"ship": 1}, purple={"ship": 1})
        elif ref == "0.4/K1":
            assert self.has("0.4/P2") and len(self.cross) == 3
            if "imprint" not in f:
                self.imprint()
            else:
                self.note("На стекле сохранился прежний отпечаток берегов")
            assert "imprint" in f
            self.note("Повернуть рукоятку. Диски расходятся, контур неподвижен")
            f.discard("aligned")
            self.note("Следующее Сближение совпало с контуром. Прокрутить дальше")
            f.add("cycle")
        elif ref == "L4/G4" and room == "d04/mill":
            self.use("Синий маяк")
            f.add("mounted")
            if self.o.get("trial_b"):
                self.blue_salvo({"lamp": 1}, purple={"lamp": 1})
                assert "canal" not in f
            self.note("Развернуть маяк к садам")
            f.add("gardens")
            self.blue_salvo({"lamp": 1}, purple={"lamp": 1})
        elif ref == "L5/G2" and room == "d05/workers":
            self.note("Рабочие расчистили участок между знаками застав")
            f.add("cleared_tablet")
        elif ref == "L5/G2" and room == "z08":
            self.blue_salvo({"outposts": 1}, purple={"outposts": 1})
        elif ref == "L6/G1":
            if "shards" not in f:
                self.place_shards()
            else:
                self.note("Вернуться к осколкам над зеркалом")
            self.equip_blue(2)
            self.blue_salvo({"joint": 1}, {"joint": 1})
            self.note("По отражению переставить осколки в оставшихся разрывах")
        elif ref == "L6/G2" and room == "d06/rose":
            assert "arch" in f
            f.add("graft")
            self.note("Привить стекло к двум рёбрам. Выбран №31")
        elif ref == "L6/G3":
            self.equip_blue(2)
            self.blue_salvo({"joint": 1}, {"joint": 1})
        required = {
            "S2.2/E2": "berth", "S2.2/E3": "berth", "0.4/P3": "cycle",
            "L4/G5": "canal", "L5/G3": "meeting", "L6/G1": "arch",
            "L6/G2": "arch", "L6/G3": "span", "L6/31": "span",
        }.get(ref)
        if required and required not in f:
            raise ValueError((ref, room, required))

    def place_shards(self):
        assert self.location == "z38" and self.has("L6/M1")
        self.use("Осколки")
        self.flags.add("shards")
        self.note("Разместить осколки на верхних узлах")

    def action(self, ref, screen=None):
        self.intent = ref
        w = self.w
        assert ref in w.steps, ref
        if not gates.matches(gates.choice_open(ref), self):
            raise ValueError(("Выбор уже сделан или не подтверждён", ref, self.location))
        k, key = ref.split("/")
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
        route = (screen or w.steps[ref]).split()
        if ref == "S1.3/P1" and self.location == "z30":
            route = ["z30"]
        if ref == "L6/P3":
            route = ["cat"]
        skip = ref in w.skip and self.use_bar and w.skip_at[ref] in route
        for s in route:
            self.walk(s)
            if ref in ("L1/P2", "L1/G1", "L2/G4", "L2/11"):
                self.violet_action(ref)
            if skip and s == w.skip_at[ref]:
                assert s not in w.arena
                self.tool("К↷ " + ref)
                self.skip_used.add(ref)
            if w.rooms[self.location][2] == 1:
                self.indigo_action(ref, skip)
            if ref == "L4/G4" and s == "d04/machine":
                self.take("Синий маяк")
            if w.rooms[self.location][2] == 2:
                self.blue_action(ref)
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
                    "G4": "G3",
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
        if self.location in w.arena and self.location not in self.cleared:
            # The fight was attempted. No victory event or loot is available.
            self.recent = ref
            return
        self.seen_refs.add(ref)
        self.effects(ref)
        if k.startswith("L") and k in LOCKS and key in LOCKS[k] and k not in self.decisions:
            path = "gso"[LOCKS[k].index(key)]
            self.decisions[k] = path
            self.score[path] += 1
        if ref in w.ends:
            assert k not in self.results, (ref, self.results)
            self.results[k] = w.ends[ref]
            if k not in self.decisions:
                self.score[w.ends[ref]] += 1
            else:
                assert self.decisions[k] == w.ends[ref], ref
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
        steps = ids.split()
        for i, key in enumerate(steps):
            ref = k + "/" + key
            # K03 is the fork. Open the close-up only to release the sling.
            if ref == "L1/K03" and ("sling" in self.flags or steps[i + 1:i + 2] == ["G1"]):
                self.action(ref, "d01/hold")
            else:
                self.action(ref)

    def trace(self, k, name, index=0):
        match = next(t[3] for t in self.w.quests[k]["traces"] if t[0] == name)
        return match.split("|")[index]

    def effects(self, r):
        b = r in self.skip_used
        if r == "S1.1/P3":
            self.flags.add("journal")
            self.take("Журнал")
        if r in ("S1.1/G1", "P1/F1", "P1/F2"):
            self.tool("Ф/Ф")
        if r == "P2/F1":
            self.tool("Ф · стекло плиты")
        if r in ("S1.1/S1", "L3/O1", "L4/S3", "L5/O1", "L6/O2"):
            self.tool("Ковырялка · штатно")
        if r == "L1/K03" and self.location == "z03":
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
        if r == "P2/K1":
            self.use("Первый Синий")
            self.tool("Ф и С · два круга, один залп")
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
        if r == "L5/B2":
            self.flags.add("defeated")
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
        if r == "L6/S1":
            self.use("Осколки")
        if r == "P3/R1":
            self.flags.add("varn")
        if r == "P3/P4":
            self.flags.add("pane")
        if r == "S2.2/N2":
            self.take("Рулевое весло")
        if r == "S2.2/N3":
            self.use("Рулевое весло")
            self.take("Лодка")
            self.note("Белая керамика с серебряным пером закреплена на борту")
            assert "Второй Синий" not in self.bag
        if r == "S2.2/N4":
            assert self.has("S2.2/N3") and self.seen["strait"] and self.location == "z28"
            self.note("Убрать рулевое весло и снять прибор с лодки")
            self.take("Второй Синий")
            assert self.blue_slots == 1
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
        if r == "P1/R1":
            self.note("Чертёж · полоса на ребре")
        if r == "S1.3/O4":
            self.tool("Волна · последний маяк")
        if r == "L1/P8":
            self.use("Журнал")
        if r == "S2.4/K1" and self.has("P3/T1"):
            self.note("Вопрос о второй строке в книге Тиу")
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
            if not self.has("S2.1/K3"):
                self.action("S2.1/K3")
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
                self.remember_reply()
            self.seq("L2", first + ("G1 G3" if attention else "G1 G2 G3") + " G4 11 C1 P3")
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
            self.blue_salvo({"gauge": 1})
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
        if o.get("early_cat"):
            tasks.remove("L6")
            self.detour("L6", advice)
        for i, k in enumerate(self.order):
            while tasks and (i == 2 or self.choose(0.53)):
                self.detour(tasks.pop(0), advice)
            self.crossing(k, advice)
            if i < 2:
                self.action("S2.2/J0", self.location)
            else:
                # The Journal updates here, even when the last return unlocks
                # a visit to the glazier before speaking to the veterans.
                self.action("S2.2/P3", self.location)
            assert ("Второй Синий" in self.bag) == ("N" in self.cross)
            if k == "N":
                if i < 2 and o.get("early_imprint"):
                    self.walk("z06")
                    self.imprint()
                if self.pending_glass:
                    self.seq("L6", self.pending_glass)
                    self.pending_glass = ""
        assert len(self.cross) == 3 and self.color == set("gso")
        assert not self.pending_glass
        if o.get("revisit_b"):
            self.walk("z31")
            if "peace" in self.flags:
                self.walk("z08")
                self.walk("war")
        self.seq("0.4", "P1 P2 K1 P3 P4")
        var = "V2" if "varn" in self.flags else "V1" if "pane" in self.flags else "V0"
        self.seq("0.4.4", "P1 " + var + " P2 P3 " + ("I1 " if attention else "") + "P4 K42")
        chosen = self.route("S1.3")
        self.seq("S1.3", self.trace("S1.3", chosen))
        assert self.fight == chosen
        self.seq("S2.3", self.trace("S2.3", self.fight))
        self.seq("S2.4", "R1 W1 P1 K1 P2 P3")
        assert self.location == "return" and "journal" in self.flags and self.seen["d09/B1"] == 1
        assert "Первый Синий" in self.bag and "Второй Синий" in self.bag
        assert {"imprint", "cycle", "berth"} <= self.flags
        assert ("span" in self.flags) == ("graft" in self.flags) == (self.results.get("L6") == "g")
        assert ("canal" in self.flags) == self.has("L4/G4")
        assert ("meeting" in self.flags) == self.has("L5/G2")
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
            if mode == "lost":
                self.defeat_at = "d07/B6"
            self.seq("P3", "I1 B6")
            if mode == "lost":
                assert "d07/B6" not in self.cleared and not self.has("P3/B6")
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
        if k == "L6" and " G1 " in ids and "Второй Синий" not in self.bag:
            before, after = ids.split(" G1 ")
            self.seq(k, before)
            self.walk("z38")
            self.place_shards()
            self.blue_salvo({"joint": 1})
            assert "arch" not in self.flags and not self.allow("d06/A5", "d06/rose", "gate")
            # At G1, but no successful experiment or commitment yet.
            if after.startswith("G2 "):
                self.note("Оставить модель у витражиста. Прививки ещё нет")
                self.pending_glass = "G1 " + after
                return
            self.recent = "L6/G1"
            ids = after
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


def check_violet(w):
    """Local contact tests. These fixtures are not counted as player routes."""
    places = {s: v for s, v in w.micro.items() if w.rooms[s][2] == 0}
    assert set(places) == {"vh", "port", "lev", "stores", "breakwater", "song"}
    assert sum(map(len, places.values())) == 8
    p = Player(w, "Механик", "g", 0, bare=True)
    for room, details in places.items():
        for key, (name, trigger) in details.items():
            assert trigger == "Ф"
            for _ in range(2):
                p.enter(room, "fixture")
                p.violet({})
                assert not any(v.startswith("Отклик Ф") for v in p.events[-1][3])
                p.violet({EYES[0] if key == "eyes" else key: 1})
                echoes = [v for v in p.events[-1][3] if v.startswith("Отклик Ф")]
                assert len(echoes) == 1 and name in echoes[0]
    assert not (p.flags or p.seen_refs or p.bag or p.visited_items or p.score or p.lit)
    p.seen_refs.update(("P2/K1", "L1/K02"))
    p.enter("vh", "fixture")
    p.violet({"plate": 1})
    assert not any(v.startswith("Отклик Ф") for v in p.events[-1][3])
    p.enter("stores", "fixture")
    p.violet({"balance": 1})
    assert any("равновесие" in v for v in p.events[-1][3])

    p = Player(w, "Механик", "g", 0, bare=True)
    p.enter("d01/hold", "fixture")
    assert not p.violet({"boat": 1, "shell": 2})
    p.enter("d01/hold", "fixture")  # Recreate the screen with partial progress.
    assert not p.violet({"boat": 1, "old1": 2})
    assert not p.allow("d01/hold", "d01/gap", "gate")
    assert p.violet({"old2": 1})
    p.walk("d01/gap")
    p.walk("d01/hold")
    p.walk("d01/gap")
    left = ({"left": 1}, {"left": 1})
    right = ({"right": 1}, {"right": 1})
    assert not p.violet({"left": 1}, {"left": 2}) and not p.knots
    assert not p.violet(*left) and not p.violet(*left)
    assert not p.violet(*right, after=3) and set(p.knots) == {"right"}
    assert not p.allow("d01/gap", "d01/A4", "gate")
    p.walk("d01/hold")
    p.walk("d01/gap")
    assert not p.knots
    assert not p.violet(*left) and p.violet(*right, after=2)
    assert p.allow("d01/gap", "d01/A4", "gate")
    p.flags.remove("membrane")
    p.enter("d01/gap", "fixture")
    assert p.violet({"left": 1}, {"left": 1, "right": 1}, {"right": 1})
    p.walk("d01/A4")
    p.walk("d01/A5")
    assert {to for to, tag in w.links["d01/A5"] if p.allow("d01/A5", to, tag)} == {"d01/B6"}

    for solution in [(dict.fromkeys(EYES, 2),), ({EYES[0]: 2}, {EYES[1]: 2, EYES[2]: 2})]:
        p = Player(w, "Механик", "g", 0, bare=True)
        p.enter("song", "fixture")
        assert not p.violet(*solution) and "eyes" not in p.flags
        p.seq("L2", "P1 G1 G2 G3")
        assert not p.violet(dict(zip(EYES, (1, 2, 3))))
        assert not p.violet({EYES[0]: 1, EYES[1]: 1}) and not p.violet({EYES[2]: 1})
        assert "eyes" not in p.flags and not p.score
        assert p.violet(*solution)
        tools = p.used_tools.copy()
        p.seq("L2", "G4 11 C1 P3")
        assert p.has("0.1/G3") and p.used_tools == tools
        assert p.score == {"g": 1} and p.seen["vout"] == 1 and not p.cleared


def check_indigo(w):
    """Local contacts. Coordinates below are test layouts, not final scene art."""
    def player(room):
        p = Player(w, "Механик", "g", 0, bare=True)
        p.enter(room, "fixture")
        p.bag.add("Первый Синий")
        return p

    def front(targets, x, y):
        # All circular fronts have the same speed. Compare squared travel distances.
        return {key: (a - x)**2 + (b - y)**2 for key, (a, b) in targets.items()
                if (a - x)**2 + (b - y)**2 <= 234**2}

    places = {s: v for s, v in w.micro.items() if w.rooms[s][2] == 1}
    assert len(places) == 10 and sum(map(len, places.values())) == 12
    for room, details in places.items():
        for key, (name, trigger) in details.items():
            target = "near" if key == "eyelids" else key
            for mode in ("Ф", "С", "Ф/С", "врозь"):
                p = player(room)
                contacts = {target: 1}
                if mode == "Ф":
                    p.indigo(contacts)
                elif mode == "С":
                    p.indigo(blue=contacts)
                else:
                    p.indigo(contacts, blue={target: 2 if mode == "врозь" else 1})
                if trigger == "Ф/С":
                    expect = mode == "Ф/С"
                elif mode == "Ф/С":
                    expect = key not in ("reflector", "eyelids")
                else:
                    expect = mode in (trigger, "врозь") or trigger in ("Ф или С", "Любая волна")
                assert any(name in n for n in p.events[-1][3]) == expect, (key, mode)
                assert not (p.results or p.score or p.seen_refs or p.visited_items)
                assert p.flags <= {"fan"}

    p = Player(w, "Механик", "g", 0, bare=True)
    p.enter("beacon", "fixture")
    p.indigo({"reflector": 1})
    try:
        p.indigo(blue={"glass": 1})
    except ValueError:
        pass
    else:
        raise AssertionError("Синий ещё не снят с маяка")
    p.use_bar = False
    p.seq("0.2", "P1 K1 K2 B1 R1")
    assert "Первый Синий" in p.bag and "signal" not in p.flags
    p.indigo(blue={"glass": 1, "reflector": 2})
    p.indigo({"reflector": 2})
    assert "glass" in p.flags and not p.allow("beacon", "z19", "zoom")
    p.indigo({"reflector": 1}, blue={"reflector": 2})
    assert "signal" not in p.flags
    p.indigo({"reflector": 2}, blue={"reflector": 2})
    assert "signal" in p.flags
    single = player("beacon")
    single.indigo({"reflector": 2}, blue={"glass": 1, "reflector": 2})
    assert {"signal", "glass"} <= single.flags

    p = player("parade")
    p.probe_indigo()
    assert any("Глаза механических птиц" in msg for msg in p.events[-1][3])
    row = dict(zip(PROCESSION, ((0, 0), (0, 55), (0, 110))))
    left, right = front(row, -60, -35), front(row, 60, -35)
    assert len(set(left.values())) == 3
    p.indigo(left, blue=right)
    assert "procession" not in p.flags
    p.seen_refs.add("S1.2/G3")
    for bird in PROCESSION:
        p.indigo({bird: 1}, blue={bird: 1})
    assert "procession" not in p.flags
    p.indigo(left, blue=right)
    assert "procession" in p.flags

    p = player("garden")
    p.indigo({"peacock": 1}, blue={"peacock": 1})
    assert p.flags == {"fan"}
    for ref in ("L3/G3", "L3/17"):
        try:
            p.action(ref)
        except ValueError:
            assert not p.has(ref) and not p.results and not p.score
        else:
            raise AssertionError("Раскрытый хвост без предложения не открывает аудиенцию")
    p.walk("town")
    p.walk("garden")
    assert "fan" in p.flags and "audience" not in p.flags
    p.seen_refs.update(("L3/G1", "L3/G2"))
    p.action("L3/G3")
    assert "audience" in p.flags and sum(p.used_tools.values()) == 1
    assert p.score == {"g": 1} and "L3" not in p.results and "fruit" not in p.flags
    p.action("L3/17")
    assert p.score == {"g": 1}

    birds = dict(zip(NIGHTINGALES, ((-100, 0), (100, 0))))
    for origins in [[(0, -75)], [(-100, 125), (100, 125)]]:
        p = player("garden")
        purple = [front(birds, x, y) for x, y in origins]
        blue = front(birds, 0, 75)
        p.indigo(*purple, blue=blue)
        assert "fruit" not in p.flags
        p.indigo({"branch_left": 1})
        p.indigo(*purple, blue=blue)
        assert "branches" not in p.flags and "fruit" not in p.flags
        p.indigo(blue={"branch_right": 1})
        assert "branches" in p.flags
        for bird in NIGHTINGALES:
            p.indigo({bird: 1}, blue={bird: 1})
        p.indigo({"left": 1, "right": 2}, blue={"left": 1, "right": 2})
        assert "fruit" not in p.flags
        p.indigo(*purple, blue=blue)
        assert "fruit" in p.flags and "fan" not in p.flags


def check_blue(w):
    """Negative shots on the actual targets. A glint must not solve a neighbouring puzzle."""
    def player(room):
        p = Player(w, "Механик", "g", 0, bare=True)
        p.enter(room, "test")
        p.bag.add("Первый Синий")
        p.equip_blue(1)
        return p

    def second(p):
        p.bag.add("Второй Синий")
        p.equip_blue(2)

    def miss(p, key):
        # Two salvos, then a late contact, then two different targets.
        p.blue_salvo({key: 1})
        p.blue_salvo({key: 1})
        p.blue_salvo({key: 1}, {key: 2})
        p.blue_salvo({key: 1}, {"other": 1})

    places = {s for s in w.micro if w.rooms[s][2] == 2}
    assert sum(len(w.micro[s]) for s in places) == len(BLUE_MICRO)
    blue_notes = {
        title.split(" · ")[0]: (f"{line}/{node}", detail)
        for line, quest in w.quests.items()
        for node, (title, detail) in quest.get("asideItem", {}).items()
        if re.match(r"М\d+ · Свободный отклик", title)
    }
    for i, (room, trigger) in enumerate(BLUE_MICRO, 1):
        key = f"М{i}"
        assert w.micro[room][key][1] == trigger
        step, detail = blue_notes[key]
        assert f'#screens/{room}"' in detail and any(
            k == key and step in refs.split() for s, k, _, _, refs, *_ in w.reg["micro"] if s == room
        )
        p = player(room)
        if trigger == "Ф":
            p.blue_salvo({key: 1})
        else:
            p.blue_salvo(purple={key: 1})
        if trigger == "С/С":
            p.probe_blue()
            if key == "М4":
                assert "Стекло едва светится. Трасса не видна" in p.events[-1][3]
            second(p)
            miss(p, key)
        if key == "М8":
            p.blue_salvo({key: 1}, {key: 1})
            assert not p.echoes
            p.flags.add("peace")
        before = p.flags.copy()
        assert not p.echoes
        p.probe_blue()
        assert p.echoes == {key} and p.flags == before
        assert not (p.score or p.cross or p.results or p.seen_refs or p.picked)

    for room, target, prerequisite, result in [
        ("z06", "plate", "aligned", "imprint"),
        ("z38", "joint", "shards", "arch"),
        ("d06/rose", "joint", "graft", "span"),
    ]:
        p = player(room)
        try:
            p.equip_blue(2)
        except ValueError:
            pass
        else:
            raise AssertionError("Второй Синий до возвращения лодки")
        second(p)
        p.blue_salvo({target: 1}, {target: 1})
        assert result not in p.flags
        p.flags.add(prerequisite)
        miss(p, target)
        p.blue_salvo({target: 1}, purple={target: 1})
        assert result not in p.flags
        p.blue_salvo({target: 1}, {target: 1})
        assert result in p.flags

    for room, target, result in [
        ("z26", "ship", "berth"), ("d04/mill", "lamp", "canal"), ("z08", "outposts", "meeting")
    ]:
        p = player(room)
        p.flags.update(("mounted", "gardens", "cleared_tablet"))
        p.blue_salvo({target: 1})
        p.blue_salvo(purple={target: 1})
        p.blue_salvo({target: 2}, purple={target: 1})
        assert result not in p.flags
        p.blue_salvo({target: 1}, purple={target: 1})
        assert result in p.flags


def blue_orders(w, examples):
    """Start at the shore each time. Try the model before visiting any of the three ports."""
    rows = []
    for seed, order in enumerate(ORDERS):
        for label, variant in (("g", None), ("s", 0), ("o", 2)):
            opts = {} if variant is None else {"L6": "model", "variants": {"L6": variant}}
            p = Player(w, "Исследователь", "g", seed, all=True, early_cat=True, bar=False,
                       probe_b=label == "g", revisit_b=label == "g", trial_b=True,
                       early_imprint=label == "g", varn="win", **opts).play()
            def at(ref):
                return next(i for i, e in enumerate(p.events) if ref in e[2])

            def single(prefix):
                hits = [i for i, e in enumerate(p.events) for op in e[3] if op.startswith(prefix)]
                assert len(hits) == 1, (order, prefix, hits)
                return hits[0]

            ports = [at("S2.2/" + k + "4") for k in order]
            take = single("+ Второй Синий")
            trial = single("С · нити")
            imprint = single("С/С · оставить")
            assert ports == sorted(ports) and p.events[take][0] == "z28"
            assert at("S2.2/N3") < at("S2.2/N4") < take
            assert single("Журнал · × " + str(order.index("N") + 1)) == take
            assert trial < ports[0] and p.events[trial][0] == "z38"
            assert all(not op.startswith(("С/С", "Отклик С/С", "Применить · Второй Синий", "Чертёж · Ф–С–С"))
                       for e in p.events[:take + 1] for op in e[3])
            assert take < imprint <= at("0.4/K1") and at("0.4/K1") > ports[-1]
            assert p.results["L6"] == label and p.seen["d06/entry"] == 1
            assert all(p.arena_visits[f"d06/A{j}"] == 1 for j in (1, 2, 3))
            if label != "g":
                assert at("L6/" + ("32" if label == "s" else "33")) < ports[0]
                assert not p.has("L6/G2") and not p.echoes
                continue
            assert len(p.echoes) == 11 and p.seen["z38"] == 2
            assert at("L5/28") < single("Отклик С/С · М8")
            assert take < at("L6/G1") < at("L6/G2") < at("L6/G3") < at("L6/31")
            assert (imprint < ports[-1]) == (order[-1] != "N")
            assert ("d06/lift", "short") in [(s, how) for s, how, *_ in p.events[at("L6/G1"):at("L6/G3")]]
            slug = "blue-" + p.order.lower()
            names = {"W": "Гавань", "E": "Пролив", "N": "Пристани"}
            title = "Второй Синий · " + " → ".join(names[k] for k in order)
            examples.append(dict(p.example(), title=title, focus="blue", slug=slug))
            rows.append([p.order, order.index("N") + 1, take + 1, at("L6/G1") + 1,
                         imprint + 1, at("0.4/K1") + 1, slug])
    return rows


def check_exits(w):
    """Try exits before the next objective is selected, including rejected actions.

    All three runs start at the bank. For every choice, inspect the other exits
    on the same save before committing, instead of inferring them from a trace.
    """
    assert set(gates.EXITS) <= {(a, b) for a, b, t in w.gates}
    assert all(w.gates[z, parent, "zoom"] for z, parent in w.zooms.items())

    def exits(room):
        return [(b, t) for b, t in w.links[room] if p.allow(room, b, t)]

    def targets(room):
        return {b for b, _ in exits(room)}

    def click(dest):
        # A player clicks a visible destination. No BFS, mission or destination
        # supplied to the condition evaluator. Ambiguous choices need a tag.
        options = [kind for b, kind in exits(p.location) if b == dest]
        assert len(options) == 1, (p.location, dest, options)
        p.enter(dest, options[0])

    def closed(*refs):
        assert all(not gates.matches(gates.choice_open(r), p) for r in refs), refs

    for path in "gso":
        p = Player(w, "Путник", path, 0)
        p.use_bar = False
        p.seq("S1.1", "P1 J1 H1 O1 O2")
        assert "journal" not in p.flags
        assert not targets("ferry") and not p.allow_map("ferry", "vh")
        trigger, result = {"g": ("G1", "03"), "s": ("S1", "04"), "o": ("O3", "05")}[path]
        p.seq("S1.1", trigger if path == "o" else "H1 " + trigger)
        closed("S1.1/G1", "S1.1/S1", "S1.1/O3")
        assert targets("ferry") == {"shore"}
        assert "journal" not in p.flags
        p.seq("S1.1", result + " P3")
        assert "journal" in p.flags and p.location == "shore"
        p.seq("S2.1", "intro1 intro2 intro3 intro4")
        p.intent = ""
        for dest in ("port", "stores", "d01/entry", "stores"):
            click(dest)
        assert "d01/hold" not in targets("stores")
        assert not p.allow_map("stores", "beacon")
        assert not p.allow_map("d01/entry", "vh")
        p.seq("L2", "P1 O1 A1 A2 A3")
        assert targets("d02/A3") == {"beacon", "d02/entry"}
        if path != "o":
            click("d02/entry")
            click("song")
            p.seq("L2", "P1 G1 G2 G3 G4" if path == "g" else "P1 K1 S2")
            closed("L2/G4", "L2/S2", "L2/O1", "L2/13")
            assert "d02/A1" not in targets("d02/entry")
            p.seq("L2", "11 C1 P3" if path == "g" else "12 C1 P3")
        else:
            p.seq("L2", "13 P3")
        assert not {"camp", "z18", "z19"} & targets("beacon")
        assert not p.allow_map("beacon", "hub")
        p.travel("vh")
        assert targets("d02/entry") == {"song"}
        p.travel("beacon")
        p.seq("0.2", "P1")
        assert "z18" not in targets("beacon")
        p.seq("0.2", "K1")
        assert "z18" in targets("beacon")
        p.seq("0.2", "K2 B1 R1 P2 M1 P3")
        assert "d03/A1" not in targets("d03/entry")
        p.seq("S1.2", p.trace("S1.2", path))
        click("hub")
        points = p.score.copy()
        p.travel("beacon")
        p.walk("hub")  # Rewalk the city's selected route; no repeated assault or award.
        assert "d03/A1" not in targets("d03/entry") and points == p.score
        assert all(v == path for v in p.results.values()) and sum(p.score.values()) == 3

        p.seq("S2.2", "P1 M1 J0")
        if path == "s":
            p.seq("L5", "P1 A1 A2 A3 A4 B1 B2 K1")
            assert {"d05/light", "d05/entry"} <= targets("d05/helm")
            p.seq("L5", "S1")
            assert targets("d05/helm") == {"z36", "d05/remains"}
            closed("L5/28", "L5/O1")
            p.seq("L5", "S2 29")
        else:
            p.seq("L5", p.trace("L5", path))
        closed("L5/28", "L5/29", "L5/30")
        assert "d05/A1" not in targets("d05/entry")
        if path == "g":
            p.walk("z08")
            assert not p.allow_map("z08", "vh")
            p.walk("war")
        assert "roads" not in targets("harbor") and "strait" not in targets("wharf")
        for i, key in enumerate(p.order, 1):
            p.crossing(key, False)
            p.action("S2.2/J0" if i < 3 else "S2.2/P3", p.location)
            assert len(p.cross) == i and sum(p.score.values()) == 4 + i
            assert "d08/entry" not in targets("line") and "d08/A9" not in targets("start")
        assert "roads" not in targets("harbor") and "strait" not in targets("wharf")
        p.seq("0.4", "P1 P2 K1 P3 P4")
        p.seq("0.4.4", "P1 V0 P2 P3 P4 K42")
        p.seq("S1.3", "P1")
        assert not any(p.allow_map("line", b) for b in w.stops)
        assert targets("line") == {"z30", "start", "d08/entry"}
        assert targets("d08/entry") == {"line", "d08/A1"}
        # Even with the plan at the stone a missing cross or missing boat locks both routes.
        for inventory, token in [(p.bag, "Лодка"), *((p.cross, c) for c in "WNE")]:
            inventory.remove(token)
            assert targets("line") == {"z30"}
            inventory.add(token)
        if path == "o":
            p.seq("S1.3", "O1")
            # Спросить о старте и взять вёсла можно ещё до первого гребка.
            assert {"line", "d08/A9"} <= targets("start")
            p.walk("d08/entry")
            assert "d08/A1" in targets("d08/entry")
            p.walk("start")
            p.seq("S1.3", "O2")
            assert p.fight == "o" and "d08/entry" not in targets("line")
            p.seq("S1.3", "O3 O4 23")
        else:
            p.seq("S1.3", "A1 A2 A3")
            assert targets("d08/entry") == {"line"} and "start" not in targets("line")
            p.seq("S1.3", "D1")
            assert not p.fight and {t for d, t in exits("d08/entry") if d == "d08/A4"} == set(gates.FRONTS)
            p.seq("S1.3", p.trace("S1.3", path).split("D1 ")[1])
        assert p.fight == path and sum(p.score.values()) == 8
        assert "d09/entry" not in targets(p.location) and not p.seen["d09/B1"]
        p.seq("S2.3", p.trace("S2.3", path))
        assert targets("d09/entry") == {"turn"} and p.seen["d09/B1"] == 1
        p.seq("S2.4", "R1 W1 P1 K1 P2 P3")
        assert p.location == "return" and not exits(p.location)
        assert not any(p.allow_map(p.location, b) for b in w.stops)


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
        assert "signal" in p.flags and p.has("0.2/M1")
        assert ("procession" in p.flags) == (p.results["S1.2"] == "g")
        assert ("audience" in p.flags) == (p.results.get("L3") == "g") == p.has("L3/G3")
        assert ("seals" in p.flags) == (p.results.get("L3") == "s")
        assert ("fruit" in p.flags) == p.has("P4/K3")
        assert p.has("L2/G4") == p.has("0.1/G3") == (p.results["L2"] == "g")
        assert p.has("L1/G1") == ("membrane" in p.flags)
        assert p.has("L1/P2") == p.lit.issuperset(MARKS)
        if p.results.get("L1") == "g":
            assert not p.seen.get("z03") and not p.has("L1/P10")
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
    p = case("Обратно в трюм от мембраны", **{"L1": "turn"})
    assert p.has("L1/G1") and p.results["L1"] == "s" and "d01/B6" not in p.cleared
    visits = [s for s, *_ in p.events]
    assert p.seen["z03"] == 1 and visits.index("z03") > visits.index("d01/gap") and "d01/A4" not in visits
    p = case("Вернуться со склада по стропу", variants={"L1": 1}, **{"L1": "turn"})
    assert p.seen["z03"] == 1 and p.results["L1"] == "o"
    assert [s for s, how, *_ in p.events if how == "short" and s in ("stores", "d01/hold")] == [
        "stores", "d01/hold", "stores"
    ]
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
    p = case("Фиолетовый · сменить расстановку", trial=True, probe=True)
    assert p.has("L1/G1") and p.has("L2/G4") and p.has("0.1/G3")
    examples.append(dict(p.example(), title="Фиолетовый · волна и резонанс", focus="violet"))
    early = case("Первый Синий · раскрыть хвост заранее", probe_bv=True, trial_bv=True,
                 split_post=True, single_pair=True)
    late = case("У верстака · раскрыть хвост при просителе", probe_bv=False, **{"S1.2": "s"})
    for player, slug, label in [
        (early, "indigo", "Павлиний хвост раскрыт заранее"),
        (late, "workshop", "Павлин на первой аудиенции"),
    ]:
        assert player.used_tools["Ф/С · раскрыть зеркальный хвост"] == 1
        assert {"audience", "fruit", "signal"} <= player.flags
        fan = next(i for i, e in enumerate(player.events) if "Ф/С · раскрыть зеркальный хвост" in e[3])
        offer = next(i for i, e in enumerate(player.events) if "L3/G2" in e[2])
        assert (fan < offer if player is early else fan == offer)
        examples.append(dict(player.example(), title=label, focus="indigo", slug=slug))
    tests.append(
        [
            "Смена пути и повторные визиты",
            len(cases),
            "Проходы от берега до титров с отдельной проверкой развилок внутри подземелий.",
        ]
    )
    check_violet(w)
    check_indigo(w)
    check_blue(w)
    check_exits(w)
    tests.append([
        "Свободный ход и закрытые направления", 3,
        "Проверены выходы до и после выбора, три крестика и собственная лодка. После возврата через маяк "
        "осаду можно пересечь без повторного боя и начисления очков. Финал нельзя запустить дважды.",
    ])
    orders = blue_orders(w, examples)
    tests.append([
        "Второй Синий · шесть порядков", len(orders) * 3,
        "В каждом порядке сначала пробуем живое стекло с одним Синим. Один проход возвращается за №31, "
        "два других завершают №32 и №33 до спуска лодки. Проверены получение прибора, три крестика и повторный визит к Тиу.",
    ])
    tests.append([
        "Синий · отклики и Приёмники", len(BLUE_MICRO) + 6,
        "Проверены 11 свободных откликов и шесть целей Ф/С и С/С. Попадания по разным местам, "
        "запоздавшая волна и отдельные залпы не заменяют резонанс. Новая запись появляется только после №28.",
    ])
    tests.append(
        [
            "Сине-фиолетовый · пять проверок на экранах",
            5,
            "Проверены цвета 12 откликов. Синий добывается без самого Синего. Пост принимает один или два залпа. Птицы на улице кланяются по очереди, соловьи ударяют одновременно. Раскрытый хвост сохраняется до предложения наследнице.",
        ]
    )
    tests.append(
        [
            "Фиолетовый · четыре проверки на экранах",
            4,
            "Восемь свободных откликов без продвижения. Клейма помнят касания. Каждый узел держит Ф/Ф три такта. Можно переставить приборы и дать второй залп. Глаза реагируют до песни, после неё принимают одновременное попадание от одного или нескольких Ф.",
        ]
    )
    return dict(
        count=count,
        seeds=seeds,
        stats=metrics,
        tests=tests,
        examples=examples,
        blue_orders=orders,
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
    # Hash the LF form stored by Git even when core.autocrlf checks out CRLF.
    report["hashes"] = {
        f.name: hashlib.sha256(f.read_bytes().replace(b"\r\n", b"\n")).hexdigest()
        for f in (QUEST, DUNGEON)
    }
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
