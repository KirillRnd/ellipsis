"""Build the stand-alone chapter atlas from the movement graph and shared itineraries."""
from collections import Counter
import json
from pathlib import Path
import re
import subprocess

from bs4 import BeautifulSoup
from chapter_chain_network import network

TOOLS = Path(__file__).resolve().parent
DOCS = TOOLS.parent / "docs"
OUTPUT = DOCS / "chapter_one_density/chains.html"
SCENES = ("ferry", "lev", "song", "camp", "court", "river", "war", "cat", "line")


def gameplay_rules():
    path = TOOLS.parent / "godot/scripts/resonance/ResonatorGameplayRules.gd"
    text = path.read_text(encoding="utf-8")
    numbers = dict(re.findall(r"^const (\w+) := ([\d.]+)$", text, re.MULTILINE))
    step = float(numbers["WAVE_STEP_DISTANCE"])
    return dict(step=step, bpm=float(numbers["GAMEPLAY_BPM"]),
                range=step * float(numbers["RESONATOR_EFFECT_RADIUS_STEPS"]),
                snap=float(numbers["SNAP_STEP"]), margin=float(numbers["PLACEMENT_MARGIN"]))


def read_data():
    source = BeautifulSoup((DOCS / "chapter_one_movement_graph.html").read_text(encoding="utf-8"), "html.parser")
    result = network()
    screens = {}
    stories = {}
    kinds = Counter()
    for room in source.select("article.card"):
        parent = room["id"]
        disc = room.find_parent("section")["id"]
        screens[parent] = dict(name=room.b.text, disc=disc, parent="", role=room.small.text, items=[], notes=[])
        for zoom in room.select("dialog.zoom-screen"):
            screens[zoom["id"]] = dict(name=zoom.h3.text, disc=disc, parent=parent,
                                       role="КП-" + zoom["id"][-2:], items=[], notes=[])
        for tag in room.select(".itype"):
            item = tag.parent
            screen = (tag.find_parent("dialog") or room)["id"]
            title = "".join(item.find_all(string=True, recursive=False)).strip()
            code = tag.text.split()[0].rstrip(".")
            group = code[:3]
            if parent == "gates" and group == "2.2":
                group = "handoff"
            if code.startswith("2.4.3"):
                group = "wave"
            if code.startswith("1."):
                group = "gear"
            details = tag.find_parent("details")
            action = details.p.get_text(" ", strip=True) if details and details.p else ""
            action = action.replace(" .", ".").replace(" ,", ",")
            targets = [a["href"][1:] for a in details.select('a[href^="#"]')] if details else []
            screens[screen]["items"].append(dict(name=title, type=tag.text, group=group, action=action, links=targets))
            kinds[group] += 1
        for note in room.select("details.mechanic:not([data-story]):not(.aftermath), p.scene-note"):
            if note.find_parent("dialog"):
                continue
            if note.has_attr("data-state-edge"):
                continue
            text = " ".join(p.get_text(" ", strip=True) for p in note.select("p:not([hidden])"))
            screens[parent]["notes"].append([note.summary.text if note.summary else "",
                                             text or note.get_text(" ", strip=True)])
    for key in SCENES:
        decision = source.select_one(f'[data-story="{key}"]')
        witness = source.select_one(f'.aftermath[data-of="{key}"]')
        choices = {}
        for row in decision.select("[data-path]"):
            path = row["data-path"]
            effect = witness.select_one(f'[data-path="{path}"]')
            passage = source.select_one(f'[data-state-edge="{key}"] [data-path="{path}"] span')
            choices[path] = dict(number=row["data-outcome-number"], action=row.span.text,
                                 at=row["data-act-at"], effect=effect.span.text,
                                 passage=passage.text if passage else "")
        assert set(choices) == {"gold", "grey", "other"}
        image = source.find(id=key).img["src"]
        assert image.startswith("data:image/jpeg;base64,")
        stories[key] = dict(number=decision["data-number"], art=image,
                            before=decision.select_one(".untouched").text, choices=choices,
                            witness=witness.find_parent("article")["id"])
    assert len(screens) == 46 and sum(bool(s["parent"]) for s in screens.values()) == 10
    assert len({c["number"] for story in stories.values() for c in story["choices"].values()}) == 27
    assert all(n["screen"] in screens for n in result["nodes"].values())
    assert all(c["at"] in screens for story in stories.values() for c in story["choices"].values())
    assert all(key in screens for s in screens.values() for item in s["items"] for key in item["links"])
    research = json.loads((TOOLS / "chapter_amplifier_research.json").read_text(encoding="utf-8"))
    charms = json.loads((TOOLS.parent / "references/hollow_knight/charm_interactions.json").read_text(encoding="utf-8"))
    result.update(screens=screens, stories=stories, kinds=kinds, research=research, charms=charms,
                  rules=gameplay_rules())
    return result


def build():
    data = read_data()
    page = (TOOLS / "chapter_atlas.html").read_text(encoding="utf-8")
    model = (TOOLS / "chapter_wave_geometry.js").read_text(encoding="utf-8")
    model = model.replace("/* WAVE_RULES */", json.dumps(data["rules"]))
    study = (TOOLS / "chapter_wave_study.js").read_text(encoding="utf-8")
    raw = subprocess.run(["node", "-"], input=model + "\n" + study, encoding="utf-8",
                         stdout=subprocess.PIPE, check=True)
    data["study"] = json.loads(raw.stdout)
    page = page.replace("/* GEOMETRY */", model)
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    page = page.replace("/* CHAPTER */", payload)
    OUTPUT.write_text(page, encoding="utf-8", newline="\n")
    print(f"{OUTPUT.name}: {len(data['nodes'])} nodes, {len(data['links'])} links, {data['kinds']}")


if __name__ == "__main__":
    build()
