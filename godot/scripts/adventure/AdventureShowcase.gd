class_name AdventureShowcase
extends Node2D

signal slice_completed(transition_id: StringName)

@onready var adventure: Adventure = $Adventure

@export_file("*.tscn") var exit_scene_path := "res://scenes/MainMenu.tscn"
@export var perform_scene_transition := true

var shared_world_state := AdventureWorldState.new()
var equipped_resonators: Array[ResonatorInstance] = []
var completed := false


func _ready() -> void:
	adventure.item_event.connect(_on_item_event)
	adventure.transition_requested.connect(_on_transition_requested)
	if equipped_resonators.is_empty():
		equipped_resonators = [
			ResonatorInstance.new(&"violet-a", 0, &"ring"),
			ResonatorInstance.new(&"violet-b", 0, &"fork"),
			ResonatorInstance.new(&"violet-c", 0, &"cage"),
		]
	load_showcase()


func load_showcase() -> void:
	adventure.configure_playable_scene(showcase_config(), equipped_resonators, shared_world_state)


func reload_showcase() -> void:
	adventure.leave_playable_scene()
	load_showcase()


func _on_item_event(event_id: StringName, _item_id: StringName, payload: Dictionary) -> void:
	if event_id != &"dialogue_requested":
		return
	var language := "ru"
	var settings := get_node_or_null("/root/Settings")
	if is_instance_valid(settings):
		language = settings.current_language
	adventure.show_playable_dialogue(payload.get("dialogue", {}), language)


func _on_transition_requested(transition_id: StringName) -> void:
	completed = true
	adventure.leave_playable_scene()
	slice_completed.emit(transition_id)
	if perform_scene_transition and not exit_scene_path.is_empty():
		get_tree().change_scene_to_file.call_deferred(exit_scene_path)


static func showcase_config() -> Dictionary:
	return {
		"id": &"adventure_vertical_slice",
		"ui_id": "DEV.A1",
		"title": "ПЛОЩАДКА У СТАРЫХ ВОРОТ · PLACEHOLDER 16:9",
		"horizon_y": 382.0,
		"intro_text": "ЛКМ — предмет · ПКМ — Резонатор · 1–3 — экземпляр · E — Ковырялка",
		"items": [
			{
				"id": &"npc_teacher",
				"label": "NPC",
				"kind": &"npc",
				"dialogue_actor_id": &"teacher",
				"rect": Rect2(135.0, 260.0, 105.0, 190.0),
				"z": 4,
				"inspect_text": "Учитель: волны здесь запускаются сами. Найди причинность.",
				"effects": {
					"inspect": {
						"event": &"dialogue_requested",
						"payload": {
							"dialogue": {
								"actors": [&"teacher"],
								"messages": [
									{
										"speaker": {"ru": "УЧИТЕЛЬ", "en": "TEACHER"},
										"text": {
											"ru": "Волны идут сами. Два Фиолетовых замкнут контур Ф/Ф.",
											"en": "The waves launch on their own. Two Violets will close the V/V circuit.",
										},
										"voice": &"violet",
									},
								],
							},
						},
					},
				},
			},
			{
				"id": &"observation_sign",
				"label": "ТАБЛИЧКА",
				"kind": &"sign",
				"rect": Rect2(290.0, 410.0, 150.0, 72.0),
				"z": 3,
				"inspect_text": "Надпись: два одинаковых Фиолетовых создают Ф/Ф.",
				"effects": {
					"inspect": {
						"event": &"clue_inspected",
						"discover_secrets": [&"violet_pair_clue"],
					},
				},
			},
			{
				"id": &"sealed_statue",
				"label": "СТАТУЯ",
				"kind": &"object",
				"rect": Rect2(335.0, 215.0, 120.0, 170.0),
				"z": 2,
				"inspect_text": "Монолитная статуя без подвижных частей.",
				"unavailable_text": "Нечего поддеть или сломать: статуя монолитна.",
			},
			{
				"id": &"resonance_lock",
				"label": "Ф/Ф ЗАМОК",
				"kind": &"mechanism",
				"rect": Rect2(590.0, 245.0, 120.0, 120.0),
				"z": 5,
				"inspect_text": "Замок ждёт распределённую геометрию Ф/Ф.",
				"required_resonance": &"ff",
				"resonance_text": "Ф/Ф замыкает контур. Дверь открыта.",
				"effects": {
					"resonance": {
						"event": &"mechanism_activated",
						"set_states": {&"exit_door": &"open", &"pry_barrier": &"moved"},
						"set_enabled": {&"pry_barrier": false},
						"acquire_items": [&"old_sluice_passage"],
					},
				},
			},
			{
				"id": &"pry_barrier",
				"label": "РЕШЁТКА",
				"kind": &"barrier",
				"rect": Rect2(796.0, 300.0, 125.0, 220.0),
				"z": 6,
				"inspect_text": "Решётка удерживает дверной привод.",
				"pry_action": &"move",
				"pry_text": "БАМ. Решётка сорвана, привод двери освобождён.",
				"effects": {
					"pry": {
						"event": &"barrier_bypassed",
						"set_states": {&"exit_door": &"open"},
						"set_enabled": {&"pry_barrier": false},
						"acquire_items": [&"old_sluice_passage"],
					},
				},
			},
			{
				"id": &"exit_door",
				"label": "ДВЕРЬ",
				"kind": &"door",
				"rect": Rect2(942.0, 215.0, 150.0, 310.0),
				"z": 2,
				"inspect_text": "Дверь заперта общим приводом.",
				"state_rects": {&"open": Rect2(962.0, 215.0, 130.0, 310.0)},
			},
		],
	}
