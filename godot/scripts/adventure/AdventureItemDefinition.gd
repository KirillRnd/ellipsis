class_name AdventureItemDefinition
extends RefCounted

var item_id: StringName
var label: String
var kind: StringName
var rect: Rect2
var z_layer: int
var initial_state: StringName
var inspect_text: String
var unavailable_text: String
var required_resonance: StringName
var required_wave_color: int
var resonance_text: String
var pry_action: StringName
var pry_text: String
var persistent: bool
var effects: Dictionary
var texture: Texture2D
var state_textures: Dictionary
var state_rects: Dictionary
var initially_enabled: bool
var initially_visible: bool
var health_bar: bool
var runtime_scene: PackedScene
var runtime_script: Script


static func from_dict(data: Dictionary) -> AdventureItemDefinition:
	var definition := AdventureItemDefinition.new()
	definition.item_id = StringName(data.get("id", ""))
	definition.label = String(data.get("label", definition.item_id))
	definition.kind = StringName(data.get("kind", "object"))
	definition.rect = data.get("rect", Rect2())
	definition.z_layer = int(data.get("z", 0))
	definition.initial_state = StringName(data.get("initial_state", "default"))
	definition.inspect_text = String(data.get("inspect_text", definition.label))
	definition.unavailable_text = String(data.get("unavailable_text", "Не могу это сделать."))
	definition.required_resonance = StringName(data.get("required_resonance", ""))
	definition.required_wave_color = int(data.get("required_wave_color", -1))
	definition.resonance_text = String(data.get("resonance_text", "Механизм отвечает на Резонанс."))
	definition.pry_action = StringName(data.get("pry_action", ""))
	definition.pry_text = String(data.get("pry_text", "Ковырялка сработала."))
	definition.persistent = bool(data.get("persistent", true))
	definition.effects = data.get("effects", {}).duplicate(true)
	definition.texture = data.get("texture") as Texture2D
	definition.state_textures = data.get("state_textures", {}).duplicate()
	definition.state_rects = data.get("state_rects", {}).duplicate()
	definition.initially_enabled = bool(data.get("enabled", true))
	definition.initially_visible = bool(data.get("visible", true))
	definition.health_bar = bool(data.get("health_bar", false))
	definition.runtime_scene = data.get("runtime_scene") as PackedScene
	definition.runtime_script = data.get("runtime_script") as Script
	assert(not definition.item_id.is_empty(), "Adventure items require stable IDs.")
	assert(definition.rect.has_area(), "Adventure items require a physical rectangle.")
	return definition
