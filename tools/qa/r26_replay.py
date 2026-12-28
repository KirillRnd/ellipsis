"""Replay the route model's inputs against the exported rules, without --write.

The simulator chooses destinations, conversations, salvos, pickups and fight
outcomes. The replay starts with empty facts; only the exported tables decide
what opens or pays out. This checks progression, not combat physics or the UI.
"""
from collections import Counter, defaultdict
from itertools import product

if __package__:
    from . import chapter_routes_r26 as model
else:
    import chapter_routes_r26 as model


class Trace(model.Player):
    """Keep inputs that are not individual quest nodes, keyed by screen visit."""

    def __init__(self, *args):
        super().__init__(*args)
        self.picks = defaultdict(list)
        self.claims = defaultdict(list)
        self.observe = defaultdict(list)
        self.defeats = set()

    def enter(self, screen, kind):
        if self.defeat_at == screen:
            self.defeats.add(len(self.events))
        super().enter(screen, kind)

    def take(self, name):
        if name not in self.bag:
            self.picks[len(self.events) - 1].append(name)
            if name == "Путевой усилитель":
                self.claims[len(self.events) - 1].append(5)
        super().take(name)

    def reward(self, tier):
        new = tier not in self.rewards
        super().reward(tier)
        if new and tier in self.rewards and tier != 5:
            self.claims[len(self.events) - 1].append(tier)

    def violet(self, *fronts):
        old = self.lit.copy()
        answer = super().violet(*fronts)
        self.observe[len(self.events) - 1].extend("mark:" + m for m in sorted(self.lit - old))
        return answer

    def remember_reply(self):
        self.observe[len(self.events) - 1].append("flag:heard_reply")
        super().remember_reply()


class Replay:
    def __init__(self, data):
        self.d = data
        self.events = data["events"]
        self.arenas = data["combat"]["arenas"]
        self.posts = {s for s, arena in self.arenas.items() if arena["cleared"] == "remaining"}
        self.auto = defaultdict(list)
        for ref, row in self.events.items():
            if row["auto"]:
                for screen in row["screens"]:
                    self.auto[screen].append(ref)

    def valid(self, expr):
        if isinstance(expr, str):
            return expr in self.facts
        if isinstance(expr, bool):
            return expr
        if "all" in expr:
            return all(map(self.valid, expr["all"]))
        if "any" in expr:
            return any(map(self.valid, expr["any"]))
        return not self.valid(expr["not"])

    def apply(self, row, bypass=False):
        spent = row.get("remove", ())
        if bypass:
            spent = row["bypass"].get("remove", spent)
        missing = set(spent) - self.facts
        assert not missing, (self.s, "cannot consume", missing)
        self.facts.difference_update(spent)
        self.facts.update(row["set"])
        self.items.update(f[5:] for f in row["set"] if f.startswith("item:"))

    def available(self, ref, bypass=False):
        row = self.events[ref]
        if "step:" + ref in self.facts or self.s not in row["screens"]:
            return False
        if bypass:
            row = row["bypass"]
            if row["screen"] != self.s:
                return False
        if ref in self.d["dialogue"]:
            who = self.d["dialogue"][ref]["owner"]
            if who != "player" and not any(
                self.d["objects"][i]["screen"] == self.s and self.valid(self.d["objects"][i]["when"])
                for i in self.d["actors"][who]["objects"]
            ):
                return False
        return self.valid(row["when"])

    def auto_steps(self):
        changed = True
        while changed:
            changed = False
            for ref in self.auto[self.s]:
                if self.available(ref):
                    self.facts.add("step:" + ref)
                    self.apply(self.events[ref])
                    changed = True

    def resolve(self, ref, bypass=False):
        assert self.available(ref, bypass), (self.s, ref, "action unavailable", bypass)
        self.facts.add("step:" + ref)
        if bypass:
            self.facts.add("bypass:" + ref)
        self.apply(self.events[ref], bypass)
        self.auto_steps()

    def move(self, dest, kind):
        if not self.s:
            assert dest == self.d["start"] and kind == "start"
        elif self.lost:
            arena = self.arenas[self.s]
            assert arena["retreat_mode"] in ("free", "defeat") and arena["fallback"] == dest, (
                "retreat",
                self.s,
                dest,
                arena["fallback"],
            )
        else:
            table = self.d["map_exits" if kind == "map" else "exits"]
            edges = [
                e for e in table[self.s] if e["to"] == dest and e["kind"] == kind and self.valid(e["when"])
            ]
            assert len(edges) == 1, (self.s, dest, kind, "missing or ambiguous exit")
            if (self.s,dest) != ("start","d08/A9"):
                self.apply(edges[0])
        self.s = dest
        self.facts.add("visited:" + dest)

    def points(self, path):
        pending = sum(q.startswith("L") and locks[path] in self.facts and "result:" + q not in self.facts
                      for q, locks in self.d["commitments"].items())
        return pending + sum(f.startswith(("result:", "point:")) and f.endswith(":" + path) for f in self.facts)

    def claim(self, tier, path):
        row = self.d["rewards"][str(tier)]
        assert self.s == row["screen"] and self.valid(row["when"]) and path in row["choices"]
        assert self.points(path) >= tier and tier not in self.claims, (self.s, tier, path)
        self.claims[tier] = path
        self.facts.add(f"reward:{tier}:{path}")
        if tier == 5:
            name = "Путевой усилитель"
            obj = self.d["objects"][self.d["inventory"][name]["source"]]
            assert obj["screen"] == self.s and self.valid(obj["when"])
            self.facts.add("item:" + name)
            self.items.add(name)
        self.auto_steps()

    def run(self, trace):
        self.facts, self.items, self.claims = set(), set(), {}
        self.s, self.lost = "", False
        empty_posts = set()
        for i, (dest, kind, refs, _) in enumerate(trace.events):
            self.move(dest, kind)
            if dest == "d08/A9":
                # The trace continues into the actual race. Until the first
                # stroke the player can still step ashore without committing.
                assert "fight:o" not in self.facts
                self.facts.add(self.d["commitments"]["S1.3"]["o"])
            self.lost = i in trace.defeats
            if self.lost:
                assert self.arenas[dest]["defeat"] == "retry"
                continue
            if dest in self.arenas:
                self.facts.add("clear:" + dest)
                # L5 can leave whole squads alive. Only the return sweep clears the posts.
                if dest in self.posts and set(refs) & {"L5/B1", "L5/B2"}:
                    empty_posts.add(dest)
                    if empty_posts == self.posts:
                        self.facts.add("flag:posts_clear")
            self.auto_steps()
            # The same quest step spans two screens. The letter can be handed
            # to the guard only after the actual work at the other location.
            prior = [
                k
                for k, o in self.d["observations"].items()
                if o["screen"] == dest and o.get("before") in refs
            ]
            for key in trace.observe[i] + prior:
                if key not in self.facts:
                    obs = self.d["observations"][key]
                    assert obs["screen"] == dest and self.valid(obs["when"])
                    self.facts.add(key)
                    self.auto_steps()
            for ref in refs:
                row = self.events[ref]
                if any(
                    o.get("before") == ref and k not in self.facts for k, o in self.d["observations"].items()
                ):
                    continue
                if dest in row["screens"] and not row["auto"] and "step:" + ref not in self.facts:
                    self.resolve(ref, ref in trace.skip_used)
            for name in trace.picks[i]:
                source = self.d["inventory"][name].get("source")
                pickup = "pickup/" + source if source else ""
                if pickup in self.events and not self.events[pickup]["auto"]:
                    self.resolve(pickup)
            for tier in trace.claims[i]:
                self.claim(tier, trace.rewards[tier])
            assert self.items.issuperset(trace.picks[i]), (dest, trace.picks[i], "pickup")

        assert self.s == "return" and "flag:credits" in self.facts
        assert self.items == trace.bag, ("inventory", self.items ^ trace.bag)
        assert self.claims == trace.rewards
        for prefix, expected in {
            "visited:": set(trace.seen),
            "clear:": trace.cleared,
            "mark:": trace.lit,
            "point:": {"W:s", "E:g", "N:o"},
            "cross:": trace.cross,
            "fight:": {trace.fight},
            "bypass:": trace.skip_used,
            "result:": set(trace.results) | {k + ":" + p for k, p in trace.results.items()},
        }.items():
            actual = {f.removeprefix(prefix) for f in self.facts if f.startswith(prefix)}
            assert actual == expected, (prefix, actual ^ expected)
        points = Counter({p: self.points(p) for p in "gso"})
        assert points == trace.score, ("score", points, trace.score)
        expected = trace.seen_refs.copy()
        if not trace.seen["z03"]:
            # K03 also labels the fork itself. Only opening the close-up frees the sling.
            expected.discard("L1/K03")
        missing = {r for r in expected if "step:" + r not in self.facts}
        assert not missing, ("unresolved", sorted(missing))


def verify_routes(w, data):
    replay = Replay(data)
    stats = Counter()
    for profile, path, seed in product(model.PROFILES, model.PATHS, range(36)):
        trace = Trace(w, profile, path, seed).play()
        try:
            replay.run(trace)
        except (AssertionError, KeyError) as err:
            raise AssertionError((profile, path, seed, replay.s, *err.args)) from err
        stats.update(routes=1, visits=len(trace.events), crossings=trace.fast, defeats=len(trace.defeats))
    return dict(stats)
