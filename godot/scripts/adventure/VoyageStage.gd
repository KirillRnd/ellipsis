extends "res://scripts/adventure/AdventureStage.gd"
## Episode-specific interactions on the same Adventure stage as Violet.
## The voyage owns the changing set of instruments and the teacher's shot.
const Plate := preload("res://scripts/adventure/VoyageCanvas.gd")
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const INSPECT := {
	"bundle_sail": ["Сетка уже завязана. Осталось накинуть петлю на крюк крана на площадке.", "The net’s all tied up. Just slip the loop over the crane hook on the training ground."],
	"handle": ["Квадрат на конце. На лебёдке у нас как раз такое гнездо.", "A square shank. Just like the one on our winch."],
	"pin": ["Клин с одной стороны гладкий, с другой весь в зарубках.", "The wedge is smooth on one side and scored on the other."],
	"part": ["А я-то думал, он намертво прибит к крану. Снизу два контакта.", "I thought it was nailed to the crane. Two contacts underneath."],
}
var voyage
var board := {"room":"", "devices":{}}
var plate: Plate
var bag_pickup: Tween
var bag_lesson_pending := false

func setup(game) -> void:
	voyage = game
	progress = get_node("/root/Progress")
	settings = get_node("/root/Settings")
	scene_ui = get_node("/root/SceneUI")
	settings.voyage_navigation = true
	plate = Plate.new()
	canvas = plate
	snd = Sound.new()
	waves = WaveBoard.new()
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = MOUSE_FILTER_IGNORE
	_mount_field(game.adventure, Places.crop(preload("res://chapter/people/fixtures.png"),Rect2(732,424,340,265)),
			preload("res://chapter/goods/ferry-journal.png"))
	deactivate()

func _exit_tree() -> void:
	if is_instance_valid(settings): settings.voyage_navigation = false
	super._exit_tree()

func deactivate() -> void:
	set_process(false)
	set_process_input(false)
	if not overlay.is_empty(): close_page()
	_reset_inspection()
	settings.set_menu_button_visible(true)
	active_id = ""
	mode = ""
	armed = ""
	hide()

func enter(config: Dictionary, equipped: Array[ResonatorInstance]) -> void:
	active_id = config.id
	settings.set_menu_button_visible(false)
	board.room = active_id
	config.field_rect = SceneUiContract.VIEW_RECT
	waves.instruments = equipped.duplicate()
	waves.prepared.resize(equipped.size())
	waves.prepared.fill("Ф")
	waves.mount(config, board)
	# Mounting clears the field's old z index. Keep even the highest props
	# behind the live waves, with inspection markers and menus on top.
	adventure.resonance_field().z_index = 10
	plate.configure(config,adventure)
	_fit_field()
	show()
	set_process(true)
	set_process_input(true)
	tell("")
	ui.redraw_hud()
	_update_modal()

func is_detail() -> bool:
	return voyage.at in Places.DETAILS

func detail_return() -> String:
	return Places.DETAILS.get(voyage.at,"")

func leave_detail() -> void:
	if not is_detail() or waiting_for_reaction(): return
	snd.cue("move")
	voyage._go(detail_return())

func in_dialogue() -> bool:
	return voyage.talk.active()

func waiting_for_reaction() -> bool:
	return voyage._fading > 0.0 or bag_lesson_pending

func first_bag_pickup(id: String) -> void:
	if id not in Places.PARTS: return
	for part in Places.PARTS:
		if voyage.done.has(part): return
	var source := adventure.item_by_id(&"case" if id=="part" else StringName(id))
	if is_instance_valid(source):
		bag_pickup = settings._navigation_hud.show_bag_pickup(good(id), source.center_position())

func inventory() -> Dictionary:
	var entries := {}
	var items := Places.carried(voyage.done)
	var lang := int(settings.current_language=="en")
	for id in items:
		entries[id] = {"label":Places.PARTS[id][lang], "inspect":INSPECT[id][lang]}
	return {"items":items, "entries":entries, "combine":false}

func good(id: String) -> Texture2D:
	return Places.prop(id)

func menu_title() -> String:
	return "Ellipse    /    Prologue" if settings.current_language=="en" else "Эллипс    /    Пролог"

func document(key: String) -> void:
	if active_id.is_empty() or voyage._tutorial_overlay.is_active():
		# A paused lesson stays under Settings, above the Adventure canvas.
		if key=="menu": settings.open_settings()
		return
	if key=="book" or (key=="map" and not settings.is_map_unlocked()): return
	if key=="plan" and not settings.is_blueprint_unlocked(): return
	if key!="menu" and waiting_for_reaction(): return
	super.document(key)

func _open_document(key: String) -> void:
	if key=="plan": settings.open_blueprint()
	elif key=="map": settings.open_map()

func _update_modal() -> void:
	if active_id.is_empty(): return
	var modal := overlay!="" or settings.is_open()
	var blocked := modal or in_dialogue() or waiting_for_reaction()
	_pause_field(blocked)
	if adventure._input_suspended != blocked:
		adventure.set_input_suspended(blocked)
	# The teacher's demonstration is live even while player input is locked.
	adventure.resonance_field().set_process(not modal and not in_dialogue())
	voyage.talk.set_panel_open(modal)
	_show_controls(not modal, false, adventure._tools_available)

func _process(delta: float) -> void:
	if bag_lesson_pending and not bag_pickup.is_running() and not settings.is_open() and overlay=="":
		bag_lesson_pending = false
		voyage._offer_lesson()
	_update_modal()
	var cursor := adventure.field_cursor()
	if _paused_field:
		_update_cursor(cursor)
		return
	_tick_note(delta)
	_track_pointer(cursor)

func _hover_label(id: String, _person: String) -> String:
	var obj := adventure.item_by_id(id)
	return obj.definition.label if is_instance_valid(obj) else ""

func save_game() -> void:
	var err: int = voyage._checkpoint()
	save_problem = "" if err==OK else "Не удалось записать профиль. "+error_string(err)

func move(to: String) -> void:
	adventure.apply_item_interaction(to)

func _device_state() -> Dictionary:
	return board

func sync() -> void:
	save_game()

func tool(key: String) -> void:
	if not adventure._tools_available: return
	super.tool(key)

func _use_item(id: String, item: String) -> bool:
	return voyage.use_part(item,id)

func _activate(id: String, p: Vector2) -> void:
	var using_tool := mode=="pry"
	mode = ""
	adventure.deselect_prying_tool()
	if using_tool:
		adventure.apply_item_interaction(id,&"pry",p)
	else:
		adventure.apply_item_interaction(id)
