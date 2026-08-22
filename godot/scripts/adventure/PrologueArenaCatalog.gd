class_name PrologueArenaCatalog
extends RefCounted

const BASE_PLAYER_SPAWN := Vector2(640.0, 560.0)

const PROFILES := {
	3: {
		"scene_id": "1.4",
		"background": "prologue_training",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(510.0, 470.0, 260.0, 150.0),
		"target": {"position": Vector2(640.0, 215.0), "hit_points": 8},
		"enemy_sources": [{
			"id": &"violet_north", "anchor": &"target", "position": Vector2(640.0, 215.0),
			"direction": Vector2.DOWN, "first_beat": 4.0, "period_beats": 8.0, "variant": &"tyrian", "hit_points": 8,
		}],
		"exit": {"mode": &"gate", "rect": SceneUiContract.ARENA_TOP_EXIT_DOOR_RECT, "trigger": SceneUiContract.ARENA_TOP_EXIT_TRIGGER_RECT},
		"objective": &"cyan_short_volley",
		"objective_text": "Поставьте Голубой, найдите просвет и поразите источник коротким залпом.",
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
				"direction": Vector2(-0.911922, 0.410365), "first_beat": 2.0, "period_beats": 6.0, "variant": &"tyrian", "hit_points": 9,
			},
			{
				"id": &"violet_west", "position": Vector2(345.0, 255.0),
				"direction": Vector2(0.911922, 0.410365), "first_beat": 5.0, "period_beats": 6.0, "variant": &"lissajous", "hit_points": 9,
			},
		],
		"exit": {"mode": &"gate", "rect": SceneUiContract.ARENA_TOP_EXIT_DOOR_RECT, "trigger": SceneUiContract.ARENA_TOP_EXIT_TRIGGER_RECT},
		"objective": &"zg_under_pressure",
		"objective_text": "Соберите Резонанс Зелёного и Голубого между двумя Фиолетовыми источниками.",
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
				"direction": Vector2.DOWN, "first_beat": 2.0, "period_beats": 5.5, "variant": &"tyrian", "hit_points": 12,
			},
			{
				"id": &"violet_west", "position": Vector2(280.0, 310.0),
				"direction": Vector2(0.970143, 0.242536), "first_beat": 3.5, "period_beats": 5.5, "variant": &"lissajous", "hit_points": 8,
			},
			{
				"id": &"violet_east", "position": Vector2(995.0, 310.0),
				"direction": Vector2(-0.970143, 0.242536), "first_beat": 5.0, "period_beats": 5.5, "variant": &"tyrian", "hit_points": 8,
			},
		],
		"exit": {"mode": &"gate", "rect": SceneUiContract.ARENA_TOP_EXIT_DOOR_RECT, "trigger": SceneUiContract.ARENA_TOP_EXIT_TRIGGER_RECT},
		"objective": &"full_trio_fifo",
		"objective_text": "Удержите полную тройку, направьте Жёлтый и выполните замену FIFO.",
		"required_directional_color": 4,
		"tutorial_id": &"prologue.arena.trio",
		"crossbar": true,
	},
	11: {
		"scene_id": "4.2",
		"background": "prologue_astarim_ship",
		"player_spawn": BASE_PLAYER_SPAWN,
		"safe_start_rect": Rect2(510.0, 500.0, 260.0, 120.0),
		"boss": {
			"position": Vector2(586.0, 300.0), "direction": Vector2.DOWN,
			"initial_phase_beats": [1.0, 2.0, 3.0, 3.5],
			"volley_period_beats": 4.0, "reposition_period_beats": 12.0,
			"move_steps_per_beat": 1.5,
			"movement_center": Vector2(586.0, 300.0), "movement_radius": Vector2(250.0, 100.0),
		},
		"enemy_sources": [],
		"exit": {"mode": &"boss_defeat", "transition_room": 12},
		"objective": &"defeat_astarim",
		"objective_text": "Выдержите полную тройку Астарима и завершите последний урок.",
		"tutorial_id": &"prologue.arena.astarim",
		"crossbar": true,
	},
}


static func profile(room_index: int) -> Dictionary:
	return (PROFILES.get(room_index, {}) as Dictionary).duplicate(true)
