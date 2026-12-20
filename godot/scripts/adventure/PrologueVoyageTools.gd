extends CanvasLayer
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
var host
var menu: SettingsMenu
var back := Button.new()
var bag := Panel.new()
var selected := ""
var _hint := false

func setup(game) -> void:
	host = game
	layer = 120
	menu = get_node("/root/Settings")
	menu.add_chapter_items(Places.crop(preload("res://chapter/people/fixtures.png"), Rect2(732,424,340,265)),
		preload("res://chapter/goods/ferry-journal.png"))
	menu.voyage_navigation = true
	menu.chapter_navigation_requested.connect(navigate)
	menu.chapter_inspect.connect(inspect)
	back.name = "LeaveDetail"
	back.position = SceneUiContract.DETAIL_BACK.position
	back.size = SceneUiContract.DETAIL_BACK.size
	MenuSkin.button(back)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): host._go(Places.DETAILS[host.at]))
	add_child(back)
	bag.size = Vector2(546,240)
	bag.position = Vector2(367,215)
	MenuSkin.mount(bag)
	add_child(bag)
	reset()

func _exit_tree() -> void:
	if is_instance_valid(menu): menu.voyage_navigation = false

func reset() -> void:
	bag.hide()
	selected = ""
	back.hide()
	_hint = false

func mount(at:String) -> void:
	back.text = "Step back" if menu.current_language=="en" else "Отойти"
	back.visible = Places.DETAILS.has(at)
	menu.set_chapter_navigation(true,false)

func navigate(id:String) -> void:
	if id=="menu":
		close_bag()
		menu.open_settings()
		return
	if host.talk.active() or host._fading>0: return
	match id:
		"plan":
			close_bag()
			menu.open_blueprint()
		"map":
			close_bag()
			menu.open_map()
		"bag": toggle_bag()

func close_bag() -> void:
	if not bag.visible: return
	bag.hide()
	host.adventure.set_input_suspended(false)

func toggle_bag() -> void:
	if bag.visible:
		close_bag()
		return
	var ids := Places.carried(host.done)
	if ids.is_empty():
		host._say("Пусто.","Empty.")
		return
	for node in bag.get_children():
		if node is Button: node.queue_free()
	for i in ids.size():
		var id := ids[i]
		var b := Button.new()
		b.text = Places.PARTS[id][int(menu.current_language=="en")]
		b.icon = Places.prop(id)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.position = Vector2((546-162*ids.size())/2.0+162*i,35)
		b.size = Vector2(155,170)
		MenuSkin.button(b)
		b.pressed.connect(func():
			selected = id
			host.adventure.deselect_prying_tool()
			close_bag()
			host._ui.show_feedback(b.text))
		bag.add_child(b)
	inspect(false)
	host.adventure.set_input_suspended(true)
	bag.show()

func inspect(value:bool) -> void:
	if value and (host.talk.active() or bag.visible or not host.adventure.visible): return
	_hint = value
	for obj in host.adventure.adventure_items():
		if is_instance_valid(obj):
			obj.set("hint",value)
			obj.queue_redraw()

func _input(e:InputEvent) -> void:
	if not host.adventure.visible or menu._document_open or menu._is_open or host.talk.active() or host._fading>0: return
	if e.is_action_pressed(&"show_hotspots",false,true) or e.is_action_released(&"show_hotspots"):
		inspect(e.is_pressed())
	elif e.is_action_pressed(&"open_bag",false,true): toggle_bag()
	elif e.is_action_pressed(&"open_blueprint",false,true): navigate("plan")
	elif e.is_action_pressed(&"open_map",false,true): navigate("map")
	elif bag.visible and ((e is InputEventMouseButton and e.pressed and not bag.get_rect().has_point(e.position)) or e.is_action_pressed(&"ui_cancel")): close_bag()
	else: return
	get_viewport().set_input_as_handled()

func flash(item: AdventureItem, side:=0) -> void:
	var size := item.current_rect().size
	var center := size*0.5
	var radius := minf(size.x,size.y)*0.41
	if str(item.definition.item_id) in ["case","bow"]:
		var is_case := item.definition.item_id==&"case"
		for dir in [-1,1]:
			if side!=0 and dir!=side: continue
			var lamp := center + Vector2(dir*size.x*(0.17 if is_case else 0.14),size.y*(0.18 if is_case else 0.0))
			_light(item,lamp,size.x*(0.135 if is_case else 0.12))
	else: _light(item,center,radius)

func _light(item:AdventureItem, point:Vector2, radius:float) -> void:
	var glow := Sprite2D.new()
	glow.texture = Places.prop("lamp")
	glow.position = point
	glow.scale = Vector2.ONE * (2.3*radius/glow.texture.get_width())
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.modulate = Color(1.45,0.68,2.8)
	glow.z_index = 6
	item.add_child(glow)
	var t := glow.create_tween()
	t.tween_interval(.17)
	t.tween_property(glow,"modulate:a",0.0,.44)
	t.tween_callback(glow.queue_free)

func shake(item:AdventureItem, offset:Vector2) -> void:
	var start := item.current_rect().position
	var t := item.create_tween()
	t.tween_property(item,"position",start+offset,.12)
	t.tween_property(item,"position",start,.2)

func send_load() -> void:
	var item: AdventureItem = host.adventure.item_by_id(&"load")
	if not is_instance_valid(item): return
	var t := item.create_tween().set_parallel(true)
	t.tween_property(item,"position",item.position+Vector2(140,-78),.82)
	t.tween_property(item,"scale",Vector2(.43,.43),.82)
	t.tween_property(item,"modulate:a",0.0,.35).set_delay(.58)

func fill_sail() -> void:
	# The wind changes the canvas, not the camera or the mooring beneath it.
	var field := host.adventure as Adventure
	var top := TextureRect.new()
	top.texture = Places.crop(Places.Sailing,Rect2(0,0,1672,450))
	top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top.stretch_mode = TextureRect.STRETCH_SCALE
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bounds := field._background.get_rect()
	top.position = bounds.position
	top.size = Vector2(bounds.size.x, bounds.size.y*450.0/941)
	top.modulate.a = 0
	field._layered_sprites.add_child(top)
	field._layered_sprites.move_child(top,0)
	var t := top.create_tween()
	t.tween_property(top,"modulate:a",1.0,.25)
	t.tween_interval(.47)
	if host.at=="ship": t.tween_property(top,"modulate:a",0.0,.25)
	if host._audio: host._audio.play_material("cloth")

func turn_winch() -> void:
	# The crank rotates about the square shank, including on the idle stroke.
	var crank:AdventureItem = host.adventure.item_by_id(&"brake_out")
	if not is_instance_valid(crank) or crank.definition.texture == null: return
	var pivot := Vector2(.15,.84)*crank.current_rect().size
	var origin := crank.current_rect().position
	var roll := func(rad:float) -> void:
		crank.rotation = rad
		crank.position = origin+pivot-pivot.rotated(rad)
	crank.create_tween().tween_method(roll,0.0,TAU,.84)
