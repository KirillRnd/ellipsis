class_name SceneUiContract
extends RefCounted

enum SceneType {
	MAIN_MENU,
	ADVENTURE,
	ARENA,
	DOCUMENT,
	DEVELOPER,
}

enum OverlayType {
	INTERLUDE,
	TUTORIAL,
	SETTINGS,
}

const VIEW_RECT := Rect2(0.0, 0.0, 1280.0, 720.0)
const TOP_UI_RECT := Rect2(0.0, 0.0, 1280.0, 80.0)
const PLAYFIELD_RECT := Rect2(16.0, 84.0, 1248.0, 568.0)
const GAMEPLAY_RECT := Rect2(16.0, 84.0, 1076.0, 568.0)
const ACTION_DOCK_RECT := Rect2(1108.0, 84.0, 156.0, 568.0)
const ACTION_QUEUE_RECT := Rect2(4.0, 12.0, 148.0, 140.0)
const ACTION_CROSSBAR_RECT := Rect2(32.0, 208.0, 92.0, 108.0)
const ACTION_VOLLEY_RECT := Rect2(32.0, 324.0, 92.0, 108.0)
const ACTION_PLACE_RECT := Rect2(32.0, 440.0, 92.0, 108.0)
const ADVENTURE_PLACEMENT_RECT := Rect2(70.0, 130.0, 1006.0, 520.0)
# The frame stays still even before the first tool or between a room and its detail.
const STAGE_RECT := Rect2(82.0, 84.0, 1008.0, 567.0)
const ARENA_RECT := STAGE_RECT
const DETAIL_BACK := Rect2(STAGE_RECT.position.x + STAGE_RECT.size.x / 2 - 80,
		STAGE_RECT.position.y + STAGE_RECT.size.y - 46, 160, 46)
const ACTOR_MOVEMENT_RECT := Rect2(110.0, 90.0, 952.0, 560.0)
const BOSS_MOVEMENT_RECT := Rect2(130.0, 110.0, 912.0, 500.0)
const ARENA_TOP_EXIT_DOOR_RECT := Rect2(600.0, 60.0, 80.0, 26.0)
const ARENA_TOP_EXIT_TRIGGER_RECT := Rect2(600.0, 90.0, 80.0, 38.0)
const DEVELOPER_PLAYFIELD_RECT := Rect2(252.0, 84.0, 840.0, 568.0)
const CONTEXT_RECT := Rect2(16.0, 662.0, 1248.0, 46.0)
const SCENE_ID_RECT := Rect2(16.0, 6.0, 544.0, 26.0)
const ADVENTURE_TITLE_RECT := Rect2(18, 19, 541, 42)
const PLAYER_LENS_RECT := Rect2(24, 42, 479, 24)
const DEVELOPER_SCENE_ID_RECT := Rect2(652.0, 18.0, 284.0, 42.0)
const PLAYER_HEALTH_RECT := Rect2(16.0, 38.0, 544.0, 32.0)
const BOSS_HEALTH_RECT := Rect2(580.0, 38.0, 340.0, 32.0)
const BLUEPRINT_BUTTON_RECT := Rect2(1038.0, 8.0, 84.0, 64.0)
const MAP_BUTTON_RECT := Rect2(948.0, 8.0, 84.0, 64.0)
const MENU_BUTTON_RECT := Rect2(1130.0, 16.0, 134.0, 46.0)
const BLUEPRINT_SHEET_RECT := Rect2(32.0, 84.0, 720.0, 568.0)
const DOCUMENT_INVENTORY_RECT := Rect2(770.0, 84.0, 430.0, 568.0)
const MAP_SHEET_RECT := Rect2(80.0, 24.0, 1120.0, 620.0)
const INTERLUDE_PANEL_RECT := Rect2(42.0, 505.0, 1196.0, 185.0)
const INTERLUDE_PORTRAIT_TOP_Y := TOP_UI_RECT.end.y + 2.0
const INTERLUDE_PORTRAIT_SIZE := Vector2(580.0, 610.0)
const DEVELOPER_PANEL_RECT := Rect2(12.0, 12.0, 226.0, 696.0)
const DEVELOPER_MODE_RECT := Rect2(260.0, 18.0, 186.0, 42.0)
const DEVELOPER_PRESET_RECT := Rect2(454.0, 18.0, 190.0, 42.0)
const DEVELOPER_DIAGNOSTIC_RECT := Rect2(260.0, 86.0, 600.0, 28.0)

const DEBUG_GUIDES_SETTING := "ellipsis/debug/show_scene_ui_guides"
const DEBUG_TOP_COLOR := Color(1.0, 0.18, 0.24, 0.90)
const DEBUG_CONTEXT_COLOR := Color(1.0, 0.70, 0.18, 0.85)
const DEBUG_ACTION_COLOR := Color(0.18, 0.78, 1.0, 0.80)
const DEBUG_PLAYFIELD_COLOR := Color(0.38, 1.0, 0.48, 0.70)

const PROFILES := {
	SceneType.MAIN_MENU: {
		"show_scene_id": true, "show_player_health": false,
		"show_context": false, "show_ability": false,
	},
	SceneType.ADVENTURE: {
		"show_scene_id": true, "show_player_health": false,
		"show_context": false, "show_ability": true,
	},
	SceneType.ARENA: {
		"show_scene_id": true, "show_player_health": true,
		"show_context": true, "show_ability": true,
	},
	SceneType.DOCUMENT: {
		"show_scene_id": true, "show_player_health": false,
		"show_context": true, "show_ability": false,
	},
	SceneType.DEVELOPER: {
		"show_scene_id": true, "show_player_health": false,
		"show_context": true, "show_ability": true,
	},
}


static func profile(scene_type: int) -> Dictionary:
	assert(PROFILES.has(scene_type), "Unknown scene UI type: %d" % scene_type)
	return PROFILES.get(scene_type, PROFILES[SceneType.MAIN_MENU])


static func show_debug_guides() -> bool:
	return OS.is_debug_build() and bool(ProjectSettings.get_setting(DEBUG_GUIDES_SETTING, false))


static func is_valid_scene_type(scene_type: int) -> bool:
	return PROFILES.has(scene_type)


static func type_name(scene_type: int) -> StringName:
	match scene_type:
		SceneType.ADVENTURE: return &"adventure"
		SceneType.ARENA: return &"arena"
		SceneType.DOCUMENT: return &"document"
		SceneType.DEVELOPER: return &"developer"
		_: return &"main_menu"


static func prologue_scene_id(room_index: int) -> String:
	var ids := [
		"1.1", "1.2", "1.3", "1.4",
		"2.1", "2.2", "2.3",
		"3.1", "3.2", "3.3",
		"4.1", "4.2", "4.3", "4.4",
	]
	return ids[clampi(room_index, 0, ids.size() - 1)]


## Fit a whole authored plate, including its nonzero origin, inside the HUD.
## Round to pixels to keep the edge of the material flush with the illustration.
static func fit_art(source: Rect2, bounds: Rect2) -> Transform2D:
	var ratio := bounds.size / source.size
	var extent := (source.size * minf(ratio.x, ratio.y)).round()
	var factor := extent / source.size
	var corner := (bounds.get_center() - extent * 0.5).round()
	return Transform2D(0.0, factor, 0.0, corner - source.position * factor)


static func prologue_scene_type(room_index: int) -> int:
	if room_index in [1, 4, 7, 12, 13]:
		return SceneType.DOCUMENT
	if room_index in [3, 6, 9, 11]:
		return SceneType.ARENA
	return SceneType.ADVENTURE
