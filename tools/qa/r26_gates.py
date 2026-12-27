"""Directed exits of chapter one. The exporter passes these expressions to Godot unchanged.

A condition describes an existing exit at its source, never the player's next objective.
Arena completion, opening the floodgate and choosing the final front are durable facts.
An exit does not consume any of them. The arena controller handles the active fight.
"""

MARKS = ("boat", "shell", "old1", "old2")
FRONTS = {"gold": "g", "grey": "s"}


def every(*args):
    return {"all": list(args)}


def either(*args):
    return {"any": list(args)}


def without(arg):
    return {"not": arg}


READY = every("flag:ready", "item:Лодка", "cross:W", "cross:N", "cross:E")
UNDECIDED = without(either("fight:g", "fight:s", "fight:o"))
BEFORE_DEFENCE = every(UNDECIDED, without("visited:d08/A1"))
WATER = "flag:water"
DRY = without(WATER)
L4_OPEN = without(either("step:L4/G5", "step:L4/S3", "step:L4/O4", "result:L4"))
L5_OPEN = without(either("step:L5/S1", "step:L5/O1", "result:L5"))
L5_BRIDGE = without(either("step:L5/S1", "step:L5/O1", "result:L5:s", "result:L5:o"))
# S2 commits to the mould while still in the workshop. The player must still
# be able to climb the ladder to A4, but can no longer continue to A5.
L6_ACTIVE = without(either("step:L6/G2", "step:L6/S3", "step:L6/O2", "result:L6"))
L6_OPEN = every(L6_ACTIVE, without("step:L6/S2"))
MAP_CLOSED = {"bank", "ferry", "vout", "roads", "strait", "bridge", "turn", "return"}
FERRY = {"03": "step:S1.1/G1", "04": "step:S1.1/S1", "05": "step:S1.1/O3"}
SONG = {"11": "step:L2/G4", "12": "step:L2/S2"}
FERRY_OPEN = without(either(*FERRY.values(), "result:S1.1"))
SONG_OPEN = without(either(*SONG.values(), "result:L2"))


def choice_open(ref):
    """Some triggers commit before the outcome screen. Keep the two moments distinct.

    These are *additional* guards. The scene still checks its own prerequisites.
    """
    quest, node = ref.split("/")
    if quest == "S1.1":
        if node in FERRY:
            return every(FERRY[node], without("result:S1.1"))
        if node != "P3":
            return FERRY_OPEN
    elif quest == "L2":
        if node in SONG:
            return every(SONG[node], without("result:L2"))
        if node not in ("C1", "P3"):
            return SONG_OPEN
    elif quest == "L5":
        if node in ("S2", "29"):
            return every("step:L5/S1", without("result:L5"))
        if node == "30":
            return every("step:L5/O1", without("result:L5"))
        return L5_OPEN
    return True


def effects(a, b, t):
    """Persistent facts to apply *on taking* a legal edge, before entering its destination."""
    if (a, b) == ("red", "d04/barge"):
        return ["flag:water"]
    if (a, b) == ("d08/entry", "d08/A4"):
        return ["fight:" + FRONTS[t]]
    if (a, b) == ("start", "d08/A9"):
        return ["fight:o"]
    return []


def map_conditions(world, a, b):
    """Only an already visited landing. Never escape from a fight, a zoom or a voyage."""
    if b not in world.stops or a == b or a in MAP_CLOSED:
        return False
    if a not in world.rooms or world.rooms[a][3] not in ("hub", "street", "scene"):
        return False
    return every("visited:" + b, without("flag:ready"))


# A missing rule means ordinary movement *on an existing edge*. Opposite directions
# need not agree. For example, the strait needs a boat to start but always lets it land.
EXITS = {
    ("ferry", "shore"): either(*FERRY.values()),
    # The sling adds a shortcut from the warehouse. It never seals the mouth.
    ("d01/entry", "d01/A1"): without(either("result:L1", "clear:d01/B6")),
    ("d01/hold", "d01/gap"): every(*("mark:" + mark for mark in MARKS)),
    ("d01/hold", "z03"): every("step:L1/P2", without("flag:sling")),
    ("d01/gap", "d01/A4"): every("flag:membrane", without("result:L1")),
    ("d01/entry", "port"): "clear:d01/B6",
    ("d02/entry", "d02/A1"): every("step:L2/O1", SONG_OPEN),
    ("d02/entry", "vout"): every(either("result:L2:g", "result:L2:s"), without("visited:beacon")),
    ("vout", "beacon"): "step:L2/C1",
    ("d02/A3", "beacon"): every("clear:d02/A3", SONG_OPEN),
    ("beacon", "z18"): "step:0.2/K1",
    ("beacon", "z19"): "flag:signal",
    ("beacon", "camp"): every("flag:signal", "step:0.2/M1"),
    ("d03/entry", "d03/A1"): every(
        "item:Письмо", without(either("flag:field", "step:S1.2/O1", "result:S1.2"))
    ),
    ("camp", "town"): "step:S1.2/O2",
    ("iout", "hub"): "result:S1.2",
    ("harbor", "roads"): every("step:S2.2/W2", without("cross:W")),
    ("wharf", "z28"): "item:Рулевое весло",
    ("wharf", "strait"): every("step:S2.2/N3", "item:Лодка", without("cross:N")),
    ("d04/entry", "d04/A1"): every(L4_OPEN, without("flag:deck")),
    ("d04/entry", "d04/deck"): "flag:deck",
    ("red", "d04/deck"): "flag:deck",
    ("d04/deck", "d04/A6"): every(L4_OPEN, DRY),
    ("red", "d04/barge"): every(L4_OPEN, "flag:deck", "step:L4/G2"),
    ("d04/A7", "d04/B8"): every(L4_OPEN, DRY),
    ("d04/barge", "d04/B8"): every(WATER, without("clear:d04/B8")),
    ("d04/barge", "d04/machine"): every(WATER, "clear:d04/B8"),
    ("d04/B8", "d04/plate"): every(DRY, "clear:d04/B8"),
    ("d04/B8", "d04/machine"): every(WATER, "clear:d04/B8"),
    ("d04/plate", "d04/deck"): L4_OPEN,
    ("d04/plate", "river"): "step:L4/S3",
    ("d04/machine", "river"): "step:L4/G5",
    ("d05/entry", "d05/A1"): L5_OPEN,
    ("d05/entry", "d05/workers"): every("step:L5/G1", L5_BRIDGE),
    ("d05/light", "d05/entry"): L5_OPEN,
    ("d05/dawn", "d05/entry"): L5_BRIDGE,
    ("d05/light", "d05/dawn"): "step:L5/T1",
    ("d05/dawn", "d05/workers"): "step:L5/G1",
    ("d05/dawn", "d05/A4"): L5_OPEN,
    ("d05/workers", "d05/entry"): L5_BRIDGE,
    ("d05/helm", "d05/entry"): L5_OPEN,
    ("d05/helm", "d05/remains"): "step:L5/S1",
    ("d06/entry", "d06/A1"): every(L6_OPEN, without("flag:ladder")),
    ("d06/lift", "d06/A4"): every("flag:ladder", L6_ACTIVE),
    ("d06/A4", "d06/A5"): L6_OPEN,
    ("d06/A5", "d06/rose"): every(L6_OPEN, "flag:arch", "step:L6/G1", "step:L6/M1"),
    ("d06/rose", "d06/A5"): L6_OPEN,
    ("d06/A4", "d06/mould"): every(L6_ACTIVE, "step:L6/S2"),
    ("d06/outside", "d06/down"): "step:L6/O2",
    ("d06/outside", "d06/nest"): L6_OPEN,
    ("d06/mould", "cat"): "step:L6/S3",
    ("d06/rose", "cat"): "step:L6/G3",
    ("d06/down", "cat"): "step:L6/O3",
    ("cat", "road"): "result:L6",
    ("d07/entry", "d07/A1"): without("flag:pane"),
    ("hub", "d07/pane"): every("flag:pane", without("clear:d07/B6")),
    ("d07/pane", "hub"): "flag:pane",
    ("d07/pane", "d07/talk"): every("flag:pane", without("clear:d07/B6")),
    ("d07/talk", "d07/B6"): "step:P3/I1",
    ("d07/B6", "hub"): without("clear:d07/B6"),
    ("d07/B6", "d07/still"): "clear:d07/B6",
    ("hub", "d07/still"): "clear:d07/B6",
    ("line", "z30"): "step:0.4.4/P4",
    ("line", "pilots"): without("flag:ready"),
    ("start", "road"): without("flag:ready"),
    # Вёсла уже в руках. Оттолкнуться от берега и войти в А9 — отдельный шаг.
    ("start", "line"): either(without("flag:ready"), BEFORE_DEFENCE),
    ("line", "d08/entry"): every(
        READY,
        UNDECIDED,
        "step:S1.3/P1",
        either(without("clear:d08/A3"), "step:S1.3/D1"),
    ),
    ("d08/entry", "d08/A1"): every(READY, BEFORE_DEFENCE),
    ("start", "d08/A9"): every(READY, BEFORE_DEFENCE, "step:S1.3/O1"),
    ("d08/pause", "d08/A7"): either(every("fight:g", "step:S1.3/G4"), every("fight:s", "step:S1.3/S4")),
    ("d08/B8", "line"): every("fight:g", "clear:d08/B8"),
    ("d08/B8", "bridge"): every("fight:s", "clear:d08/B8"),
    ("d08/A11", "start"): every("fight:o", "clear:d08/A11"),
    ("line", "d09/entry"): every("result:S1.3:g", "step:S2.3/G2", without("visited:d09/B1")),
    ("bridge", "d09/entry"): every("result:S1.3:s", "step:S2.3/S2", without("visited:d09/B1")),
    ("start", "d09/entry"): every("result:S1.3:o", "step:S2.3/O2", without("visited:d09/B1")),
    ("d09/entry", "d09/B1"): without("clear:d09/B1"),
    ("d09/B1", "d09/entry"): "clear:d09/B1",
    ("d09/entry", "turn"): every("clear:d09/B1", "step:S2.3/P1"),
    ("turn", "return"): "step:S2.4/R1",
}


def conditions(world, a, b, t):
    """Return a boolean, a fact key or a JSON-compatible tree of all/any/not."""
    if (b, t) not in world.links.get(a, ()):
        return False
    if a in world.zooms:
        return True
    # Two diagram layers show some of the same connections. Expose one click per
    # destination except the two fronts at A4 and the changed start at scene 42.
    if (a, b) == ("d08/entry", "d08/A4"):
        return every(READY, UNDECIDED, "clear:d08/A3", "step:S1.3/D1") if t in FRONTS else False
    if (a, b) == ("line", "start"):
        if t == "other":
            return every(READY, BEFORE_DEFENCE, "step:S1.3/P1")
        return without("flag:ready")
    if t != next(tag for dest, tag in world.links[a] if dest == b):
        return False
    if {a, b} == {"stores", "d01/hold"}:
        return every("flag:sling", without("result:L1"))
    if {a, b} == {"camp", "gates"}:
        return "flag:field"
    if {a, b} == {"market", "town"}:
        return "step:S1.2/S4"
    if {a, b} == {"parade", "town"}:
        return every("flag:procession", "step:S1.2/G4")
    if b == "d05/helm":
        return every(L5_OPEN, "step:L5/B2")
    if b == "d05/light":
        if a == "d05/entry":
            return every("clear:d05/A4", L5_OPEN)
        return L5_OPEN
    if {a, b} == {"glass", "d06/lift"}:
        return "flag:ladder"
    return EXITS.get((a, b), True)


def matches(expr, player):
    """Evaluate the same grammar as the game, reading only persistent world facts."""
    if isinstance(expr, bool):
        return expr
    if isinstance(expr, str):
        kind, key = expr.split(":", 1)
        if kind == "result":
            quest, _, colour = key.partition(":")
            return player.results.get(quest) == colour if colour else quest in player.results
        if kind == "fight":
            return player.fight == key
        if kind == "visited":
            return player.seen[key] > 0
        return key in getattr(player, _SETS[kind])
    if "all" in expr:
        return all(matches(child, player) for child in expr["all"])
    if "any" in expr:
        return any(matches(child, player) for child in expr["any"])
    return not matches(expr["not"], player)


_SETS = {
    "flag": "flags",
    "step": "seen_refs",
    "clear": "cleared",
    "item": "bag",
    "mark": "lit",
    "cross": "cross",
}
