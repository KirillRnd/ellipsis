class_name Adventure
extends Node2D

signal interaction_requested(interaction_id: StringName)
signal presentation_finished

const VIEW_RECT := Rect2(Vector2.ZERO, Vector2(1280, 720))
const INTERLUDE_OVERLAY_SCENE := preload("res://scenes/InterludeOverlay.tscn")

@onready var _background: TextureRect = $Background
@onready var _layered_sprites: Node2D = $LayeredSprites

var _interlude_overlay: InterludeOverlay
var _interactive_sprites: Array[Dictionary] = []


func _ready() -> void:
	_interlude_overlay = INTERLUDE_OVERLAY_SCENE.instantiate()
	_interlude_overlay.finished.connect(presentation_finished.emit)
	add_child(_interlude_overlay)


func set_background(texture: Texture2D) -> void:
	_background.texture = texture


func clear_scene() -> void:
	for child in _layered_sprites.get_children():
		child.queue_free()
	_interactive_sprites.clear()
	_background.texture = null


func add_layered_sprite(
	texture: Texture2D,
	position: Vector2,
	z_layer: int = 0,
	interaction_id: StringName = &"",
	centered: bool = true,
) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = position
	sprite.centered = centered
	sprite.z_index = z_layer
	_layered_sprites.add_child(sprite)
	if not String(interaction_id).is_empty():
		_interactive_sprites.append({"sprite": sprite, "interaction_id": interaction_id})
	return sprite


func show_presentation(config: Dictionary, language: String) -> void:
	visible = true
	_interlude_overlay.show_interlude(config, language)


func set_language(language: String) -> void:
	if is_instance_valid(_interlude_overlay):
		_interlude_overlay.set_language(language)


func presentation_overlay() -> InterludeOverlay:
	return _interlude_overlay


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var pointer := get_global_mouse_position()
	for index in range(_interactive_sprites.size() - 1, -1, -1):
		var entry: Dictionary = _interactive_sprites[index]
		var sprite: Sprite2D = entry["sprite"]
		if not is_instance_valid(sprite) or not sprite.visible or sprite.texture == null:
			continue
		var local_pointer := sprite.to_local(pointer)
		var texture_size := sprite.texture.get_size()
		var rect := Rect2(-texture_size * 0.5 if sprite.centered else Vector2.ZERO, texture_size)
		if rect.has_point(local_pointer):
			interaction_requested.emit(entry["interaction_id"])
			get_viewport().set_input_as_handled()
			return
