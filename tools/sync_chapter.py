"""Publish the accepted chapter into the Godot project. Copy original PNGs verbatim."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from shutil import copyfile
from PIL import Image

BASE = Path(__file__).resolve().parents[1]
ATLAS = BASE / "production/chapter_one/scenes_r1"
OUT = BASE / "godot/chapter"


def read(name):
    return json.loads((ATLAS/name).read_text(encoding="utf-8-sig"))


def publish(original, relative, alpha=False):
    src = ATLAS / original
    dest = OUT / relative
    with Image.open(src) as im:
        assert im.format == "PNG", src
        if alpha:
            assert im.mode == "RGBA" and im.getchannel("A").getextrema()[0] == 0, src
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not dest.exists() or hashlib.sha256(dest.read_bytes()).digest() != hashlib.sha256(src.read_bytes()).digest():
        copyfile(src, dest)
    return "res://chapter/" + relative


def main():
    data = read("playdesk/action_map.json")
    rooms = data["rooms"]
    # The painted chip overlaps the slot's rectangle. Put the in-game inspection
    # ring on the exposed lip, using the offset pin from the reviewed sheet.
    slot = next(p for p in rooms["zoom-08"]["items"] if p["id"] == "zoom-08.05")
    slot["target"] = slot["pin"].copy()
    art = dict(backgrounds={}, items={}, layers={}, actors={})
    assert len(rooms) == 46 and sum(len(r["routes"]) for r in rooms.values()) == 90
    for key, room in rooms.items():
        art["backgrounds"][key] = publish(room["png"], f"art/{key}.png")
    for item in read("pickups/manifest.json"):
        art["items"][item["name"]] = publish("pickups/"+item["png"], "goods/"+Path(item["png"]).name, True)
    for item in read("layers.json")["gear"]:
        art["items"][item["name"]] = publish(item["png"], "goods/"+Path(item["png"]).name, True)
    for shot in read("chroma_review/review.json")["scenes"]:
        key = shot["id"]
        # №41 has a wider, self-contained view. Its original overlay is a different scale.
        if key == "cat":
            continue
        art["layers"][key] = []
        for obj in shot["layers"]:
            path = publish("chroma_review/"+obj["masked"], "layers/"+obj["id"]+".png", True)
            art["layers"][key].append(dict(id=obj["id"], path=path, light=obj["light"],
                rect=[obj[v] for v in ("x", "y", "width", "height")]))
    for who in ("tiu", "warn", "irvel", "orum", "golden_knight"):
        publish(BASE/"artbook"/(who+".png"), "portraits/"+who+".png")
    for name in ("allies","locals","fixtures"):
        meta = ATLAS/"sprites"/(name+".json")
        if not meta.is_file():
            continue
        sheet = publish("sprites/"+name+".png", "people/"+name+".png", True)
        for key, rect in read(meta)["regions"].items():
            art["actors"][key] = dict(path=sheet, rect=rect)
    assert len(art["items"]) == 45
    assert all(o["name"] in art["items"] for room in rooms.values() for o in room.get("placement", []))
    for name, value in (("data", data), ("art", art)):
        (OUT/(name+".json")).write_bytes((json.dumps(value, ensure_ascii=False, indent=2)+"\n").encode())
    print({k:len(v) for k,v in art.items()})


if __name__ == "__main__":
    main()
