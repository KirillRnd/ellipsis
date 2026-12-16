#!/usr/bin/env python3
"""Static verification for the Ellipse 6.0 development sandbox.

This intentionally does not launch Godot. It validates source structure,
accepted resonance assets, input actions and scene routing.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
GODOT = ROOT / "godot"
BUNDLE = ROOT / "ellipse_resonances_exact_restore_v1_bundle"
ASSETS = BUNDLE / "accepted_assets"

EXPECTED_PAIRS = {
    "0:0": "ff",
    "0:1": "fs",
    "1:1": "ss",
    "1:2": "sg",
    "2:2": "gg",
    "2:3": "zg",
    "3:3": "zz",
    "3:4": "yz",
    "4:4": "yy",
    "4:5": "gy",
    "5:5": "gold_gold",
    "5:6": "kg",
    "6:6": "kk",
}

EXPECTED_ACTIONS = {
    "move_left",
    "move_right",
    "move_up",
    "move_down",
    "dash",
    "crossbar",
    "place_resonator",
    "resonator_volley",
    "toggle_pause_menu",
    "dev_color_previous",
    "dev_color_next",
    "dev_remove_last",
    "dev_clear",
    "dev_toggle_simulation",
    "dev_slower",
    "dev_faster",
}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)


def require_balanced_delimiters(source: str, label: str) -> None:
    pairs = {")": "(", "]": "[", "}": "{"}
    stack: list[tuple[str, int]] = []
    quote: str | None = None
    escaped = False
    line = 1
    index = 0
    while index < len(source):
        character = source[index]
        if character == "\n":
            line += 1
        if quote is not None:
            if escaped:
                escaped = False
            elif character == "\\":
                escaped = True
            elif character == quote:
                quote = None
            index += 1
            continue
        if character in ('"', "'"):
            quote = character
        elif character == "#":
            newline = source.find("\n", index)
            index = len(source) if newline < 0 else newline
            continue
        elif character in "([{":
            stack.append((character, line))
        elif character in ")]}":
            require(bool(stack) and stack[-1][0] == pairs[character], f"{label} has unmatched {character} on line {line}")
            stack.pop()
        index += 1
    require(quote is None, f"{label} has an unterminated string")
    if stack:
        raise AssertionError(f"{label} has an unclosed {stack[-1][0]} from line {stack[-1][1]}")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_text_lf(path: Path) -> str:
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def verify_catalog() -> None:
    path = GODOT / "scripts" / "dev" / "ResonanceCatalog.gd"
    text = path.read_text(encoding="utf-8")
    colors_block, resonances_block = text.split("const RESONANCES :=", maxsplit=1)
    geometries = re.findall(r'"geometry": "(circle|spiral|line)"', colors_block)
    require(len(geometries) == 7, "ResonanceCatalog must contain seven colors")
    require(set(geometries) == {"circle", "spiral", "line"}, "All three wave geometries must exist")
    pairs = dict(re.findall(r'"(\d:\d)": \{"id": "([a-z_]+)"', resonances_block))
    require(pairs == EXPECTED_PAIRS, f"Unexpected resonance matrix: {pairs}")

    geometry = (GODOT / "scripts" / "resonance" / "DeveloperResonanceGeometry.gd").read_text(encoding="utf-8")
    for resonance_id in EXPECTED_PAIRS.values():
        require(f'"{resonance_id}"' in geometry, f"Geometry builder is missing {resonance_id}")


def verify_bundle() -> None:
    manifest = json.loads((BUNDLE / "accepted_sources_manifest.json").read_text(encoding="utf-8"))
    original = manifest["original_block"]
    for kind in ("script", "overview"):
        path = ASSETS / Path(original[kind]).name
        actual = sha256_text_lf(path) if kind == "script" else sha256(path)
        require(actual == original[f"{kind}_sha256"], f"Hash mismatch: {path.name}")
    late = manifest["accepted_late_resonances"]
    require(len(late) == 6, "Manifest must contain six late resonances")
    for entry in late:
        for kind in ("generator", "snapshot", "gif"):
            filename = Path(entry[kind]).name
            path = ASSETS / filename
            require(path.is_file(), f"Missing accepted {kind}: {filename}")
            actual_hash = sha256_text_lf(path) if kind == "generator" else sha256(path)
            require(actual_hash == entry[f"{kind}_sha256"], f"Hash mismatch: {filename}")


def verify_project() -> None:
    project = (GODOT / "project.godot").read_text(encoding="utf-8")
    require('run/main_scene="res://scenes/MainMenu.tscn"' in project, "MainMenu must be the startup scene")
    for action in EXPECTED_ACTIONS:
        require(re.search(rf"(?m)^{re.escape(action)}=\{{", project) is not None, f"Missing Input Map action: {action}")
    for relative in (
        "scenes/MainMenu.tscn",
        "scenes/DeveloperRoom.tscn",
        "main.tscn",
        "assets/ui/main_menu/Ellipsis.png",
        "scripts/MainMenu.gd",
        "scripts/DeveloperRoom.gd",
        "scripts/dev/InfinitePenroseGrid.gd",
    ):
        require((GODOT / relative).is_file(), f"Missing runtime file: {relative}")

    developer_room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    require("func _input(event: InputEvent)" in developer_room, "DeveloperRoom must receive GUI-consumed pointer input")
    require("get_viewport().get_mouse_position()" in developer_room, "DeveloperRoom must track the live mouse position")
    require("func _unhandled_input" not in developer_room, "DeveloperRoom cursor must not depend on unhandled GUI input")


def verify_exact_restorations() -> None:
    renderer = (GODOT / "scripts" / "dev" / "DeveloperResonanceRenderer.gd").read_text(encoding="utf-8")
    room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    curve_data = (GODOT / "scripts" / "dev" / "ResonanceCurveData.gd").read_text(encoding="utf-8")
    infinite_penrose = (GODOT / "scripts" / "dev" / "InfinitePenroseGrid.gd").read_text(encoding="utf-8")

    require_balanced_delimiters(renderer, "DeveloperResonanceRenderer.gd")
    require_balanced_delimiters(room, "DeveloperRoom.gd")
    require_balanced_delimiters(infinite_penrose, "InfinitePenroseGrid.gd")

    require("ContinuousCascadeButton" in room, "Developer room needs a toggleable continuous cascade")
    fire_volley = room.split("func _fire_volley()", 1)[1].split("\n\nfunc ", 1)[0]
    require(fire_volley.count('_spawn_wave(source, "short", false)') == 1, "Manual volley must create one short front per resonator")
    require("CASCADE_COUNT" not in room, "Manual volley must not be expanded into a cascade")

    require(curve_data.count("Vector2(") == 1920, "Expected four complete accepted 480-point contour tables")
    require("_RADIAL_FOURIER_B64" in (ROOT / "tools" / "generate_resonance_curve_data.py").read_text(encoding="utf-8"), "Radial curve must come from the accepted payload")
    for coefficient in ("0.58", "0.86", "1.15", "0.30", "1.02", "1.31", "1.60", "0.56", "0.80"):
        require(coefficient in renderer, f"Missing accepted staged-curve coefficient {coefficient}")

    for bush_coefficient in ("0.96", "0.82", "0.76", "34.0", "-32.0", "24.0", "-24.0"):
        require(bush_coefficient in renderer, f"Missing accepted Z/Y bush coefficient {bush_coefficient}")
    require('var rotation := float(yellow_wave["angle"]) + PI' in renderer, "Z/Y bushes must be rotated 180 degrees along the yellow wave")
    require('var branch_names := ["M1", "M2", "M3", "M4", "M5"]' in renderer, "Z/Y must retain all five source branches")
    require("const BUSH_INITIAL_COMPLETED_BRANCHES := 1" in renderer, "Z/Y animation must start directly from its second branch step")
    require("ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL / float(branch_segments.size())" in renderer, "Each Z/Y branch must divide one cascade period among its segments")
    require('float(segment["growth_duration"])' in renderer, "Z/Y segment animation must use its cascade-derived duration")
    require('var age := float(group.get("effect_age", 0.0))' in renderer, "Z/Y growth must start when its resonance first becomes visible")
    require('"effect_age": maxf(0.0, pair_age - float(_resonance_birth_ages[resonance_key]))' in room, "Developer room must track resonance-local effect age")
    require("_resonance_birth_ages.clear()" in room, "Clearing the room must clear resonance growth clocks")
    require("each bush branch grows for exactly one cascade period" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover sequential Z/Y branch timing")
    require("branching bush animation starts directly from its second step" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover the requested Z/Y start phase")

    for yy_contract in (
        "const YY_LINE_COUNT := 13",
        "const YY_LINE_DELAY := 0.035",
        "const YY_LINE_REVEAL_TIME := 0.10",
        "const YY_PLATEAU_TIME := 0.22",
        "const YY_CYCLE_PERIODS := 2.0",
        "const YY_CYCLE_TIME := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * YY_CYCLE_PERIODS",
        "const YY_FADE_TIME := YY_CYCLE_TIME - YY_PLATEAU_TIME",
        "const YY_PARENT_HALF_LENGTH := 0.88 * (24.0 + 92.0 * YY_PLATEAU_TIME)",
        "fposmod(effect_age, YY_CYCLE_TIME)",
        "float(line_index) / float(YY_LINE_COUNT - 1)",
        'for point_value in group["points"]',
        "_yy_reverse_sweep(wave_a, wave_b)",
    ):
        require(yy_contract in renderer, f"Missing accepted Y/Y sector-fan contract: {yy_contract}")
    require('resonance["id"] == "yy" and first["volley_index"] != second["volley_index"]' not in room, "Y/Y must render every real A_i/B_j intersection")
    require('"volley_index": _current_volley_index' in room, "Every developer wave must retain its shared volley index")
    require("yellow resonance accepts real intersections across different cascade indices" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover all real Y/Y cascade intersections")
    require("yellow checkerboard reverses adjacent intersections to B-to-A" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover alternating Y/Y sweep directions")
    require("yellow fan pulse cycle lasts exactly two cascade periods" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock Y/Y pulse timing to the cascade period")
    require("all yellow fan rows use the accepted bottom-row size" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock one common Y/Y fan size")
    require("_resonance_parent_half_length" not in renderer, "Y/Y fan size must not grow with parent-wave age")

    for kg_contract in (
        "const KG_FINAL_DIAMETER_TO_CASCADE_SPACING := 0.92",
        "const KG_STAGE_COUNT := 2",
        "const KG_BASE_OUTER_RADIUS := KG_FINAL_OUTER_RADIUS / GOLDEN_RATIO",
        "const KG_INNER_RADIUS_RATIOS := [0.60, 0.78]",
        "KG_BASE_OUTER_RADIUS * pow(GOLDEN_RATIO, stage)",
    ):
        require(kg_contract in renderer, f"Missing accepted K/G star-spacing contract: {kg_contract}")
    require("final gold-red stars nearly touch across one cascade step" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock K/G final-star spacing")

    for lissajous_contract in (
        "const LISSAJOUS_RATIOS := [Vector2i(2, 1)]",
        "const LISSAJOUS_CYCLE_PERIODS := 2.0",
        "const LISSAJOUS_PRECESSION_PERIODS := 8.0",
        "const FS_EDGE_RETENTION_PERIODS := 1.0",
        "static func _lissajous_ratio(group: Dictionary)",
        "static func _lissajous_clock(age: float, group: Dictionary)",
        "static func _lissajous_precession(age: float, group: Dictionary)",
        "_lissajous_fast_coordinate(ratio, clock, precession)",
        "_minimum_spanning_graph_edges(points, groups)",
        "_minimum_spanning_forest",
        "_update_fs_edge_history",
        "_draw_persistent_lissajous_projections",
    ):
        require(lissajous_contract in renderer, f"Missing enhanced F/F and F/S Lissajous contract: {lissajous_contract}")
    require("phase * 1.9" not in renderer and "phase * 2.6" not in renderer, "F/F and F/S must not use unrelated animation clocks")
    require("Lissajous projection parameter completes one cycle per two cascade periods" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock Lissajous cadence")
    require("Lissajous phase precession completes one turn per eight cascade periods" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock slow Lissajous precession")
    require("F/S projection uses the fast coordinate of the shared Lissajous oscillator" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock the F/F to F/S projection relationship")
    require("Lissajous mode and phase are stable under source ordering" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock stable Lissajous pair identity")
    require("F/F and F/S minimum spanning tree connects each cloud without cyclic resonance edges" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock the acyclic F/F and F/S minimum spanning trees")
    require("F/F and F/S Kruskal selection prefers shorter Delaunay edges" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock minimum-weight F/F and F/S edge selection")
    require("departed F/S MST runners fade for exactly one cascade period" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock F/S runner persistence")
    require('resonance_id in ["fs", "gy", "gold_gold"]' in room, "F/S must retain departed MST runners in persistent resonance state")
    fs_projection = renderer.split("static func _draw_lissajous_projection_edge", 1)[1].split("\n\nstatic func ", 1)[0]
    require("draw_line" not in fs_projection, "F/S must render moving points without visible MST segments")
    require("projection_trail" not in renderer, "F/S runners must not leave a visible trail")

    for delaunay_contract in (
        "const DELAUNAY_COCIRCULAR_TOLERANCE := 0.08",
        "_draw_guarded_delaunay_edges(canvas, _unique_points(groups), groups",
        "_guarded_delaunay_stages(points, groups)",
        "_split_intersection_clouds(points, groups)",
        "_circumcircles_are_equivalent",
        "_triangle_uses_only_real_points",
        "if edge.x >= cluster.size() or edge.y >= cluster.size()",
        "if triangle.x >= cluster.size() or triangle.y >= cluster.size() or triangle.z >= cluster.size()",
    ):
        require(delaunay_contract in renderer, f"Missing shared S/S and S/G guarded-Delaunay contract: {delaunay_contract}")
    require("blue edges and circumcircles share the guarded Delaunay stage" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover the shared blue Delaunay pipeline")
    require("near-cocircular Delaunay alternatives share one stable visual primitive" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover cocircular Delaunay stabilization")
    require(renderer.count("_circumcircles_are_equivalent") == 5, "F/F, F/S, S/S, S/G, and K/K must share the cocircular stabilization predicate")
    require("static func _unique_points(groups: Array)" in renderer, "Delaunay resonances must collect all active unique intersections without a display cap")
    require("_unique_points(groups," not in renderer, "S/S, S/G, and K/K must not truncate active intersections at call sites")
    require("Delaunay resonances retain every active unique intersection beyond the old display cap" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover more than forty active Delaunay intersections")
    require("cocircular stabilization preserves triangles touching the guard ring" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must protect guard-ring boundary connections")

    for cyan_rosette_contract in (
        "const CYAN_ROSETTE_LAYERS := [1, 3]",
        "const CYAN_ROSETTE_SOURCE_LAUNCH_TIMES := [0.00, 0.14, 0.30, 0.48]",
        "const CYAN_ROSETTE_SOURCE_BASE_SPEED := 1.22",
        "const CYAN_ROSETTE_SOURCE_HARMONIC := 6.0",
        "const CYAN_ROSETTE_INSET := 0.92",
        "_triangle_incircle(first, second, third)",
        "_triangle_uses_only_real_points(triangle, cluster.size())",
        "_cyan_rosette_period_progress(age, 0)",
        "_cyan_rosette_period_progress(age, 1)",
        "var point_ages := _unique_point_effect_ages(points, groups)",
        "var radius := 0.18 + CYAN_ROSETTE_SOURCE_BASE_SPEED * source_age",
        "var a := (0.06 + 0.08 * float(layer)) * growth",
        "var b := (0.02 + 0.03 * float(layer)) * growth",
        "var phi := 0.7 * source_age + 0.35 * float(layer)",
        "params.z * cos(2.0 * CYAN_ROSETTE_SOURCE_HARMONIC * theta + 0.5 * params.w)",
        "var shared_rotation := _cyan_rosette_profile_rotation(expanded_profile)",
    ):
        require(cyan_rosette_contract in renderer, f"Missing cyan G/G incircle-rosette contract: {cyan_rosette_contract}")
    require("cyan rosettes use the exact incircle of each real Delaunay triangle" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover cyan G/G incircle placement")
    require("incircles keep cyan rosettes disjoint across a shared Delaunay edge" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover non-overlapping cyan G/G placement")
    require("cyan rosettes retain only their second and fourth geometric layers" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover the selected cyan G/G layers")
    require("cyan G/G animation keeps the main-branch quarter-speed cascade cadence" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock the restored main-branch cyan G/G cadence")
    require("cyan rosette fourth layer and new second layer complete after two main-branch animation periods" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover two-period cyan G/G growth")
    require("cyan rosette second-layer parameters exactly match the accepted Python source" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock cyan G/G source layer two")
    require("cyan rosette fourth-layer parameters exactly match the accepted Python source" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must lock cyan G/G source layer four")

    for gy_contract in (
        "const GY_TILE_DELAY := 0.05",
        "const GY_TILE_REVEAL_TIME := 0.13",
        "const GY_REVEAL_MANHATTAN_RADIUS := 2",
        'state["u"] = step_yellow / 3.0',
        'state["v"] = step_gold / 3.0',
        "_solve_normal_system(normal_gold, normal_yellow, Vector2(ResonanceCatalog.LINE_FRONT_NORMAL_SPEED, ResonanceCatalog.LINE_FRONT_NORMAL_SPEED))",
        "_nearest_lattice_vertex(local, u, v)",
        'state["tile_births"][tile_key] = minf',
    ):
        require(gy_contract in renderer, f"Missing accepted G/Y global rhomb-grid contract: {gy_contract}")
    require('"gy":\n\t\t\t_render_rhombic_grid' in renderer, "G/Y must keep drawing one persistent global grid between intersections")
    require('"global_state": global_state' not in room, "Global state must be shared by reference rather than copied into group literals")
    require('group["global_state"] = global_state' in room, "All G/Y intersections must reveal one shared global grid")
    require("global straight-wave grids solve both normal velocity constraints" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover global grid velocity")
    require("off-phase manual volleys remain exactly vertex-anchored" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover G/Y vertex anchoring")
    require("repeated rhomb cascades land exactly three grid edges apart" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover stable G/Y alignment across repeated cascades")

    for coefficient in ("1.45 * local_step", "0.95 * local_step", "2.9 * local_step"):
        require(coefficient in renderer, f"Missing accepted grid/Voronoi coefficient {coefficient}")
    for gg_contract in (
        "const GG_TILE_EDGE_SCALE := 0.42",
        "const GG_REVEAL_RADIUS_SCALE := 1.18",
        "const GG_TILE_DELAY := 0.055",
        "const GG_TILE_REVEAL_TIME := 0.13",
        "GG_TILE_EDGE_SCALE * typical_step",
        "GG_REVEAL_RADIUS_SCALE * float(state[\"typical_step\"])",
        "_interpolate_unoriented_angle(tangent_a.angle(), tangent_b.angle())",
        'state["tile_births"][tile_key] = minf',
    ):
        require(gg_contract in renderer, f"Missing accepted G/G global Penrose contract: {gg_contract}")
    require('"gold_gold":\n\t\t\t_render_penrose_grid' in renderer, "G/G must keep drawing one persistent global Penrose grid between intersections")
    require("Penrose reveal uses transformed global tile centers" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover global Penrose tile transforms")
    for infinite_contract in (
        "const PHASES := [0.17, 0.43, 0.69, 0.11, 0.57]",
        "const DUAL_SCALE := 2.5",
        "var pentagrid_center := (center + ORIGIN_SHIFT) / DUAL_SCALE",
        "for first_family in range(5)",
        "for second_family in range(first_family + 1, 5)",
        "base_address.append(ceili(",
        'tiles["|".join(vertex_keys)] = points',
    ):
        require(infinite_contract in infinite_penrose, f"Missing infinite de Bruijn pentagrid contract: {infinite_contract}")
    require("tiles_around_family_pair" in infinite_penrose and "penrose_build_thread" in (GODOT / "scripts" / "resonance" / "ResonancePersistentGeometry.gd").read_text(encoding="utf-8"), "G/G must stream its moving pentagrid window incrementally outside the main thread")
    require("Penrose pentagrid generates tiles around arbitrarily distant visible regions" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover conditionally infinite G/G generation")
    require("Geometry2D.triangulate_delaunay" in renderer, "K/K must use guarded Delaunay dual segments")
    require('preload("res://scripts/dev/ResonanceCurveData.gd")' in renderer, "Curve tables must be loaded explicitly without the editor class cache")
    require('preload("res://scripts/dev/InfinitePenroseGrid.gd")' in renderer, "Infinite Penrose generator must be loaded explicitly without the editor class cache")
    require(renderer.count("ResonanceCurveData.") == 1, "Renderer must only mention the curve class name inside its preload path")
    require(renderer.count("InfinitePenroseGrid.") == 1, "Renderer must only mention the infinite Penrose class name inside its preload path")


def verify_developer_presets() -> None:
    room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    preset_block = room.split("const PRESETS := [", 1)[1].split("\n]", 1)[0]
    pairs = re.findall(r'"pair": Vector2i\((\d), (\d)\)', preset_block)
    expected = [tuple(key.split(":")) for key in EXPECTED_PAIRS]
    require(pairs == expected, f"Preset menu must contain all 13 resonance pairs in order: {pairs}")
    require(preset_block.count('"positions":') == 13, "Every preset needs two configured positions")
    require(preset_block.count('"angles":') == 13, "Every preset needs two configured wave angles")
    require('name = "ResonancePresetMenu"' in room, "Developer room needs a visible preset menu")
    require("func _load_preset(index: int)" in room, "Preset selection must rebuild the sandbox")
    require('ResonatorInstance.new(StringName("dev-%d" % _next_source_id), colors[source_index])' in room, "Preset must create physical instances for both configured colors")
    require("_spawn_resonator(instance" in room, "Preset must place both configured physical instances")


def verify_v6_3_foundation() -> None:
    instance = (GODOT / "scripts" / "resonance" / "ResonatorInstance.gd").read_text(encoding="utf-8")
    queue = (GODOT / "scripts" / "resonance" / "ResonatorPlacementQueue.gd").read_text(encoding="utf-8")
    blueprint = (GODOT / "scripts" / "resonance" / "ResonatorBlueprint.gd").read_text(encoding="utf-8")
    modifiers = (GODOT / "scripts" / "modifiers" / "ModifierCatalog.gd").read_text(encoding="utf-8")
    room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    smoke = (GODOT / "tests" / "v6_3_foundation_smoke.gd").read_text(encoding="utf-8")
    require("resonator_instance_id" in instance and "visual_variant_id" in instance, "Physical Resonator instances need stable identity and sibling visuals")
    require("var _placement_queue := ResonatorPlacementQueue.new()" in room, "Dev Room must use the shared gameplay FIFO")
    require("removed = _entries.pop_front()" in queue, "Shared placement queue must evict the oldest physical instance")
    require("const EDGES := [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0)]" in blueprint, "Blueprint must expose three stable physical edges")
    for definition_id in (
        "edge_power_boost", "edge_phase_overheat", "edge_neutral_discharge",
        "edge_residue_collector", "global_gray_charge", "global_gray_climax",
    ):
        require(f'&"{definition_id}"' in modifiers, f"Modifier catalog is missing {definition_id}")
    require("v6_3_foundation_smoke: PASS" in smoke, "6.3 foundation needs a dedicated smoke test")


def verify_gameplay_entity_split() -> None:
    project = (GODOT / "project.godot").read_text(encoding="utf-8")
    main_scene = (GODOT / "main.tscn").read_text(encoding="utf-8")
    main = (GODOT / "scripts" / "Main.gd").read_text(encoding="utf-8")
    adventure = (GODOT / "scripts" / "Adventure.gd").read_text(encoding="utf-8")
    adventure_field = (GODOT / "scripts" / "adventure" / "AdventureResonanceField.gd").read_text(encoding="utf-8")
    adventure_item = (GODOT / "scripts" / "adventure" / "AdventureItem.gd").read_text(encoding="utf-8")
    adventure_showcase = (GODOT / "scripts" / "adventure" / "AdventureShowcase.gd").read_text(encoding="utf-8")
    arena_field = (GODOT / "scripts" / "resonance" / "ArenaResonanceField.gd").read_text(encoding="utf-8")
    player_scene = (GODOT / "scenes" / "Player.tscn").read_text(encoding="utf-8")
    exit_gate_scene = (GODOT / "scenes" / "ExitGate.tscn").read_text(encoding="utf-8")
    driven_crossbar_scene = (GODOT / "scenes" / "SteelCrossbarDriven.tscn").read_text(encoding="utf-8")
    architecture_smoke = (GODOT / "tests" / "adventure_arena_architecture_smoke.gd").read_text(encoding="utf-8")
    vertical_smoke = (GODOT / "tests" / "adventure_vertical_slice_smoke.gd").read_text(encoding="utf-8")
    visual_capture = (GODOT / "tests" / "adventure_visual_capture.gd").read_text(encoding="utf-8")
    prologue_smoke = (GODOT / "tests" / "prologue_four_rooms_smoke.gd").read_text(encoding="utf-8")
    crossbar_input_smoke = (GODOT / "tests" / "crossbar_input_smoke.gd").read_text(encoding="utf-8")
    prologue_controller = (GODOT / "scripts" / "adventure" / "PrologueFourRooms.gd").read_text(encoding="utf-8")
    prologue_visual = (GODOT / "tests" / "prologue_four_rooms_visual_capture.gd").read_text(encoding="utf-8")
    acceptance_runner = (ROOT / "tools" / "run_v6_acceptance.ps1").read_text(encoding="utf-8")
    ability_hud = (GODOT / "scripts" / "AbilityHud.gd").read_text(encoding="utf-8")
    resonator_queue = (GODOT / "scripts" / "ResonatorQueueStrip.gd").read_text(encoding="utf-8")
    runtime_smoke = (GODOT / "tests" / "arena_shared_resonance_smoke.gd").read_text(encoding="utf-8")
    require('run/main_scene="res://scenes/MainMenu.tscn"' in project, "Main Menu must remain the application entry shell")
    require('Settings="*res://scripts/SettingsMenu.gd"' in project, "ordinary Settings menu must remain a global overlay")
    require('[node name="Adventure" parent="."' in main_scene and '[node name="Arena" parent="."' in main_scene, "game session must expose Adventure and Arena as its two gameplay roots")
    require("WaveManager.tscn" not in main_scene, "game session must not mount the legacy parallel wave runtime")
    require(main_scene.index('[node name="ResonanceField"') < main_scene.index('[node name="Player"'), "shared wave layer must render behind physical Arena sprites")
    require("Background" in adventure and "LayeredSprites" in adventure and "add_layered_sprite" in adventure, "Adventure must use background plus optionally interactive layered sprites")
    require("AdventurePlaceholderBackground" in adventure and "configure_playable_scene" in adventure, "Adventure needs a replaceable 16:9 primitive vertical slice")
    require("show_playable_dialogue" in adventure and "item_event.emit" in adventure, "Adventure NPCs must route events into the existing dialogue overlay")
    require("ResonatorPlacementQueue.new()" in adventure_field and "ResonanceRuntime.new()" in adventure_field, "Adventure must share the physical FIFO and resonance runtime")
    require("func fire_volley" in adventure_field and "remove_persistent_waves" in adventure_field, "Adventure Resonators need the shared manual volley lifecycle")
    require("_advance_automatic_sequence" not in adventure_field and "_advance_volley_input" in adventure, "Adventure Resonators must use ordinary short, hold, and release controls")
    require("apply_prying_tool" in adventure_item and "apply_resonance" in adventure_item, "Adventure items need physical Resonance and Prying Tool reactions")
    require('"label": "ДВЕРЬ"' in adventure_showcase and '"required_resonance": &"ff"' in adventure_showcase, "showcase needs a primitive door and a real resonance solution")
    require("transition_requested.connect" in adventure_showcase and "show_playable_dialogue" in adventure_showcase, "showcase must connect its NPC dialogue and real exit transition")
    require("INTERLUDE_OVERLAY_SCENE" in adventure and "INTERLUDE_OVERLAY_SCENE" not in main, "former interlude presentation must be owned by Adventure")
    require("RESONATOR_SCRIPT" not in main and 'spawn_wave("player", "resonator"' not in main, "Arena must not create legacy player Resonators or waves")
    require("var _runtime := ResonanceRuntime.new()" in arena_field and "DeveloperResonanceGeometry.build_snapshot" in arena_field, "Arena must use the Dev Room simulation and render model")
    require('position = Vector2(0, -104)\nz_index = 0' in player_scene, "held Kovyryalka must render above the Arena background")
    require('[node name="Body" type="AnimatedSprite2D" parent="VisualRoot"]\nz_index = 1' in player_scene, "player body must render in front of the held Kovyryalka")
    require('[node name="ExitGate" type="Sprite2D"]\nz_index = 0' in exit_gate_scene, "exit gate must render above the Arena background")
    require('[node name="SteelCrossbarDriven" type="Node2D"]\nz_index = 1' in driven_crossbar_scene, "driven Kovyryalka must render above the Arena background")
    require("adventure_arena_architecture_smoke: PASS" in architecture_smoke, "gameplay entity split needs a dedicated smoke test")
    require("adventure_vertical_slice_smoke: PASS" in vertical_smoke, "playable Adventure vertical slice needs a dedicated smoke test")
    require("res://tests/adventure_visual_capture.gd" in acceptance_runner, "Adventure GPU capture must be executable by the acceptance runner")
    require("prologue_four_rooms_smoke: PASS" in prologue_smoke, "complete prologue needs a connected smoke test")
    require("crossbar_input_smoke: PASS" in crossbar_input_smoke, "real short and held E input needs a dedicated regression test")
    require("res://tests/prologue_four_rooms_visual_capture.gd" in acceptance_runner, "complete prologue GPU capture must be executable by the acceptance runner")
    require("AbilityHud.new()" in adventure and "AbilityHud.new()" in prologue_controller, "Adventure and prologue Arena must reuse the Dev AbilityHud")
    scene_ui_contract = (GODOT / "scripts" / "ui" / "SceneUiContract.gd").read_text(encoding="utf-8")
    require("position = SceneUiContract.ACTION_DOCK_RECT.position" in ability_hud, "shared FIFO HUD must use the right action dock contract")
    require("const GAMEPLAY_RECT := Rect2(16.0, 84.0, 1076.0, 568.0)" in scene_ui_contract, "gameplay must reserve a separate right action column")
    require("const ACTION_DOCK_RECT := Rect2(1108.0, 84.0, 156.0, 568.0)" in scene_ui_contract, "shared actions must occupy the compact fixed right dock")
    require("const TRIANGLE_SIDE := 92.0" in resonator_queue and "const TRIANGLE_HEIGHT := 79.674337" in resonator_queue, "FIFO HUD triangle must use equilateral geometry")
    require("arena_shared_resonance_smoke: PASS" in runtime_smoke, "shared Arena resonance runtime needs a dedicated smoke test")


def verify_developer_timing() -> None:
    main = (GODOT / "scripts" / "Main.gd").read_text(encoding="utf-8")
    wave = (GODOT / "scripts" / "Wave.gd").read_text(encoding="utf-8")
    catalog = (GODOT / "scripts" / "dev" / "ResonanceCatalog.gd").read_text(encoding="utf-8")
    room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    runtime = (GODOT / "scripts" / "resonance" / "ResonanceRuntime.gd").read_text(encoding="utf-8")
    renderer = (GODOT / "scripts" / "dev" / "DeveloperResonanceRenderer.gd").read_text(encoding="utf-8")
    main_interval = re.search(r"const RESONATOR_VOLLEY_INTERVAL := (.+)", main)
    dev_interval = re.search(r"const GAME_RESONATOR_VOLLEY_INTERVAL := (.+)", catalog)
    require(main_interval is not None and dev_interval is not None, "Both game and developer volley intervals must be declared")
    require(main_interval.group(1).strip() == dev_interval.group(1).strip(), "Developer x1 cascade timing must exactly match the main game")
    require("const SHARED_SPEED := ResonanceCatalog.CIRCLE_FRONT_SPEED" in wave, "Main circular fronts must use the catalog's circle-specific speed")
    require("const CIRCLE_FRONT_SPEED := ResonatorGameplayRules.WAVE_STEP_DISTANCE / ResonatorGameplayRules.METRONOME_PERIOD" in catalog, "Circle speed must derive independently from the shared units")
    require("const LINE_FRONT_NORMAL_SPEED := ResonatorGameplayRules.WAVE_STEP_DISTANCE / ResonatorGameplayRules.METRONOME_PERIOD" in catalog, "Line normal speed must derive independently from the shared units")
    require("const SPIRAL_HEAD_RADIAL_SPEED := ResonatorGameplayRules.WAVE_STEP_DISTANCE / ResonatorGameplayRules.METRONOME_PERIOD" in catalog, "Spiral head speed must derive independently from the shared units")
    require("const GAME_CASCADE_SPACING := ResonatorGameplayRules.WAVE_STEP_DISTANCE" in catalog, "Cascade spacing must use the canonical shared front-step distance")
    require("const CASCADE_PERIOD := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL" in room, "Developer cascade must use the shared game-rate value")
    require(renderer.count("ResonanceCatalog.GAME_CASCADE_SPACING") >= 3, "Straight-wave grids and K/G star spacing must use the shared cascade spacing")
    require("_fire_cascade_step(_cascade_accumulator)" in room, "Developer cascade must preserve sub-frame launch timing")
    require('"age": initial_age' in runtime and '"extent": _initial_front_extent(initial_age, spec["geometry"], spiral_mode)' in runtime, "New cascade waves must start at their exact type-specific sub-frame position")
    require("cascade waves preserve their exact sub-frame launch age" in (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8"), "Developer smoke test must cover frame-rate-independent cascade spacing")


def verify_refactored_architecture() -> None:
    renderer = (GODOT / "scripts" / "dev" / "DeveloperResonanceRenderer.gd").read_text(encoding="utf-8")
    geometry = (GODOT / "scripts" / "resonance" / "DeveloperResonanceGeometry.gd").read_text(encoding="utf-8")
    graph = (GODOT / "scripts" / "resonance" / "ResonanceGraphGeometry.gd").read_text(encoding="utf-8")
    persistent = (GODOT / "scripts" / "resonance" / "ResonancePersistentGeometry.gd").read_text(encoding="utf-8")
    runtime = (GODOT / "scripts" / "resonance" / "ResonanceRuntime.gd").read_text(encoding="utf-8")
    render_model = (GODOT / "scripts" / "resonance" / "ResonanceRenderModel.gd").read_text(encoding="utf-8")
    effects = (GODOT / "scripts" / "dev" / "DeveloperResonanceEffects.gd").read_text(encoding="utf-8")
    room = (GODOT / "scripts" / "DeveloperRoom.gd").read_text(encoding="utf-8")
    smoke = (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8")
    gameplay_rules = (GODOT / "scripts" / "resonance" / "ResonatorGameplayRules.gd").read_text(encoding="utf-8")
    ability_hud = (GODOT / "scripts" / "AbilityHud.gd").read_text(encoding="utf-8")
    player = (GODOT / "scripts" / "PlayerController.gd").read_text(encoding="utf-8")
    crossbar = (GODOT / "scripts" / "SteelCrossbarDriven.gd").read_text(encoding="utf-8")
    main = (GODOT / "scripts" / "Main.gd").read_text(encoding="utf-8")
    project = (GODOT / "project.godot").read_text(encoding="utf-8")
    wave_manager = (GODOT / "scripts" / "WaveManager.gd").read_text(encoding="utf-8")
    wave = (GODOT / "scripts" / "Wave.gd").read_text(encoding="utf-8")
    safe_zone_geometry = (GODOT / "scripts" / "resonance" / "SafeZoneGeometry.gd").read_text(encoding="utf-8")
    visual_style = (GODOT / "scripts" / "resonance" / "ResonanceVisualStyle.gd").read_text(encoding="utf-8")
    settings = (GODOT / "scripts" / "SettingsMenu.gd").read_text(encoding="utf-8")
    settings_runtime = (GODOT / "scripts" / "settings" / "SettingsRuntime.gd").read_text(encoding="utf-8")
    document_host = (GODOT / "scripts" / "documents" / "DocumentHost.gd").read_text(encoding="utf-8")
    blueprint_document = (GODOT / "scripts" / "documents" / "BlueprintDocument.gd").read_text(encoding="utf-8")
    map_document = (GODOT / "scripts" / "documents" / "MapDocument.gd").read_text(encoding="utf-8")
    navigation_hud = (GODOT / "scripts" / "ui" / "GlobalNavigationHud.gd").read_text(encoding="utf-8")

    for label, source in (
        ("DeveloperResonanceRenderer.gd", renderer),
        ("DeveloperResonanceGeometry.gd", geometry),
        ("ResonanceGraphGeometry.gd", graph),
        ("ResonancePersistentGeometry.gd", persistent),
        ("ResonanceRuntime.gd", runtime),
        ("ResonanceRenderModel.gd", render_model),
        ("DeveloperResonanceEffects.gd", effects),
        ("DeveloperRoom.gd", room),
        ("ResonatorGameplayRules.gd", gameplay_rules),
        ("AbilityHud.gd", ability_hud),
        ("SettingsMenu.gd", settings),
        ("SettingsRuntime.gd", settings_runtime),
        ("DocumentHost.gd", document_host),
        ("BlueprintDocument.gd", blueprint_document),
        ("MapDocument.gd", map_document),
        ("GlobalNavigationHud.gd", navigation_hud),
        ("Wave.gd", wave),
        ("SafeZoneGeometry.gd", safe_zone_geometry),
        ("ResonanceVisualStyle.gd", visual_style),
    ):
        require_balanced_delimiters(source, label)

    for forbidden in (
        "ResonanceCatalog",
        "DeveloperWaveGeometry",
        "simulation_age",
        "groups_by_type",
        "global_state",
        "effect_age",
    ):
        require(forbidden not in renderer, f"Passive renderer must not depend on {forbidden}")
    for primitive in ('&"polyline"', '&"circle"', '&"line"', '&"arc"'):
        require(primitive in renderer, f"Passive renderer is missing primitive command {primitive}")
    require("DeveloperResonanceRenderer.draw(self, _render_commands)" in room, "DeveloperRoom draw pass must only submit its prepared command buffer")
    draw_body = room.split("func _draw() -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    require("DeveloperResonanceGeometry" not in draw_body and "DeveloperWaveGeometry" not in draw_body, "DeveloperRoom draw pass must not calculate gameplay geometry")

    require("static func build_snapshot" in geometry, "Geometry layer must build a complete render model from a runtime snapshot")
    require("ResonanceRenderModel.new()" in geometry and "model.seal()" in geometry, "Geometry output must be a sealed render model")
    require("assert(not _sealed" in render_model, "Render model must reject writes after sealing")
    for resonance_id in EXPECTED_PAIRS.values():
        require(f'"{resonance_id}"' in geometry, f"Geometry layer is missing accepted resonance {resonance_id}")
    require("minimum_spanning_graph_edges" in graph, "Graph geometry must own MST construction")
    for stateful_id in ('"fs"', '"gy"', '"gold_gold"'):
        require(stateful_id in persistent, f"Persistent geometry must own {stateful_id} state")
    require("ResonancePersistentGeometry.advance" in runtime, "Runtime must advance persistent geometry before publishing its snapshot")
    require("DeveloperResonanceGeometry" not in runtime and "DeveloperResonanceRenderer" not in runtime, "Runtime must not depend on geometry presentation or rendering")

    require("func consume(events: Array[Dictionary])" in effects, "Gameplay effects must consume semantic events")
    require("func drain_commands()" in effects, "Gameplay effects must expose independent effect commands")
    for command in ('&"natural_resonance_started"', '&"natural_resonance_ended"', '&"prying_success"'):
        require(command in effects, f"Gameplay effects are missing command {command}")
    require("DeveloperResonanceGeometry" not in effects and "DeveloperResonanceRenderer" not in effects, "Gameplay effects must not depend on geometry or rendering")

    for regression in (
        "rendering a paused runtime snapshot does not mutate simulation or persistent geometry",
        "gameplay effect commands do not retain mutable references to runtime events",
        "geometry emits only renderer-neutral primitives",
        "passive renderer has no dependency on gameplay catalogs or wave geometry",
    ):
        require(regression in smoke, f"Developer smoke test is missing architecture regression: {regression}")
    require("for preset_index in range(room.PRESETS.size())" in smoke, "Developer smoke must build geometry for all thirteen presets")

    # Game-like Dev Room controls must reuse the real HUD and one shared rules source.
    require("AbilityHud.new()" in room, "Game-like Dev Room must instantiate the real game AbilityHud")
    require("set_resonator_queue" in ability_hud and "ResonatorQueueStrip.new()" in ability_hud, "AbilityHud must expose the optional FIFO queue")
    for contract in (
        "const GAMEPLAY_RESONATOR_LIMIT := 3",
        "const LABORATORY_RESONATOR_LIMIT := 5",
        "const METRONOME_PERIOD := 0.5875",
        "const WAVE_STEP_DISTANCE := 69.325",
        "const RESONATOR_EFFECT_RADIUS := RESONATOR_EFFECT_RADIUS_STEPS * WAVE_STEP_DISTANCE",
        "const RESONATOR_WAVE_LIFETIME := RESONATOR_EFFECT_RADIUS_STEPS * METRONOME_PERIOD",
        "const SPIRAL_HEAD_STOP_AGE := RESONATOR_EFFECT_RADIUS_STEPS * METRONOME_PERIOD",
        "const SPIRAL_DRAIN_TIME := SPIRAL_SHORT_VISIBLE_TURNS * METRONOME_PERIOD",
        "const SPIRAL_SHORT_LIFETIME := SPIRAL_HEAD_STOP_AGE + SPIRAL_DRAIN_TIME",
        "const DIRECTIONAL_EFFECT_DEPTH_STEPS := 7.25",
        "const DIRECTIONAL_EFFECT_DEPTH := DIRECTIONAL_EFFECT_DEPTH_STEPS * WAVE_STEP_DISTANCE",
        "const DIRECTIONAL_WAVE_LIFETIME := DIRECTIONAL_EFFECT_DEPTH_STEPS * METRONOME_PERIOD",
        "const PRY_CONTACT_RADIUS := PRY_CONTACT_RADIUS_STEPS * WAVE_STEP_DISTANCE",
        "const SNAP_STEP := 16.0",
        "const PRY_HOLD_THRESHOLD := 0.16",
        "const RESONATOR_VOLLEY_INTERVAL := METRONOME_PERIOD",
    ):
        require(contract in gameplay_rules, f"Shared gameplay rules are missing: {contract}")
    require("ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL" in main, "Main game must use the shared volley interval")
    require("ResonatorGameplayRules.PRY_HOLD_THRESHOLD" in player, "Player input must use the shared prying hold threshold")
    require("ResonatorGameplayRules.PRY_SHORT_LIFETIME" in crossbar, "Main-game Prying Tool must use the shared effect parameters")
    require("ResonatorGameplayRules.PRY_SHORT_LIFETIME" in runtime, "Dev runtime Prying Tool must use the shared effect parameters")
    require("const RADIAL_WAVE_LIFETIME := ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME" in runtime, "Radial waves must stop at their displayed effect boundary")
    require("const DIRECTIONAL_WAVE_LIFETIME := ResonatorGameplayRules.DIRECTIONAL_WAVE_LIFETIME" in runtime, "Directional waves must use their enlarged triangle lifetime")
    require('elif spec["geometry"] == "line":' in runtime and "lifetime = DIRECTIONAL_WAVE_LIFETIME" in runtime, "Yellow and Gold fronts must reach the base of their triangle")
    require("const SHORT_SPIRAL_LIFETIME := ResonatorGameplayRules.SPIRAL_SHORT_LIFETIME" in runtime, "Short green spirals must retain their separate tail-drain lifetime")
    require("func deploy_prying_tool" in runtime and "var prying_tools" in runtime, "Dev runtime must own persistent deployed Prying Tool state")

    def input_action_block(action: str) -> str:
        return project.split(f"{action}={{", 1)[1].split("\n}", 1)[0]

    require("InputEventKey" in input_action_block("crossbar") and '"keycode":69' in input_action_block("crossbar"), "Prying Tool must use E")
    require("InputEventMouseButton" in input_action_block("place_resonator") and '"button_index":2' in input_action_block("place_resonator"), "Resonator placement and direction must use RMB")
    require("InputEventMouseButton" in input_action_block("resonator_volley") and '"button_index":1' in input_action_block("resonator_volley"), "Wave launch must use LMB")
    require('_create_slot(SceneUiContract.ACTION_CROSSBAR_RECT, E_TEXTURE' in ability_hud, "Ability HUD must show E for the Prying Tool in the first dock row")
    require('_create_slot(SceneUiContract.ACTION_VOLLEY_RECT, LMB_TEXTURE' in ability_hud, "Ability HUD must show LMB for waves in the second dock row")
    require('_create_slot(SceneUiContract.ACTION_PLACE_RECT, RMB_TEXTURE' in ability_hud, "Ability HUD must show RMB for placement in the third dock row")
    require("const INPUT_LAYOUT_VERSION := 2" in settings_runtime and "migrate_legacy_controls" in settings_runtime, "Saved legacy default controls must migrate to the new LMB/RMB/E layout")
    require("SETTINGS_RUNTIME_SCRIPT.new()" in settings, "Settings autoload must delegate persisted runtime state")
    require("DOCUMENT_HOST_SCRIPT.new()" in settings and "GLOBAL_NAVIGATION_HUD_SCRIPT.new()" in settings, "Settings autoload must delegate documents and global navigation")
    require("BLUEPRINT_DOCUMENT_SCRIPT.new()" in document_host and "MAP_DOCUMENT_SCRIPT.new()" in document_host, "Document host must own specialized Blueprint and Map controllers")
    require("_update_crossbar_aim_direction" not in player, "Prying Tool must not expose pointer direction selection")
    require('"direction"' not in runtime.split("func _make_prying_tool_state", 1)[1].split("\n\nfunc ", 1)[0], "Dev Prying Tool state must be directionless")
    require("for wave in waves:" in runtime.split("func _apply_prying_tool_state", 1)[1].split("\n\nfunc ", 1)[0], "Dev Prying Tool must inspect every coincident front in its radius")
    require("SteelCrossbarDriven.CONTACT_RADIUS * SteelCrossbarDriven.CONTACT_RADIUS - normal_distance * normal_distance" in wave_manager, "Main Prying Tool line gap must be the exact local circle chord")
    require("point_in_resonance_domain" in gameplay_rules and "point_in_wave_effect_zone" in gameplay_rules, "Resonances must share circle, triangle, and arena domain predicates")
    require('"safe_zones": safe_zones' in runtime and "func _build_safe_zones" in runtime, "Runtime snapshot must publish one unified world-space Safe Zone model")
    require('"incompatible_intersection"' in runtime and "not ResonanceCatalog.can_resonate" in runtime, "Every incompatible wave intersection must create a Safe Zone")
    require("_segment_circle_roots" in safe_zone_geometry and "clip_polyline" in safe_zone_geometry, "Safe Zone geometry must clip front segments at exact circle intersections")
    require("BOUNDARY_GLOW_WIDTH" in safe_zone_geometry and "BOUNDARY_LINE_WIDTH" in safe_zone_geometry and "BOUNDARY_CORE_WIDTH" in safe_zone_geometry, "Safe Zone boundaries must retain all three visual layers")
    require("const WAVE_GLOW_WIDTH := 11.0" in visual_style and "const RESONANCE_GLOW_WIDTH := 9.0" in visual_style, "Wave and resonance contour widths must use the accepted shared standards")
    require("return _layers(base_color, WAVE_GLOW_WIDTH, strength)" in visual_style and "return _layers(base_color, RESONANCE_GLOW_WIDTH, strength)" in visual_style, "Every wave and resonance stroke stack must derive from the two shared width constants")
    require("const BOUNDARY_GLOW_WIDTH := ResonanceVisualStyle.WAVE_GLOW_WIDTH * 0.5" in safe_zone_geometry and "const BOUNDARY_LINE_WIDTH := ResonanceVisualStyle.WAVE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO * 0.5" in safe_zone_geometry and "const BOUNDARY_CORE_WIDTH := ResonanceVisualStyle.CORE_WIDTH * 0.5" in safe_zone_geometry, "Safe Zone boundary halves must derive from the shared wave style instead of duplicating widths")
    require("const GLOW_ALPHA := 0.10" in visual_style and "const MAIN_ALPHA := 0.78" in visual_style and "const CORE_ALPHA := 0.42" in visual_style, "All standardized strokes must use the main-game brightness distribution")
    require("ResonanceVisualStyle.wave_layers" in geometry and "_standardize_resonance_strokes" in geometry, "Dev wave and resonance commands must pass through the shared visual style")
    require("model.draw_circle(point" not in geometry and "model.draw_circle(first" not in geometry and "model.draw_circle(second" not in geometry, "Resonances must not add generic bright markers at wave-intersection points")
    require('&"resonance_effect"' in geometry, "Filled points retained by a resonance must be explicitly identified as part of that resonance effect")
    require("const KG_STAR_POINTS := 8" in geometry and "range(KG_STAR_POINTS * 2 + 1)" in geometry, "Gold/Red inflation stars must use the accepted eight-point closed polygon")
    require("_base_voronoi_segment" in geometry and "KK_BASE_SEGMENT_HALF_LENGTH_RATIO" in geometry, "Base red-red Voronoi geometry must use one compact central straight segment")
    require("stages.is_empty()" in geometry and "minimum_spanning_graph_edges(points, groups)" in geometry, "Topology-driven resonances must provide a base figure for the first pair of fronts")
    require("ResonanceVisualStyle.wave_layers" in wave, "Main-game waves must use the same shared visual style as Dev Room")
    require("const BOUNDARY_HALF_LENGTH := LEGACY_BOUNDARY_HALF_LENGTH / 3.0" in safe_zone_geometry, "Safe Zone boundaries must be exactly three times shorter")
    require('"type": &"arc"' in safe_zone_geometry and 'var zone_radius := float(boundary["safe_zone_radius"])' in safe_zone_geometry, "Safe Zone boundaries must curve around their own circular radius")
    require("_clip_resonance_commands" in geometry and "SafeZoneGeometry.clip_polyline" in geometry, "Front and resonance visuals must share Safe Zone clipping")
    require("_resonance_figure_allowed(_command_figure_origin(command), domains, arena)" in geometry, "Resonance domain admission must be decided once from each complete figure's origin")
    require("_resonance_point_allowed" not in geometry and "_clip_boundary" not in geometry, "Arena and resonator domains must not hard-clip accepted resonance geometry")
    require('parameters["figure_origin"]' in render_model, "Render commands must be able to carry an exact semantic figure origin")
    require("set_visual_safe_gaps" in wave and "_interval_complement" in wave, "Main-game waves must omit Safe Zone intervals in their own geometry")
    require("SAFE_GAP_CLEAR_WIDTH" not in wave_manager and "SAFE_GAP_CORE_WIDTH" not in wave_manager, "Main-game Safe Zone interiors must be empty instead of overpainted")
    require("DeveloperWaveGeometry.intersections_cached(first, second" in runtime and '"gaps"' not in runtime, "Safe Zones must replace wave-attached gaps without destroying a whole resonance pair")
    build_snapshot_body = geometry.split("static func build_snapshot", 1)[1].split("\n\nstatic func ", 1)[0]
    require("persistent_global_states" not in build_snapshot_body, "Inactive persistent resonance geometry must not remain after active wave groups disappear")
    for regression in (
        "game-like mode never exceeds three resonators",
        "fourth game-like placement replaces the oldest FIFO entry",
        "game-like placement uses the shared fine snap",
        "held RMB commits the chosen yellow/gold propagation direction",
        "game-like Dev Room reuses the real game AbilityHud",
        "ordinary deployed Prying Tool catches a front that arrives during its lifetime",
        "held E Prying Tool suppresses every coincident front without a count limit",
        "moving the pointer during held E cannot select a Prying Tool direction",
        "Prying Tool cuts only its local interval out of resonance geometry",
        "local Prying Tool mask does not destroy an entire resonance pair outside its radius",
        "every active Violet/Green non-pair intersection becomes a Safe Zone",
        "both Safe Zone ends receive two colored three-layer boundaries",
        "persistent resonance geometry cannot remain after its active wave groups leave their zones",
    ):
        require(regression in smoke, f"Developer smoke is missing game-like mode regression: {regression}")

    catalog = (GODOT / "scripts" / "dev" / "ResonanceCatalog.gd").read_text(encoding="utf-8")
    main = (GODOT / "scripts" / "Main.gd").read_text(encoding="utf-8")
    wave = (GODOT / "scripts" / "Wave.gd").read_text(encoding="utf-8")
    require("const GAME_CASCADE_SPACING := ResonatorGameplayRules.WAVE_STEP_DISTANCE" in catalog, "Shared cascade spacing must use the canonical front-step distance")
    require(re.search(r"const RESONATOR_VOLLEY_INTERVAL := (.+)", main).group(1).strip() == re.search(r"const GAME_RESONATOR_VOLLEY_INTERVAL := (.+)", catalog).group(1).strip(), "Game and Dev Room volley periods must match")
    require("const SHARED_SPEED := ResonanceCatalog.CIRCLE_FRONT_SPEED" in wave, "Main circular waves must use the type-specific runtime circle speed")


def verify_spiral_modes() -> None:
    runtime = (GODOT / "scripts" / "resonance" / "ResonanceRuntime.gd").read_text(encoding="utf-8")
    geometry = (GODOT / "scripts" / "dev" / "DeveloperWaveGeometry.gd").read_text(encoding="utf-8")
    smoke = (GODOT / "tests" / "developer_room_smoke.gd").read_text(encoding="utf-8")
    require("const SPIRAL_MAX_TURNS := ResonatorGameplayRules.SPIRAL_LONG_MAX_TURNS" in geometry, "Long spiral must use the shared effect-radius gameplay rule")
    require("const SPIRAL_SHORT_TURNS := ResonatorGameplayRules.SPIRAL_SHORT_VISIBLE_TURNS" in geometry, "Short spiral must use the shared one-and-a-half-turn gameplay rule")
    require("const SPIRAL_TURN_SPACING := ResonanceCatalog.GAME_CASCADE_SPACING" in geometry, "Spiral turn spacing must equal circle cascade spacing")
    require("const SPIRAL_PITCH := SPIRAL_TURN_SPACING / TAU" in geometry, "Archimedean pitch must derive from the required turn spacing")
    require("const SPIRAL_POINT_CROSSINGS_PER_SOURCE_PER_CASCADE := 1.0" in geometry, "Each spiral source must cross a fixed point once per cascade")
    require("const SPIRAL_OMEGA := TAU * SPIRAL_POINT_CROSSINGS_PER_SOURCE_PER_CASCADE / ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL" in geometry, "Spiral animation speed must derive from the shared circle cascade period")
    require("const SPIRAL_GROW_TIME := TAU * SPIRAL_MAX_TURNS / SPIRAL_OMEGA" in geometry, "Long spiral growth time must follow its synchronized angular speed")
    require("head = minf(live_head, TAU * SPIRAL_MAX_TURNS)" in geometry, "Long spiral head must stop exactly at the displayed effect boundary")
    require("tail = maxf(0.0, head - TAU * SPIRAL_SHORT_TURNS)" in geometry, "Short spiral must use a sliding 3 pi window")
    require("tail_at_stop + SPIRAL_OMEGA * (age - stop_age)" in geometry, "Stopped short spiral must erase its remaining tail")
    require("phase_head = head + (tail - tail_at_stop)" in geometry, "Drain rotation must switch continuously from head compensation to tail compensation")
    require('var chirality := float(wave.get("spiral_chirality", -1.0 if mode in ["long", "long_drain"] else 1.0))' in geometry, "Direct long spirals must mirror the Y-up reference while promoted spirals retain their launch chirality")
    require('rotation := float(wave["angle"]) - chirality * phase_head' in geometry, "Base spring rotation must compensate head parameter motion")
    require("var radius := SPIRAL_PITCH * theta" in geometry, "Short spiral radius must use absolute theta")
    require('if _has_long_spiral(int(source["source_id"]))' in runtime and "continue" in runtime, "Held cascade must keep exactly one persistent long spiral per source")
    require('if _promote_latest_short_spiral(int(source["source_id"]))' in runtime, "A held green launch must promote its visible short spiral in place")
    require('spiral_mode = "long"' in runtime and 'persistent = true' in runtime, "The first green cascade beat must create its persistent long spiral")
    require('wave.get("spiral_mode", "") == "long"' in runtime, "Persistent long spiral must be tracked per resonator")
    require('wave["spiral_mode"] = "long_drain"' in runtime and 'wave["spiral_release_head"] = release_head' in runtime, "Releasing a long spiral must start its tail-drain phase")
    require('elif mode == "long_drain":' in geometry and 'phase_head = float(wave["spiral_release_phase"]) + tail' in geometry, "Long-spiral drainage must move the tail straight while the figure rotates")
    require("short spiral window remains exactly 1.5 turns" in smoke, "Developer smoke test must cover short spiral length")
    require("short spiral tail detaches from the center" in smoke, "Developer smoke test must cover the absolute-theta tail")
    require("two consecutive short-spiral sections pass the same screen point exactly one T apart" in smoke, "Developer smoke test must lock the fixed-point passage cadence")
    require("adjacent short-spiral turns stay exactly d apart" in smoke, "Developer smoke test must lock the short-spiral turn spacing")
    require("short spiral head moves straight by exactly d during one T" in smoke, "Developer smoke test must lock the straight d-per-T head motion")
    require("short green spiral tail moves on one straight ray during drainage" in smoke, "Developer smoke test must lock straight tail motion in phase two")
    require("short green spiral rotates around the boundary during its drain phase" in smoke, "Developer smoke test must lock phase-two rotation")
    require("long spiral grows strictly to the displayed effect boundary" in smoke, "Developer smoke test must cover the exact long-spiral growth cap")
    require("short-to-long promotion preserves id, age, chirality and exact visible geometry" in smoke, "Developer smoke test must cover the invisible short-to-long transition")
    require("releasing green RMB starts the long spiral's tail-drain phase instead of deleting it" in smoke, "Developer smoke test must cover long-spiral release")
    require("released long spiral tail moves on one straight ray" in smoke, "Developer smoke test must cover straight long-spiral tail motion")
    require("released long spiral tail advances straight at d per T" in smoke, "Developer smoke test must cover long-spiral tail speed")
    require("long spiral uses the accepted counter-clockwise outward winding" in smoke, "Developer smoke test must lock the long-spiral winding direction")
    require("grown long spiral rotates clockwise at exactly one turn per T" in smoke, "Developer smoke test must lock the long-spiral rotation direction and rate")
    require("each spiral crosses a fixed point once per circle cascade period" in smoke, "Developer smoke test must cover per-source spiral-to-circle frequency synchronization")
    require("two green resonators produce two fixed-point crossings per cascade period" in smoke, "Developer smoke test must cover the requested two crossings for a resonator pair")
    require("spiral turn spacing derives from its own radial head speed" in smoke, "Developer smoke test must cover type-specific spiral spacing")
    require("spiral pitch and angular speed reproduce its radial head speed" in smoke, "Developer smoke test must cover type-specific spiral radial motion")
    require("held green RMB lets long-spiral rotation imitate later cascade beats" in smoke, "Developer smoke test must cover the special held green cascade protocol")
    require("each straight resonator emits one line per cascade step" in smoke, "Developer smoke test must cover both straight resonator colors")
    require("straight cascade fronts use the shared circle spacing" in smoke, "Developer smoke test must cover straight-wave cascade spacing")


def main() -> int:
    checks = (verify_catalog, verify_bundle, verify_project, verify_developer_presets, verify_refactored_architecture, verify_spiral_modes, verify_v6_3_foundation, verify_gameplay_entity_split)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle-only", action="store_true", help="Verify the accepted resonance sources independently of the 6.0 scene layout.")
    if parser.parse_args().bundle_only:
        checks = (verify_bundle,)
    try:
        for check in checks:
            check()
    except (AssertionError, KeyError, ValueError, OSError) as error:
        print(f"verify_v6_static: FAIL: {error}", file=sys.stderr)
        return 1
    print("verify_v6_static: PASS (bundle only)" if checks == (verify_bundle,) else "verify_v6_static: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
