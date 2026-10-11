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
	var events := InputMap.action_get_events(action)
	return texture_for_event(events[0]) if not events.is_empty() else null


static func texture_for_event(event: InputEvent) -> Texture2D:
	# A plain key/mouse icon cannot represent a chord.
	if event is InputEventWithModifiers and (event.ctrl_pressed or event.alt_pressed or event.shift_pressed or event.meta_pressed):
		return null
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


static func prompt_lines(text: String, width: float, font_size: int) -> Array[String]:
	if text == "+": return ["+"]
	var lines: Array[String] = []
	var line := ""
	var parts := text.split("+")
	for i in range(parts.size()):
		var candidate := parts[i] if line.is_empty() else line + "+" + parts[i]
		var measured := candidate + ("+" if i < parts.size() - 1 else "")
		if not line.is_empty() and ThemeDB.fallback_font.get_string_size(measured, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			lines.append(line + "+")
			line = parts[i]
		else:
			line = candidate
	if not line.is_empty(): lines.append(line)
	return lines
