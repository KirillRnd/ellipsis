extends RefCounted

const Gifts := preload("res://scripts/chapter/r26/Keepsakes.gd")
const SHEET := preload("res://assets/chapter/r26/relics/mementos.png")
const SHARD := preload("res://assets/chapter/r26/relics/segment.png")
const GLASS_LIGHT := preload("res://scripts/chapter/r26/ShoulderLight.gdshader")
const AREAS := {
	"lens": Rect2(111,4,681,654), "arm": Rect2(908,4,510,654),
	"L2": Rect2(84,718,351,269), "L3": Rect2(569,681,387,317), "L5": Rect2(1109,699,340,300)
}
const SOCKETS := [
	Vector2(1002,174),Vector2(1096,175),Vector2(1178,174),
	Vector2(1011,275),Vector2(1097,275),Vector2(1179,272),
	Vector2(1017,380),Vector2(1100,380),Vector2(1181,379),
	Vector2(1019,485),Vector2(1103,486),Vector2(1182,486),
]
const BRACER := Rect2(583,83,306,392.4)


static func texture(key: String) -> Texture2D:
	var region := AtlasTexture.new()
	region.atlas = SHEET if key in AREAS else SHARD
	region.region = AREAS.get(key,Rect2(154,178,1393,574))
	return region


static func socket_center(i: int) -> Vector2:
	return BRACER.position + (SOCKETS[i] - AREAS.arm.position) * 0.6


static func draw(ui, selected: String) -> void:
	var w = ui.host.world
	var frame: Control = ui.new_page("Наплечник и наруч")
	frame.name = "Keepsakes"
	var lens: TextureRect = ui.image(frame,Rect2(57,102,366,352),texture("lens"))
	var glass := ShaderMaterial.new()
	glass.shader = GLASS_LIGHT
	var pieces: int = w.lens_count()
	glass.set_shader_parameter("pieces",float(pieces))
	lens.material = glass
	ui.text(frame,Rect2(50,455,380,34),"Линза Френеля   ·   %d из %d" % [pieces,Gifts.GLASS.size()],21,ui.GOLD,true)
	var line := "Когда замкну кольцо, смогу выдержать больше ударов."
	if pieces == Gifts.GLASS.size(): line = "Кольцо замкнулось. Запас здоровья вырос."
	ui.text(frame,Rect2(70,490,340,54),line,16,ui.LIGHT,true)
	ui.button(frame,Rect2(355,23,215,38),"Вернуться в Сумку",ui.bag,"quiet")
	ui.image(frame,BRACER,texture("arm"))
	var loose := []
	for key in Gifts.PINS:
		if not w.received(key): continue
		var where: int = w.pin_position(key)
		if where < 0:
			loose.append(key)
			continue
		var pos := socket_center(where)
		ui.image(frame,Rect2(pos-Vector2(27,25),Vector2(54,50)),texture(key))
	for i in SOCKETS.size():
		var occupant := ""
		for key in Gifts.PINS:
			if w.pin_position(key) == i: occupant = key
		if occupant == "" and selected not in loose: continue
		var pin := Button.new()
		pin.name = "Socket%d" % i
		pin.flat = true
		pin.position = socket_center(i) - Vector2(22,25)
		pin.size = Vector2(44,50)
		pin.focus_mode = Control.FOCUS_NONE
		pin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style in ["normal","pressed","hover","focus"]:
			pin.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		var item := occupant if not occupant.is_empty() else selected
		pin.pressed.connect(_move.bind(ui,item,i if occupant.is_empty() else -1))
		frame.add_child(pin)
		var preview: TextureRect = ui.image(pin,Rect2(-5,0,54,50),texture(item))
		preview.hide()
		preview.modulate = Color(1.4,1.35,1.12,.64)
		pin.mouse_entered.connect(preview.show)
		pin.mouse_exited.connect(preview.hide)
	var first_x: float = 694 - (loose.size()-1)*49
	for i in loose.size():
		var key: String = loose[i]
		var button: Button = ui.item_button(frame,Rect2(first_x+i*98-45,473,90,68),_select.bind(ui,key),selected==key)
		ui.image(button,Rect2(6,5,78,58),texture(key))
	var hint := "Сюда как раз что-нибудь влезет."
	if selected in loose: hint = "Выберите отверстие для бирюльки."
	elif not loose.is_empty(): hint = "Выберите бирюльку."
	elif Gifts.PINS.any(w.received): hint = "Нажмите на бирюльку, чтобы снять её."
	ui.text(frame,Rect2(476,540,435,40),hint,16,ui.LIGHT,true)


static func _select(ui, key: String) -> void:
	ui.item_viewed(Gifts.LABEL[key])
	ui.host.snd.cue("button")
	draw(ui,key)


static func _move(ui, key: String, slot: int) -> void:
	if not ui.host.world.set_pin(key,slot): return
	ui.host.snd.cue("latch")
	ui.host.save_game()
	draw(ui,key)
