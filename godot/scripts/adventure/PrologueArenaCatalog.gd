class_name PrologueArenaCatalog
extends RefCounted

const BASE_PLAYER_SPAWN := Vector2(640.0, 560.0)
const FABRIC_EXIT_RECT := Rect2(570.0, 84.0, 140.0, 85.4)
const FABRIC_EXIT_TRIGGER := Rect2(570.0, 143.4, 140.0, 26.0)

# Внутренние кромки настила на исходных рисунках 1280×720. У ворот
# верхний упор попадает на ткань даже при движении вдоль дальней стороны.
const WALKABLE_SURFACES := {
	"prologue_training": Rect2(118, 90, 1050, 539),
	"prologue_astarim_ship": Rect2(112, 78, 1055, 563),
}

const PROFILES := {
	3: {
		"scene_id": "1.4",
		"background": "prologue_training",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(510.0, 470.0, 260.0, 150.0),
		"target": {"position": Vector2(640.0, 215.0), "hit_points": 8},
		"enemy_sources": [{
			"id": &"violet_north", "anchor": &"target", "position": Vector2(640.0, 215.0),
			"direction": Vector2.DOWN, "first_beat": 4.0, "variant": &"tyrian", "hit_points": 8,
		}],
		"exit": {"mode": &"gate", "rect": FABRIC_EXIT_RECT, "trigger": FABRIC_EXIT_TRIGGER},
		"objective": &"cyan_short_volley",
		"objective_text": "Поставьте Голубой, найдите просвет и поразите источник коротким залпом.",
		"objective_text_en": "Place Cyan, find an opening and hit the source with a short volley.",
		"tutorial_id": &"prologue.arena.cyan",
		"crossbar": true,
	},
	6: {
		"scene_id": "2.3",
		"background": "prologue_training",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(500.0, 485.0, 280.0, 135.0),
		"target": {"position": Vector2(875.0, 245.0), "hit_points": 18},
		"enemy_sources": [
			{
				"id": &"violet_east", "anchor": &"target", "position": Vector2(875.0, 245.0),
				"direction": Vector2(-0.911922, 0.410365), "first_beat": 2.0, "variant": &"tyrian", "hit_points": 9,
			},
			{
				"id": &"violet_west", "position": Vector2(345.0, 255.0),
				"direction": Vector2(0.911922, 0.410365), "first_beat": 5.0, "variant": &"lissajous", "hit_points": 9,
			},
		],
		"exit": {"mode": &"gate", "rect": FABRIC_EXIT_RECT, "trigger": FABRIC_EXIT_TRIGGER},
		"objective": &"zg_under_pressure",
		"objective_text": "Создайте Резонанс Зелёного и Голубого и уничтожьте оба Фиолетовых источника.",
		"objective_text_en": "Create a Green and Cyan Resonance and destroy both Violet sources.",
		"tutorial_id": &"prologue.arena.zg",
		"crossbar": true,
	},
	9: {
		"scene_id": "3.3",
		"background": "prologue_training",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(510.0, 500.0, 260.0, 120.0),
		"target": {"position": Vector2(640.0, 175.0), "hit_points": 28},
		"enemy_sources": [
			{
				"id": &"violet_center", "anchor": &"target", "position": Vector2(640.0, 175.0),
				"direction": Vector2.DOWN, "first_beat": 2.0, "variant": &"tyrian", "hit_points": 12,
			},
			{
				"id": &"violet_west", "position": Vector2(280.0, 310.0),
				"direction": Vector2(0.970143, 0.242536), "first_beat": 3.0, "variant": &"lissajous", "hit_points": 8,
			},
			{
				"id": &"violet_east", "position": Vector2(995.0, 310.0),
				"direction": Vector2(-0.970143, 0.242536), "first_beat": 4.0, "variant": &"tyrian", "hit_points": 8,
			},
		],
		"exit": {"mode": &"gate", "rect": FABRIC_EXIT_RECT, "trigger": FABRIC_EXIT_TRIGGER},
		"objective": &"full_trio_fifo",
		"objective_text": "Удержите полную тройку и выполните замену FIFO.",
		"tutorial_id": &"prologue.arena.trio",
		"crossbar": true,
	},
	11: {
		"scene_id": "4.2",
		"background": "prologue_astarim_ship",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(510.0, 500.0, 260.0, 85.0),
		"geometry": {
			"arena_rect": Rect2(135.0, 90.0, 955.0, 540.0),
			"placement_margin": 66.0, "snap_origin": Vector2(80.0, 84.0),
			"draw_guides": false,
		},
		"boss": {
			"movement_bounds": Rect2(210.0, 160.0, 805.0, 385.0),
			"use_field_placement_bounds": true,
			"position": Vector2(586.0, 300.0), "direction": Vector2.DOWN,
			"initial_phase_beats": [3.0, 4.0, 5.0, 7.0],
			"reposition_period_beats": 16.0,
			"move_steps_per_beat": 1.5,
			"movement_center": Vector2(586.0, 300.0),
		},
		"enemy_sources": [],
		"exit": {"mode": &"boss_defeat", "transition_room": 12},
		"objective": &"defeat_astarim",
		"objective_text": "Победите Астарима: наносите ему урон, пока его шкала здоровья не опустеет.",
		"objective_text_en": "Defeat Astyrim: deal damage to him until his health bar is empty.",
		"tutorial_id": &"prologue.arena.astarim",
		"crossbar": true,
	},
}


static func configure_player(player: PlayerController, config: Dictionary) -> void:
	var surface: Rect2 = WALKABLE_SURFACES[config.background]
	player.set_walkable_surface(surface, PlayerController.ARENA_RECT)


static func profile(room_index: int) -> Dictionary:
	var result := (PROFILES.get(room_index, {}) as Dictionary).duplicate(true)
	if room_index == 9:
		var objective: Dictionary = PrologueFourRoomCatalog.trio_order_story()["trio"]["objective"]["text"]
		result["objective_text"] = objective["ru"]
		result["objective_text_en"] = objective["en"]
	return result
