class_name OldSluiceCatalog
extends RefCounted


static func get_dungeon_sequence(dungeon_id: String) -> Array[String]:
	match dungeon_id:
		"old_sluice":
			return [
				"old_sluice_room_01_red_route",
				"old_sluice_room_02_blue_safe_route",
				"old_sluice_room_03_one_resonator",
				"old_sluice_room_04_blue_violet_resonance",
				"old_sluice_room_05_two_resonators",
				"old_sluice_room_06_crossbar",
				"old_sluice_room_07_red_pair",
				"old_sluice_room_08_rahn",
			]
		_:
			push_error("Unknown dungeon id: %s" % dungeon_id)
			return ["old_sluice_room_01_red_route"]


static func get_encounter(encounter_id: String) -> Dictionary:
	match encounter_id:
		"old_sluice_room_01_red_route", "old_sluice_room_01_red_reading":
			return _old_sluice_room_01_red_route()
		"old_sluice_room_02_blue_safe_route", "old_sluice_room_02_blue_gap":
			return _old_sluice_room_02_blue_safe_route()
		"old_sluice_room_03_one_resonator", "old_sluice_room_03_make_gap", "old_sluice_room_02_violet_cut":
			return _old_sluice_room_03_one_resonator()
		"old_sluice_room_04_blue_violet_resonance", "old_sluice_room_04_wave_dash", "old_sluice_room_03_dash_gate":
			return _old_sluice_room_04_blue_violet_resonance()
		"old_sluice_room_05_two_resonators", "old_sluice_room_05_active_emitter":
			return _old_sluice_room_05_two_resonators()
		"old_sluice_room_06_crossbar", "old_sluice_room_06_blue_resonance", "old_sluice_room_04_blue_gap":
			return _old_sluice_room_06_crossbar()
		"old_sluice_room_07_red_pair", "old_sluice_room_07_resonator", "old_sluice_room_05_resonator_geometry":
			return _old_sluice_room_07_red_pair()
		"old_sluice_room_08_rahn":
			return _old_sluice_room_08_rahn()
		"mvp_combat_test":
			return _mvp_combat_test()
		_:
			push_error("Unknown encounter id: %s" % encounter_id)
			return _old_sluice_room_01_red_route()


static func _base_room(id: String, title) -> Dictionary:
	return {
		"id": id,
		"title": title,
		"objective": "defeat_emitters",
		"duration_beats": 120.0,
		"arena_background": "red_fault",
		"kills_to_win": 1,
		"next_source_delay_beats": 3.0,
		"player_position": Vector2(640, 570),
		"dash_enabled": true,
		"crossbar_enabled": false,
		"resonator_enabled": false,
		"resonator_limit": 1,
		"resonator_place_range": 190.0,
		"exit": {
			"side": "top",
			"door_rect": SceneUiContract.ARENA_TOP_EXIT_DOOR_RECT,
			"trigger_rect": SceneUiContract.ARENA_TOP_EXIT_TRIGGER_RECT,
		},
		"blue_beacon": {},
		"boss": {},
		"emitters": [],
	}


static func _old_sluice_room_01_red_route() -> Dictionary:
	var room := _base_room("old_sluice_room_01_red_route", {
		"en": "Red Route",
		"ru": "Красный маршрут",
	})
	room["ui_id"] = "5.1"
	room["objective"] = "reach_exit"
	room["duration_beats"] = 120.0
	room["pickups"] = [{
		"name": "CronEdgeAmplifier",
		"kind": "edge_amplifier",
		"instance_id": &"cron-edge-power-001",
		"definition_id": &"edge_power_boost",
		"position": Vector2(735, 515),
	}]
	room["emitters"] = [
		{
			"name": "RedRouteLeft",
			"position": Vector2(360, 205),
			"wave_kind": "red",
			"period_beats": 6.0,
			"first_beat": 0.5,
			"active_beat": 0.0,
			"damage_mode": "none",
		},
		{
			"name": "RedRouteMid",
			"position": Vector2(640, 370),
			"wave_kind": "red",
			"period_beats": 6.0,
			"first_beat": 2.5,
			"active_beat": 0.0,
			"damage_mode": "none",
		},
		{
			"name": "RedRouteRight",
			"position": Vector2(920, 205),
			"wave_kind": "red",
			"period_beats": 6.0,
			"first_beat": 4.5,
			"active_beat": 0.0,
			"damage_mode": "none",
		},
	]
	return room


static func _old_sluice_room_02_blue_safe_route() -> Dictionary:
	var room := _base_room("old_sluice_room_02_blue_safe_route", {
		"en": "Blue Safe Route",
		"ru": "Синий маршрут",
	})
	room["ui_id"] = "5.2"
	room["objective"] = "reach_exit"
	room["arena_background"] = "blue_guides"
	room["duration_beats"] = 128.0
	room["blue_beacon"] = {
		"name": "BlueBeacon",
		"position": Vector2(480, 330),
		"period_beats": 5.0,
		"first_beat": 0.0,
	}
	room["emitters"] = [
		{
			"name": "RedEmitterA",
			"position": Vector2(800, 330),
			"wave_kind": "red",
			"period_beats": 5.0,
			"first_beat": 0.0,
			"active_beat": 0.0,
			"damage_mode": "none",
			"max_hit_points": 5,
		},
	]
	return room


static func _old_sluice_room_03_one_resonator() -> Dictionary:
	var room := _base_room("old_sluice_room_03_one_resonator", {
		"en": "One Resonator",
		"ru": "Один резонатор",
	})
	room["ui_id"] = "5.3"
	room["duration_beats"] = 136.0
	room["resonator_enabled"] = false
	room["resonator_limit"] = 1
	room["resonator_place_range"] = 260.0
	room["pickups"] = [{
		"name": "FirstResonatorPickup",
		"kind": "resonator",
		"position": Vector2(640, 500),
	}]
	room["emitters"] = [{
		"name": "RedResonatorTarget",
		"position": Vector2(640, 185),
		"wave_kind": "red",
		"visual_kind": "resonator_red",
		"period_beats": 4.0,
		"first_beat": 1.0,
		"active_beat": 0.0,
		"damage_mode": "direct",
		"max_hit_points": 4,
	}]
	return room


static func _old_sluice_room_04_blue_violet_resonance() -> Dictionary:
	var room := _base_room("old_sluice_room_04_blue_violet_resonance", {
		"en": "Blue/Violet Resonance",
		"ru": "Сине-фиолетовый Резонанс",
	})
	room["ui_id"] = "5.4"
	room["duration_beats"] = 145.0
	room["arena_background"] = "blue_guides"
	room["resonator_enabled"] = true
	room["resonator_limit"] = 1
	room["resonator_place_range"] = 280.0
	room["blue_beacon"] = {
		"name": "BlueBeacon",
		"position": Vector2(420, 340),
		"period_beats": 5.0,
		"first_beat": 0.0,
	}
	room["emitters"] = [{
		"name": "RedResonatorTarget",
		"position": Vector2(820, 340),
		"wave_kind": "red",
		"visual_kind": "resonator_red",
		"period_beats": 5.0,
		"first_beat": 0.0,
		"active_beat": 0.0,
		"damage_mode": "direct",
		"max_hit_points": 12,
	}]
	return room


static func _old_sluice_room_05_two_resonators() -> Dictionary:
	var room := _base_room("old_sluice_room_05_two_resonators", {
		"en": "Two Resonators",
		"ru": "Два резонатора",
	})
	room["ui_id"] = "5.5"
	room["duration_beats"] = 153.0
	room["resonator_enabled"] = true
	room["resonator_limit"] = 1
	room["resonator_place_range"] = 280.0
	room["pickups"] = [{
		"name": "SecondResonatorPickup",
		"kind": "resonator_capacity",
		"position": Vector2(640, 500),
	}]
	room["emitters"] = [{
		"name": "RedResonatorTarget",
		"position": Vector2(640, 185),
		"wave_kind": "red",
		"visual_kind": "resonator_red",
		"period_beats": 4.5,
		"first_beat": 1.0,
		"active_beat": 0.0,
		"damage_mode": "direct",
		"max_hit_points": 14,
	}]
	return room


static func _old_sluice_room_06_crossbar() -> Dictionary:
	var room := _base_room("old_sluice_room_06_crossbar", {
		"en": "Steel Crossbar",
		"ru": "Стальная Поперечина",
	})
	room["ui_id"] = "5.6"
	room["objective"] = "reach_exit"
	room["duration_beats"] = 136.0
	room["resonator_enabled"] = true
	room["resonator_limit"] = 2
	room["crossbar_enabled"] = false
	room["pickups"] = [{
		"name": "SteelCrossbarPickup",
		"kind": "steel_crossbar",
		"position": Vector2(640, 500),
	}]
	room["emitters"] = [{
		"name": "CrossbarPressure",
		"position": Vector2(640, 185),
		"wave_kind": "red",
		"visual_kind": "resonator_red",
		"period_beats": 3.0,
		"first_beat": 1.0,
		"active_beat": 0.0,
		"damage_mode": "none",
	}]
	return room


static func _old_sluice_room_07_red_pair() -> Dictionary:
	var room := _base_room("old_sluice_room_07_red_pair", {
		"en": "Red Pair",
		"ru": "Красная пара",
	})
	room["ui_id"] = "5.7"
	room["duration_beats"] = 153.0
	room["kills_to_win"] = 2
	room["resonator_enabled"] = true
	room["resonator_limit"] = 2
	room["crossbar_enabled"] = true
	room["resonator_place_range"] = 280.0
	room["emitters"] = [
		{
			"name": "RedResonatorLeft",
			"position": Vector2(480, 185),
			"wave_kind": "red",
			"visual_kind": "resonator_red",
			"period_beats": 4.0,
			"first_beat": 0.5,
			"active_beat": 0.0,
			"damage_mode": "direct",
			"max_hit_points": 10,
		},
		{
			"name": "RedResonatorRight",
			"position": Vector2(800, 185),
			"wave_kind": "red",
			"visual_kind": "resonator_red",
			"period_beats": 4.0,
			"first_beat": 2.5,
			"active_beat": 0.0,
			"damage_mode": "direct",
			"max_hit_points": 10,
		},
	]
	return room


static func _old_sluice_room_08_rahn() -> Dictionary:
	var room := _base_room("old_sluice_room_08_rahn", {
		"en": "Red Driver Rahn",
		"ru": "Красный Погонщик Рахн",
	})
	room["ui_id"] = "5.8"
	room["objective"] = "defeat_boss"
	room["duration_beats"] = 204.0
	room["resonator_enabled"] = true
	room["resonator_limit"] = 2
	room["crossbar_enabled"] = true
	room["resonator_place_range"] = 280.0
	room["boss"] = {
		"name": "RahnBoss",
		"position": Vector2(640, 190),
		"max_hit_points": 70,
		"move_steps_per_beat": 1.5,
		"volley_period_beats": 4.0,
		"reposition_period_beats": 12.0,
	}
	return room


static func _mvp_combat_test() -> Dictionary:
	var room := _base_room("mvp_combat_test", {
		"en": "MVP Combat Test",
		"ru": "MVP боевой тест",
	})
	room["duration_beats"] = 153.0
	room["arena_background"] = "gold_boss"
	room["kills_to_win"] = 3
	room["resonator_enabled"] = true
	room["resonator_limit"] = 2
	room["crossbar_enabled"] = true
	room["blue_beacon"] = {
		"name": "BlueBeacon",
		"position": Vector2(305, 515),
		"period_beats": 5.0,
		"first_beat": 0.0,
	}
	room["emitters"] = [
		{
			"name": "RedEmitterA",
			"position": Vector2(355, 170),
			"wave_kind": "red",
			"period_beats": 4.0,
			"first_beat": 0.5,
			"active_beat": 0.0,
		},
		{
			"name": "RedEmitterB",
			"position": Vector2(925, 170),
			"wave_kind": "red",
			"period_beats": 4.5,
			"first_beat": 1.0,
			"active_beat": 51.0,
		},
		{
			"name": "GoldEmitter",
			"position": Vector2(640, 150),
			"wave_kind": "gold",
			"period_beats": 5.0,
			"first_beat": 1.0,
			"active_beat": 102.0,
		},
	]
	return room
