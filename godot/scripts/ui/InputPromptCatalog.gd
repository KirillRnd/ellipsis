class_name InputPromptCatalog
extends RefCounted

const MOUSE_LEFT := preload("res://assets/ui/input_prompts/mouse_left.png")
const MOUSE_RIGHT := preload("res://assets/ui/input_prompts/mouse_right.png")
const KEY_W_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_w.png")
const KEY_A_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_a.png")
const KEY_S_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_s.png")
const KEY_D_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_d.png")
const KEY_E_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_e.png")
const KEY_SPACE_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_space.png")


static func texture_for_action(action: StringName) -> Texture2D:
	if not InputMap.has_action(action):
		return null
	for event in InputMap.action_get_events(action):
		var texture := texture_for_event(event)
		if texture != null:
			return texture
	return null


static func texture_for_event(event: InputEvent) -> Texture2D:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return MOUSE_LEFT
			MOUSE_BUTTON_RIGHT:
				return MOUSE_RIGHT
	elif event is InputEventKey:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		match key:
			KEY_W:
				return KEY_W_TEXTURE
			KEY_A:
				return KEY_A_TEXTURE
			KEY_S:
				return KEY_S_TEXTURE
			KEY_D:
				return KEY_D_TEXTURE
			KEY_E:
				return KEY_E_TEXTURE
			KEY_SPACE:
				return KEY_SPACE_TEXTURE
	return null
