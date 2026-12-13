"""Rebuild both review passes in memory using Pillow and audit their pixel differences."""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parent
ROUNDING = 2


def read_png(path, *, sprite=False):
    with Image.open(path) as image:
        if image.format != "PNG" or (sprite and image.mode != "RGBA"):
            raise ValueError(f"{path.name}: expected {'RGBA ' if sprite else ''}PNG")
        return image.convert("RGBA")


def check_keys(catalog):
    props = list(catalog["props"].values())
    required = {(entry["room"], (ROOT.parent / entry["key"]).resolve()) for entry in props}
    known = set(required)
    checked = set()
    for entry in props + catalog.get("gear", []):
        path = (ROOT.parent / entry["key"]).resolve()
        known.add((entry["room"], path))
        if path in checked:
            continue
        image = read_png(path)
        if image.size != tuple(entry["crop"][2:]):
            raise ValueError(f"{path.name}: size {image.size} differs from source crop")
        pixels = np.asarray(image)
        green = np.all(pixels[:, :, :3] == [0, 255, 0], axis=2)
        if not green.any() or green.all() or np.any(pixels[:, :, 3] != 255):
            raise ValueError(f"{path.name}: expected opaque sprite on pure green")
        checked.add(path)
    print(f"Keys: {len(checked)} unique PNGs, {len(known)} room bindings, {len(required)} props")
    return required, known


def overlay(canvas, coverage, sprite, x, y):
    left = max(0, x)
    top = max(0, y)
    right = min(canvas.width, x + sprite.width)
    bottom = min(canvas.height, y + sprite.height)
    if right <= left or bottom <= top:
        raise ValueError("entire sprite outside plate")
    visible = sprite.crop((left - x, top - y, right - x, bottom - y))
    coverage[top:bottom, left:right] |= np.asarray(visible.getchannel("A")) > 0
    canvas.alpha_composite(visible, dest=(left, top))


def compare(plate, assembled, rendered, coverage):
    if rendered.size != plate.size:
        raise ValueError(f"render size {rendered.size} differs from plate {plate.size}")
    actual = np.asarray(rendered)
    changed = np.any(actual != np.asarray(plate), axis=2)
    outside = int(np.count_nonzero(changed & ~coverage))
    difference = np.abs(np.subtract(actual, np.asarray(assembled), dtype=np.int16)).max(axis=2)
    excess = int(np.count_nonzero((difference > ROUNDING) & coverage))
    peak = int(difference[coverage].max(initial=0))
    return outside, excess, peak


def check_scene(scene, catalog, known, seen):
    room = scene["id"]
    source = catalog["plates"].get(room)
    if source:
        for field, source_field in (("plate", "png"), ("master", "master")):
            if (ROOT / scene[field]).resolve() != (ROOT.parent / source[source_field]).resolve():
                raise ValueError(f"{room}: {field} does not match layers.json")
    plate = read_png(ROOT / scene["plate"])
    master = read_png(ROOT / scene["master"])
    if plate.size != master.size:
        raise ValueError(f"{room}: plate {plate.size} differs from master {master.size}")

    raw = plate.copy()
    fitted = plate.copy()
    raw_area = np.zeros((plate.height, plate.width), dtype=bool)
    fitted_area = np.zeros_like(raw_area)
    for layer in scene["layers"]:
        key = (ROOT / layer["key"]).resolve()
        binding = (room, key)
        if binding not in known:
            raise ValueError(f"{room}: unexpected key {key.name}")
        if binding in seen:
            raise ValueError(f"{room}: duplicate key {key.name}")
        seen.add(binding)
        sprite = read_png(ROOT / layer["sprite"], sprite=True)
        masked = read_png(ROOT / layer["masked"], sprite=True)
        if sprite.size != masked.size:
            raise ValueError(f"{room}/{key.name}: mask changed dimensions")
        if np.any(np.asarray(masked.getchannel("A")) > np.asarray(sprite.getchannel("A"))):
            raise ValueError(f"{room}/{key.name}: mask added opacity")
        x, y = layer["x"], layer["y"]
        if not isinstance(x, int) or not isinstance(y, int):
            raise ValueError(f"{room}/{key.name}: non-integer position")
        overlay(raw, raw_area, sprite, x, y)
        overlay(fitted, fitted_area, masked, x, y)

    results = []
    for name, canvas, area in (("raw", raw, raw_area), ("fitted", fitted, fitted_area)):
        outside, excess, peak = compare(plate, canvas, read_png(ROOT / scene[name]), area)
        print(f"{scene['number']} {room} {name:6s}: area={area.sum()} "
              f"outside_changed={outside} above_tolerance={excess} max_delta={peak}")
        results.append((outside, excess, peak))
    return results


def main():
    catalog = json.loads((ROOT.parent / "layers.json").read_text(encoding="utf-8-sig"))
    required, known = check_keys(catalog)
    scenes = json.loads((ROOT / "review.json").read_text(encoding="utf-8-sig"))["scenes"]
    seen = set()
    results = []
    for scene in scenes:
        results.extend(check_scene(scene, catalog, known, seen))
    missing = required - seen
    if missing:
        raise ValueError("missing props: " + ", ".join(sorted(path.name for _, path in missing)))
    outside = sum(row[0] for row in results)
    excess = sum(row[1] for row in results)
    peak = max(row[2] for row in results)
    print(f"Total: {len(scenes)} scenes, {len(seen)} layers, {len(results)} renders, "
          f"outside_changed={outside}, above_tolerance={excess}, max_delta={peak}, "
          f"tolerance={ROUNDING}/255 inside, 0 outside")
    return int(bool(outside or excess))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, KeyError, TypeError, ValueError) as error:
        sys.exit(f"Verification failed: {error}")
