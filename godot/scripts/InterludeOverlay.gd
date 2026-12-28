class_name InterludeOverlay
extends CanvasLayer

signal finished

const DEFAULT_CHARACTERS_PER_SECOND := 34.0
const DEFAULT_CHARACTERS_PER_SOUND := 2
const TYPEWRITER_SPEED_MULTIPLIER := 1.7
const DIALOGUE_LAYER := 50
const DOCUMENT_DIALOGUE_LAYER := 1500
const Surface := preload("res://scripts/ui/HudSurface.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const PORTRAIT_TOP_Y := SceneUiContract.INTERLUDE_PORTRAIT_TOP_Y
const PORTRAIT_SIZE := SceneUiContract.INTERLUDE_PORTRAIT_SIZE
const SPEAKER_VOICE_IDS := {
	"COLORLESS": &"colorless",
	"CRON": &"cron",
	"RAHN": &"rahn",
	"ASTYRIM": &"astarim",
	"АСТАРИМ": &"astarim",
	"TIU": &"tiu",
	"IRVEL": &"irvel",
	"GOLDEN KNIGHT": &"golden",
	"ORUM": &"orum",
	"VARN": &"varn",
	"UNDEAD": &"hollow_armor",
}
const VOICE_PROFILES := {
	&"colorless": {"event": &"dialogue.voice.colorless", "speed": 35.0, "step": 2},
	&"cron": {"event": &"dialogue.voice.cron", "speed": 31.0, "step": 2},
	&"rahn": {"event": &"dialogue.voice.rahn", "speed": 25.0, "step": 2},
	&"astarim": {"event": &"dialogue.voice.astarim", "speed": 28.0, "step": 3},
	&"violet": {"event": &"dialogue.voice.violet", "speed": 38.0, "step": 2},
	&"irvel": {"event": &"dialogue.voice.irvel", "speed": 32.0, "step": 3},
	&"tiu": {"event": &"dialogue.voice.tiu", "speed": 39.0, "step": 2},
	&"golden": {"event": &"dialogue.voice.golden", "speed": 24.0, "step": 3},
	&"orum": {"event": &"dialogue.voice.orum", "speed": 27.0, "step": 2},
	&"varn": {"event": &"dialogue.voice.varn", "speed": 30.0, "step": 2},
	&"hollow_armor": {"event": &"dialogue.voice.hollow_armor", "speed": 21.0, "step": 3},
}
const PUNCTUATION_PAUSES := {
	",": 0.055,
	";": 0.075,
	":": 0.075,
	".": 0.13,
	"!": 0.14,
	"?": 0.14,
	"…": 0.18,
	"—": 0.08,
	"–": 0.08,
}

var _background: TextureRect
var _left: TextureRect
var _right: TextureRect
var _speaker: Label
var _notice: Label
var _dialogue: Label
var _surface: Control
var _input_rect: Rect2
var _in_field := false
var _observation := false
var _shade: ColorRect
var _counter: Label
var _panel: Panel
var _answers: Array[Label] = []
var _answer_count := 0
var _messages: Array = []
var _message_index := 0
var _language := "ru"
var _active := false
var _full_dialogue_text := ""
var _revealed_characters := 0
var _reveal_accumulator := 0.0
var _punctuation_pause_remaining := 0.0
var _typing_active := false
var _characters_per_second := DEFAULT_CHARACTERS_PER_SECOND
var _characters_per_sound := DEFAULT_CHARACTERS_PER_SOUND
var _characters_until_sound := 0
var _voice_event: StringName = &"dialogue.voice.colorless"
var _audio: AudioRuntime
var _over_document := false
var _portrait_voices: Array = []


func _ready() -> void:
	layer = DIALOGUE_LAYER
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	_build_ui()
	visible = false


func _exit_tree() -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if _active and not _observation and scene_ui != null:
		scene_ui.set_interlude(false)


func _process(delta: float) -> void:
	if not _active or not _typing_active:
		return
	if _punctuation_pause_remaining > 0.0:
		_punctuation_pause_remaining = maxf(0.0, _punctuation_pause_remaining - delta)
		return
	_reveal_accumulator += delta
	var character_interval := 1.0 / maxf(1.0, _characters_per_second)
	while _typing_active and _reveal_accumulator >= character_interval:
		_reveal_accumulator -= character_interval
		_reveal_next_character()
		if _punctuation_pause_remaining > 0.0:
			break


func show_interlude(config: Dictionary, language: String) -> void:
	_language = language
	_observation = config.get("observation", false)
	_shade.visible = not _observation
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE if _observation else Control.MOUSE_FILTER_STOP
	if _observation: set_process_input(false)
	_messages = config.get("messages", [])
	_message_index = clampi(int(config.get("start_index", 0)), 0, maxi(0, _messages.size() - 1))
	_notice.text = _localize(config.get("notice", ""))
	_notice.visible = not _notice.text.is_empty()
	var background_path := String(config.get("background", ""))
	_background.texture = load(background_path) if not background_path.is_empty() else null
	_set_portrait(_left, config.get("left", ""))
	_set_portrait(_right, config.get("right", ""))
	_portrait_voices = config.get("portrait_voices", [])
	_left.modulate = Color.WHITE
	_left.flip_h = config.get("left_flip_h", false)
	_right.modulate = Color.WHITE
	_left.position = Vector2(20, PORTRAIT_TOP_Y)
	_left.size = Vector2(580,610)
	_right.position = Vector2(710, 12) if config.get("right_is_item", false) else Vector2(680, PORTRAIT_TOP_Y)
	_right.size = Vector2(500, 560) if config.get("right_is_item", false) else Vector2(580, 610)
	var crop := float(config.get("portrait_crop_fraction", 1.0))
	if crop < 1.0:
		for portrait in [_left, _right]:
			if portrait.texture != null: portrait.texture = crop_portrait(portrait.texture, crop)
		_left.position = Vector2(79,130)
		_right.position = Vector2(739,130)
		_left.size = Vector2(462,440)
		_right.size = Vector2(462,440)
	_active = not _messages.is_empty()
	visible = _active
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	_in_field = config.get("in_field", false)
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if _in_field else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var rect := SceneUiContract.VIEW_RECT
	if _in_field:
		var frame := get_tree().get_first_node_in_group(Surface.FRAME_GROUP) as Surface
		rect = frame.window if frame != null else SceneUiContract.STAGE_RECT
	# An inset moves the artwork above controls, but the line still owns the full field.
	_input_rect = rect
	if _in_field:
		rect.size.y -= float(config.get("bottom_inset", 0.0))
		var side := rect.size.x * 0.5 - 32
		for portrait in [_left, _right]:
			portrait.size.x = minf(portrait.size.x, side)
			portrait.size.y = minf(portrait.size.y, rect.size.y - 24)
		_left.position = Vector2(32, 24)
		_right.position = Vector2(rect.size.x - _right.size.x - 32, 24)
	_surface.position = rect.position
	_surface.size = rect.size
	_notice.size.x = minf(700, rect.size.x - _notice.position.x - 26)
	if scene_ui != null and not _observation:
		scene_ui.set_interlude(_active, _in_field)
	if _active:
		_show_message()
	else:
		finished.emit()


# A one-line aside uses the same portrait, material, typewriter and phonemes.
# Its owner keeps running the puzzle and owns dismissal, even with a bag open.
func observe(text: String, language: String, bottom: float) -> void:
	show_interlude({
		"observation": true, "in_field": true, "bottom_inset": bottom,
		"left": InterludeCatalog.COLORLESS, "portrait_crop_fraction": .64,
		"messages": [{"text":text, "speaker":{"ru":"Бесцветный","en":"Colorless"},
			"voice":"colorless","characters_per_second":38.0}]
	},language)
	_counter.hide()
	_left.size = Vector2(214,221)
	_left.position = Vector2(12,_surface.size.y-_left.size.y)
	_speaker.size.x = 310
	_speaker.add_theme_font_size_override("font_size",19)
	var width := minf(670.0, _surface.size.x - 225)
	var text_width := width - 48
	MenuSkin.Type.fit(_dialogue, Vector2(text_width, 90), 19, 15)
	var lines := _dialogue.get_line_count()
	var text_height := lines * _dialogue.get_line_height() + (lines - 1) * _dialogue.get_theme_constant("line_spacing")
	var height := maxf(105, text_height + 78)
	_panel.size = Vector2(width,height)
	_panel.position = Vector2(183,_surface.size.y-height-9)
	_dialogue.position = Vector2(24,53)
	_dialogue.size = Vector2(text_width,height-65)
	_surface.modulate.a = 1.0

func advance() -> void:
	if not _active:
		return
	if _typing_active:
		_finish_typing()
		return
	_message_index += 1
	if _message_index >= _messages.size():
		finish()
		return
	_show_message()


func finish() -> void:
	if not _active: return
	_finish_typing()
	_active = false
	visible = false
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null and not _observation:
		scene_ui.set_interlude(false)
	finished.emit()


static func crop_portrait(source: Texture2D, fraction: float) -> AtlasTexture:
	# Область персонажа может уже быть частью общего листа.
	var cropped := AtlasTexture.new()
	if source is AtlasTexture:
		cropped.atlas = source.atlas
		var region: Rect2 = source.region
		region.size.y *= fraction
		cropped.region = region
	else:
		cropped.atlas = source
		cropped.region = Rect2(Vector2.ZERO, Vector2(source.get_width(), source.get_height() * fraction))
	return cropped


func is_active() -> bool:
	return _active


func is_typing() -> bool:
	return _typing_active


func set_language(language: String) -> void:
	_language = language
	if _active:
		_show_message()


func contains_pointer(point: Vector2) -> bool:
	return _input_rect.has_point(point)


func set_over_document(enabled: bool) -> void:
	# Only the instructions on the open Blueprint must run in a paused tree.
	_over_document = enabled
	layer = DOCUMENT_DIALOGUE_LAYER if enabled else DIALOGUE_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS if enabled else Node.PROCESS_MODE_PAUSABLE


func _input(event: InputEvent) -> void:
	if _in_field and event is InputEventMouse and not contains_pointer(transform.affine_inverse() * event.position):
		return
	if not _active:
		return
	var settings := get_node_or_null("/root/Settings")
	if is_instance_valid(settings) and (
		settings.is_menu_button_pointer_event(event) or (settings.is_open() and not _over_document)
	):
		return
	var advance_requested: bool = (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
	)
	advance_requested = advance_requested or (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode in [KEY_ENTER, KEY_SPACE]
	)
	if advance_requested:
		get_viewport().set_input_as_handled()
		advance()


func _show_message() -> void:
	var message: Dictionary = _messages[_message_index]
	_right.flip_h = message.get("right_flip_h", false)
	if message.has("right_portrait"):
		_set_portrait(_right, message.right_portrait)
		_portrait_voices = message.portrait_voices
	_speaker.text = _localize(message.get("speaker", ""))
	_full_dialogue_text = _localize(message.get("text", ""))
	_dialogue.text = _full_dialogue_text
	_dialogue.visible_characters = 0
	_revealed_characters = 0
	_reveal_accumulator = 0.0
	_punctuation_pause_remaining = 0.0
	_typing_active = not _full_dialogue_text.is_empty()
	_configure_voice(message)
	if _portrait_voices.size() == 2:
		_left.modulate = Color.WHITE if String(message.get("voice", "")) == String(_portrait_voices[0]) else Color(0.55,0.55,0.55,1.0)
		_right.modulate = Color.WHITE if String(message.get("voice", "")) == String(_portrait_voices[1]) else Color(0.55,0.55,0.55,1.0)
	var astarim := String(message.get("voice", "")) == "astarim" or _resolve_speaker_voice(message.get("speaker", "")) == &"astarim"
	_speaker.add_theme_color_override("font_color", Color("d8b8fb") if astarim else MenuSkin.GOLD)
	_counter.text = "%d / %d" % [_message_index + 1, _messages.size()]
	_set_answers(message.get("answers", []), int(message.get("selected", 0)))


# Ветвление остаётся у сценария. Ответы занимают ту же панель и тот же
# шрифт, что и обычная реплика. Без ответов геометрия пролога неизменна.
func _set_answers(values: Array, selected: int) -> void:
	_answer_count = values.size()
	_counter.visible = values.is_empty()
	var extra := maxi(0, _answer_count - 3) * 31
	var rect := SceneUiContract.INTERLUDE_PANEL_RECT
	if _in_field:
		rect.position = Vector2(12, _surface.size.y - rect.size.y - 10)
		rect.size.x = _surface.size.x - 24
	_panel.position = rect.position - Vector2(0, extra)
	_panel.size = rect.size + Vector2(0, extra)
	_dialogue.visible = values.is_empty()
	if _dialogue.visible:
		MenuSkin.Type.fit(_dialogue, Vector2(rect.size.x - 56, 87), 21, 16)
	_counter.position = Vector2(rect.size.x - _counter.size.x - 28, 145 + extra)
	while _answers.size() < _answer_count:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(23, 51 + 31 * _answers.size())
		label.size = Vector2(1144, 30)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 20)
		_panel.add_child(label)
		_answers.append(label)
	for i in _answers.size():
		_answers[i].size.x = rect.size.x - 46
		_answers[i].visible = i < _answer_count
		if i < _answer_count: _answers[i].text = "%d.  %s" % [i + 1, values[i]]
	if _answer_count:
		highlight_answer(selected)


func highlight_answer(index: int) -> void:
	for i in _answer_count:
		var active := i == index
		var well := MenuSkin.inset(Color("52381f"), MenuSkin.EDGE) if active else MenuSkin.inset(Color.TRANSPARENT, Color.TRANSPARENT)
		well.content_margin_left = 9
		_answers[i].add_theme_stylebox_override("normal", well)
		_answers[i].add_theme_color_override("font_color", Color("fff1c8") if active else MenuSkin.PAPER)


func answer_rect(index: int) -> Rect2:
	if index < 0 or index >= _answer_count: return Rect2()
	return _answers[index].get_global_rect()


func _configure_voice(message: Dictionary) -> void:
	var voice_id := StringName(str(message.get("voice", "")))
	if voice_id.is_empty():
		voice_id = _resolve_speaker_voice(message.get("speaker", ""))
	var profile: Dictionary = VOICE_PROFILES.get(voice_id, VOICE_PROFILES[&"colorless"])
	_voice_event = &"" if message.get("silent", false) else profile.get("event", &"dialogue.voice.colorless")
	_characters_per_second = maxf(
		1.0,
		float(message.get("characters_per_second", profile.get("speed", DEFAULT_CHARACTERS_PER_SECOND)))
		* TYPEWRITER_SPEED_MULTIPLIER
	)
	_characters_per_sound = maxi(
		1,
		int(message.get("characters_per_sound", profile.get("step", DEFAULT_CHARACTERS_PER_SOUND)))
	)
	_characters_until_sound = 0


func _resolve_speaker_voice(speaker_value) -> StringName:
	var canonical_name := ""
	if typeof(speaker_value) == TYPE_DICTIONARY:
		var localized_names: Dictionary = speaker_value
		canonical_name = str(localized_names.get("en", ""))
	else:
		canonical_name = str(speaker_value)
	return SPEAKER_VOICE_IDS.get(canonical_name.strip_edges().to_upper(), &"colorless")


func _reveal_next_character() -> void:
	if _revealed_characters >= _full_dialogue_text.length():
		_finish_typing()
		return
	var character := _full_dialogue_text.substr(_revealed_characters, 1)
	_revealed_characters += 1
	_dialogue.visible_characters = _revealed_characters
	if PUNCTUATION_PAUSES.has(character):
		_punctuation_pause_remaining = (
			float(PUNCTUATION_PAUSES[character]) / TYPEWRITER_SPEED_MULTIPLIER
		)
		_characters_until_sound = 0
	elif not character.strip_edges().is_empty():
		if _characters_until_sound <= 0:
			_play_voice_phoneme()
			_characters_until_sound = _characters_per_sound - 1
		else:
			_characters_until_sound -= 1
	if _revealed_characters >= _full_dialogue_text.length():
		_finish_typing()


func _play_voice_phoneme() -> void:
	if _voice_event.is_empty(): return
	if not is_instance_valid(_audio):
		_audio = get_node_or_null("/root/Audio") as AudioRuntime
	if _audio != null:
		_audio.play_global(_voice_event)


func _finish_typing() -> void:
	_typing_active = false
	_punctuation_pause_remaining = 0.0
	_reveal_accumulator = 0.0
	_revealed_characters = _full_dialogue_text.length()
	if is_instance_valid(_dialogue):
		_dialogue.visible_characters = -1


func _localize(value) -> String:
	if typeof(value) == TYPE_DICTIONARY:
		var localized: Dictionary = value
		return str(localized.get(_language, localized.get("en", "")))
	return str(value)


func _set_portrait(target: TextureRect, source) -> void:
	if source is Texture2D or source == null:
		target.texture = source
	else:
		target.texture = load(source) if not source.is_empty() else null
	target.visible = target.texture != null


func _build_ui() -> void:
	var root := Control.new()
	_surface = root
	root.theme = MenuSkin.Type.theme()
	root.size = SceneUiContract.VIEW_RECT.size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.clip_contents = true
	add_child(root)

	_background = TextureRect.new()
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_background)

	var shade := ColorRect.new()
	_shade = shade
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.025, 0.035, 0.16)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	_notice = Label.new()
	_notice.position = Vector2(420, 78)
	_notice.size = Vector2(700, 26)
	_notice.add_theme_font_size_override("font_size", 17)
	_notice.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70))
	_notice.add_theme_color_override("font_outline_color", Color(0.025, 0.02, 0.015, 0.95))
	_notice.add_theme_constant_override("outline_size", 3)
	root.add_child(_notice)

	_left = _make_portrait(Vector2(20, PORTRAIT_TOP_Y), PORTRAIT_SIZE)
	root.add_child(_left)
	_right = _make_portrait(Vector2(680, PORTRAIT_TOP_Y), PORTRAIT_SIZE)
	root.add_child(_right)

	var panel := Panel.new()
	_panel = panel
	panel.position = SceneUiContract.INTERLUDE_PANEL_RECT.position
	panel.size = SceneUiContract.INTERLUDE_PANEL_RECT.size
	MenuSkin.mount(panel, 10, 47)
	root.add_child(panel)

	_speaker = Label.new()
	_speaker.position = Vector2(28, 15)
	_speaker.size = Vector2(760, 30)
	_speaker.add_theme_font_size_override("font_size", 22)
	MenuSkin.title(_speaker, 1)
	panel.add_child(_speaker)

	_dialogue = Label.new()
	_dialogue.position = Vector2(28, 55)
	_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Reserve all wrapped lines even while the typewriter is on its first character.
	_dialogue.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_dialogue.add_theme_color_override("font_color", MenuSkin.PAPER)
	_dialogue.add_theme_constant_override("line_spacing", 1)
	panel.add_child(_dialogue)

	_counter = Label.new()
	_counter.size = Vector2(120, 26)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.add_theme_font_size_override("font_size", 14)
	_counter.add_theme_color_override("font_color", MenuSkin.MUTED)
	panel.add_child(_counter)


func _make_portrait(position: Vector2, size: Vector2) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.position = position
	portrait.size = size
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait
