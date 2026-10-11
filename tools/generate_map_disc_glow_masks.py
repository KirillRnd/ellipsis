"""Generate alpha-only glow masks for the sixteen discs on Astyrim's map.

The final camera can be selected from the authored frontal variants v4-v8.
Every variant is registered to the established disc centers so comparisons
change the projected silhouette rather than the placement on the painted map.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


IMAGE_SIZE = (1443, 826)
MAP_CENTER = np.array([751.5, 350.0])
MAP_SCALE = np.array([208.0, -182.5])
CAMERA_TARGET = np.array([0.0, 0.0, 0.0])
CAMERA_UP = np.array([0.0, 0.0, 1.0])
CAMERA_PRESETS = {
    "v4": (np.array([0.0, -7.0, 13.4]), 4.95),
    "v6": (np.array([0.0, -7.3, 13.2]), 4.95),
    "v7": (np.array([0.0, -7.6, 13.0]), 4.98),
    "v8": (np.array([0.0, -7.9, 12.8]), 5.00),
}
REGISTRATION_REFERENCE_PRESET = "v7"
DEFAULT_CAMERA_PRESET = "v4"

# Traced from the accepted 1443x826 sheet, rather than a projected cylinder.
# This is the first-map destination: its painted rim is asymmetric and does
# not coincide with the synthetic camera silhouette at the lower/right edge.
BLUE_SHEET_SILHOUETTE = [
    (568, 582), (578, 581), (595, 587), (610, 591), (613, 599),
    (620, 594), (624, 598), (628, 613), (627, 632), (628, 644),
    (622, 659), (619, 676), (611, 694), (602, 708), (591, 715),
    (580, 720), (570, 723), (563, 722), (559, 716), (548, 714),
    (531, 709), (522, 707), (519, 695), (518, 677), (520, 659),
    (524, 641), (532, 622), (541, 606), (551, 593), (560, 586),
]
VIOLET_SHEET_SILHOUETTE = [
    (875, 594), (895, 588), (915, 583), (924, 582), (934, 589),
    (943, 604), (954, 625), (963, 649), (968, 674), (970, 697),
    (967, 711), (965, 714), (947, 720), (930, 727), (915, 733),
    (907, 727), (904, 716), (896, 708), (890, 686), (883, 665),
    (878, 646), (872, 626), (873, 608),
]

ELLIPSE_A = 6.0
ELLIPSE_B = math.sqrt(27.0)
DISC_OUTER_RADIUS = 0.82
DISC_THICKNESS = 0.60

DISC_IDS = [
    "neutral_wastes",
    "infrared_warm_gray",
    "gray_red_frontier",
    "red",
    "red_orange",
    "gold",
    "yellow",
    "yellow_green",
    "green",
    "turquoise",
    "cyan",
    "blue",
    "blue_violet",
    "violet",
    "ultraviolet_gray",
    "cold_gray",
]


def normalize(vector: np.ndarray) -> np.ndarray:
    return vector / np.linalg.norm(vector)


def camera_basis(preset: str) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, float]:
    eye, focal_length = CAMERA_PRESETS[preset]
    forward = normalize(CAMERA_TARGET - eye)
    right = normalize(np.cross(forward, CAMERA_UP))
    true_up = normalize(np.cross(right, forward))
    return eye, forward, right, true_up, focal_length


def project_raw(point: np.ndarray, preset: str) -> np.ndarray:
    eye, forward, right, true_up, focal_length = camera_basis(preset)
    relative = point - eye
    depth = float(relative @ forward)
    projected = np.array(
        [focal_length * float(relative @ right) / depth, focal_length * float(relative @ true_up) / depth]
    )
    return projected


def ellipse_centers() -> list[np.ndarray]:
    return [
        np.array([ELLIPSE_A * math.cos(angle), ELLIPSE_B * math.sin(angle), 0.0])
        for angle in (math.tau * index / len(DISC_IDS) for index in range(len(DISC_IDS)))
    ]


def fitted_map_transform(preset: str) -> tuple[np.ndarray, np.ndarray]:
    """Keep all candidate cameras registered to the established v7 disc centers."""
    reference = np.array(
        [MAP_CENTER + project_raw(center, REGISTRATION_REFERENCE_PRESET) * MAP_SCALE for center in ellipse_centers()]
    )
    candidate = np.array([project_raw(center, preset) for center in ellipse_centers()])
    center = np.zeros(2)
    scale = np.zeros(2)
    for axis in range(2):
        design = np.column_stack([candidate[:, axis], np.ones(len(candidate))])
        scale[axis], center[axis] = np.linalg.lstsq(design, reference[:, axis], rcond=None)[0]
    return center, scale


def project(point: np.ndarray, preset: str, map_center: np.ndarray, map_scale: np.ndarray) -> np.ndarray:
    return map_center + project_raw(point, preset) * map_scale


def disc_silhouette(
    index: int,
    preset: str,
    map_center: np.ndarray,
    map_scale: np.ndarray,
) -> list[tuple[float, float]]:
    angle = math.tau * index / len(DISC_IDS)
    center = np.array([ELLIPSE_A * math.cos(angle), ELLIPSE_B * math.sin(angle), 0.0])
    axis = normalize(np.array([-ELLIPSE_A * math.sin(angle), ELLIPSE_B * math.cos(angle), 0.0]))
    radial = normalize(np.cross(np.array([0.0, 0.0, 1.0]), axis))
    vertical = normalize(np.cross(axis, radial))
    points: list[tuple[float, float]] = []
    for side in (-0.5, 0.5):
        for step in range(128):
            phase = math.tau * step / 128.0
            point = (
                center
                + side * DISC_THICKNESS * axis
                + DISC_OUTER_RADIUS * math.cos(phase) * radial
                + DISC_OUTER_RADIUS * math.sin(phase) * vertical
            )
            projected = project(point, preset, map_center, map_scale)
            points.append((float(projected[0]), float(projected[1])))
    return convex_hull(points)


def convex_hull(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    ordered = sorted(set(points))
    if len(ordered) <= 1:
        return ordered

    def cross(origin, a, b):
        return (a[0] - origin[0]) * (b[1] - origin[1]) - (a[1] - origin[1]) * (b[0] - origin[0])

    lower: list[tuple[float, float]] = []
    for point in ordered:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], point) <= 0:
            lower.pop()
        lower.append(point)
    upper: list[tuple[float, float]] = []
    for point in reversed(ordered):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], point) <= 0:
            upper.pop()
        upper.append(point)
    return lower[:-1] + upper[:-1]


def render_masks(preset: str, output_dir: Path) -> list[Image.Image]:
    map_center, map_scale = fitted_map_transform(preset)
    output_dir.mkdir(parents=True, exist_ok=True)
    masks = []
    for index, disc_id in enumerate(DISC_IDS):
        image = Image.new("RGBA", IMAGE_SIZE, (0, 0, 0, 0))
        alpha = Image.new("L", IMAGE_SIZE, 0)
        ImageDraw.Draw(alpha).polygon(
            BLUE_SHEET_SILHOUETTE if index == 11 else VIOLET_SHEET_SILHOUETTE if index == 13 else disc_silhouette(index, preset, map_center, map_scale),
            fill=255,
        )
        image.putalpha(alpha)
        image.save(output_dir / f"{index:02d}_{disc_id}.png", optimize=True)
        masks.append(alpha)
    return masks


def render_preview(source_path: Path, masks: list[Image.Image], output_path: Path) -> None:
    source = Image.open(source_path).convert("RGBA")
    overlay = Image.new("RGBA", IMAGE_SIZE, (0, 0, 0, 0))
    for alpha in masks:
        expanded = alpha.filter(ImageFilter.MaxFilter(11))
        outline = np.maximum(
            np.asarray(expanded, dtype=np.int16) - np.asarray(alpha, dtype=np.int16),
            0,
        ).astype(np.uint8)
        color = Image.new("RGBA", IMAGE_SIZE, (255, 235, 128, 0))
        color.putalpha(Image.fromarray(outline))
        overlay = Image.alpha_composite(overlay, color)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    Image.alpha_composite(source, overlay).save(output_path)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--camera", choices=CAMERA_PRESETS, default=DEFAULT_CAMERA_PRESET)
    parser.add_argument("--output-dir", type=Path)
    parser.add_argument("--preview", type=Path)
    args = parser.parse_args()
    project_root = Path(__file__).resolve().parents[1]
    output_dir = args.output_dir or project_root / "godot/assets/prologue/items/map_disc_glow_masks"
    masks = render_masks(args.camera, output_dir)
    if args.preview:
        render_preview(
            project_root / "godot/assets/prologue/items/astarim_map_sheet_alpha.png",
            masks,
            args.preview,
        )


if __name__ == "__main__":
    main()
