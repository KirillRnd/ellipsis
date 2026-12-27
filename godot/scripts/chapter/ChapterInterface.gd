extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")
const Bead := preload("res://scripts/ui/UnreadBead.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")

const INK := MenuSkin.INK
const GOLD := Color("efce8c")
const LIGHT := MenuSkin.PAPER
const SOFT := MenuSkin.MUTED
const DISCS := {"violet":"Фиолетовый", "indigo":"Сине-фиолетовый", "blue":"Синий"}
const TINT := {"violet":Color("deb3ff"),"indigo":Color("bbbaff"),"blue":Color("8dcfff")}
const ACTIONS := {
	"district.01":"Проверить щиток", "district.04":"Сверить риску",
	"ferry.02":"Проверить оба окошка", "ferry.03":"Рассмотреть паз", "ferry.05":"Приглядеться к причалу",
	"vh.05":"Подойти к стенду", "zoom-01.03":"Проверить риску", "zoom-01.04":"Сверить интервал",
	"zoom-01.05":"Проверить ход ползунка", "secret.01":"Провести по борозде",
	"lev.02":"Сравнить вес", "lev.03":"Посмотреть изнанку", "lev.05":"Сверить сумму",
	"stores.04":"Совместить зарубки", "zoom-02.03":"Взвесить порожнюю подвеску",
	"treasure.01":"Добраться до груза", "zoom-03.04":"Проверить ход салазок",
	"zoom-03.05":"Проверить натяжение", "zoom-03.06":"Осмотреть паз",
	"song.03":"Выйти с кормчими", "sea.01":"Повернуть в просвет", "sea.02":"Проследить за буем",
	"camp.04":"Повернуть заслонку", "gates.02":"Показать письмо", "gates.03":"Проследить провод",
	"gates.06":"Потянуть лоток", "siege.01":"Наклониться к воротку", "siege.02":"Перейти мосток",
	"zoom-04.03":"Провернуть на зуб", "zoom-04.04":"Дотянуться до скобы", "zoom-04.05":"Прислушаться",
	"town.01":"Потянуть крышку", "town.02":"Проследить насечки", "town.04":"Спросить о свёртках",
	"town.05":"Свериться с рисунком", "town.06":"Позвать караульного", "court.04":"Перенести правителя в кресло",
	"court.05":"Забрать распоряжение", "zoom-05.03":"Сравнить оттиски", "iout.02":"Смахнуть пыль с плиты",
	"hub.04":"Отойти в сторону", "zoom-06.04":"Опустить шток", "zoom-06.05":"Развести губки тисков",
	"river.02":"Сверить уровень воды", "river.06":"Проверить указатель", "sluice.01":"Проверить ход затвора",
	"sluice.02":"Осмотреть створ", "sluice.03":"Выставить тяги", "zoom-07.03":"Открыть крышку",
	"war.02":"Посмотреть обороты", "war.03":"Сравнить прориси", "war.07":"Проверить прямой спуск",
	"traces.01":"Спуститься к опоре", "zoom-08.04":"Повернуть доску", "zoom-08.05":"Смести песок",
	"cat.02":"Очистить кромку", "cat.04":"Проследить крепления", "vault.01":"Сравнить высоту опор",
	"vault.02":"Проверить натяжение", "zoom-09.01":"Смести крошку", "zoom-09.04":"Подвести образец",
	"zoom-09.05":"Сверить по отвесу", "varn.03":"Заглянуть в окно", "zoom-10.03":"Стукнуть дважды",
	"zoom-10.04":"Проследить луч", "zoom-10.05":"Повернуть стекло", "road.02":"Сравнить позиции",
	"line.04":"Наметить путь отхода", "battle.01":"Подать знак к отходу", "battle.03":"Выставить рейку",
	"battle.04":"Подвести тягу", "race.01":"Сверить направление", "recogn.02":"Повернуть в руке",
	"fight.03":"Сдвинуть заслонку", "fight.04":"Проверить ход цепи"
}

var host
var reading := preload("res://scripts/adventure/AdventureReading.gd").new()
var _item_beads := {}
var layer: Control
var selection := ""
var page := 0
const NOTICE_SECONDS := 2.5
const PATH_INK := {"Золотой":Color("ffda77"), "Серый":Color("d9e3ed"), "Другой":Color("f1deff")}
var _path_notices: Array[String] = []
var _notice_left := 0.0
var _notice_room := ""

func setup(owner_node) -> void:
	host = owner_node
	set_process(false)
	Surface.watch(host, _material_changed)
	size = Vector2(1280,720)
	mouse_filter = MOUSE_FILTER_IGNORE

func _material_changed() -> void:
	if is_inside_tree() and host.hud_active():
		redraw_hud()

static func skin(fill: Color, edge: Color, radius:=5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_border_width_all(1)
	s.border_color = edge
	s.set_corner_radius_all(radius)
	return s

func panel(parent: Control, rect: Rect2, inset: float, header_y: float) -> Panel:
	var c := Panel.new()
	c.position = rect.position
	c.size = rect.size
	parent.add_child(c)
	MenuSkin.mount(c, inset, header_y)
	return c

func recess(parent: Control, rect: Rect2) -> void:
	var c := Panel.new()
	c.position = rect.position
	c.size = rect.size
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", MenuSkin.inset())
	parent.add_child(c)

func text(parent: Control, rect: Rect2, caption: String, px:=17, color:=LIGHT, centered:=false) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = rect.position
	l.add_theme_constant_override("line_spacing", 0)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	MenuSkin.Type.fit(l, rect.size, px, maxi(11, px - 3))
	return l

func image(parent: Control, rect: Rect2, tex: Texture2D) -> TextureRect:
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = rect.position
	img.size = rect.size
	img.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(img)
	return img

func button(parent: Control, rect: Rect2, label: String, cb: Callable, role:="normal", px:=16) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.text = label
	b.clip_text = true
	b.add_theme_font_size_override("font_size",px)
	if not role.is_empty():
		MenuSkin.button(b, role)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func item_button(parent: Control, rect: Rect2, cb: Callable, selected: bool) -> Button:
	var b := button(parent, rect, "", cb)
	if selected:
		for state in ["normal", "hover"]:
			var ring := MenuSkin.inset(Color("62411f") if state == "normal" else Color("73502a"), GOLD, 2)
			b.add_theme_stylebox_override(state, ring)
	return b

func clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

const TITLES := {
	"vh":"Мастерская Крона", "hub":"У стойки Тиу",
	"vout":"Мол у двух маяков", "iout":"Внешняя стена", "treasure":"В пасти Левиафана",
	"varn":"Колодец", "recogn":"На рубеже", "fight":"У последнего заслона",
	"battle":"У горловины", "after":"У нижней дороги", "exit":"У фонаря",
	"court":"Тронный зал", "gates":"Под стеной", "return":"Дорога к фонарю"
}

func location(id: String) -> String:
	if host.model.s.get("r26",false): return host.model.data.rooms[id].name
	return TITLES.get(id,host.model.data.rooms[id].name)

func object_label(x: Dictionary) -> String:
	if x.id=="secret.02" and not host.model.did("niche"): return "Щель под кромкой"
	if x.id=="camp.03" and host.model.taken(x.name): return "Пустое гнездо"
	return x.name

func announce_path(path_name: String) -> void:
	_path_notices.append(path_name)
	if _path_notices.size() == 1:
		_notice_left = NOTICE_SECONDS
		set_process(true)
		if host.hud_active(): redraw_hud()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or host.settings.is_open() or _path_notices.is_empty(): return
	var notice := get_node_or_null("PathPoint") as Label
	if notice==null: return
	notice.visible = not host.in_dialogue() and not host.inspecting() and host.overlay=="" and not host.waiting_for_reaction()
	if not notice.visible: return
	_notice_room = host.active_id
	_notice_left -= delta
	if _notice_left>0.0:
		_animate_notice(notice)
		return
	_next_notice()
	redraw_hud()

func _next_notice() -> void:
	_path_notices.pop_front()
	_notice_left = NOTICE_SECONDS
	_notice_room = ""
	set_process(not _path_notices.is_empty())

func _animate_notice(notice: Label) -> void:
	var elapsed := NOTICE_SECONDS - _notice_left
	notice.modulate.a = smoothstep(0,.18,elapsed) * smoothstep(0,.4,_notice_left)
	notice.position.y = SceneUiContract.STAGE_RECT.end.y - (130 if host.is_detail() else 101) + 10*(1.0-smoothstep(0,.36,elapsed))

func _tr(ru: String, en: String) -> String:
	return en if host.settings.current_language == "en" else ru

func redraw_hud() -> void:
	clear(self)
	if host.is_detail():
		var leave := button(self, SceneUiContract.DETAIL_BACK, _tr("Отойти","Step back"), host.leave_detail, "primary", 19)
		leave.name = "LeaveDetail"
		leave.draw.connect(_back_arrow.bind(leave))
		leave.mouse_entered.connect(leave.queue_redraw)
		leave.mouse_exited.connect(leave.queue_redraw)
	elif host.active_id=="exit" and not host.in_dialogue():
		button(self,SceneUiContract.DETAIL_BACK,"Отправиться",host.ending,"primary",15)
	if not _notice_room.is_empty() and _notice_room!=host.active_id:
		_next_notice()
	if not _path_notices.is_empty():
		var path: String = _path_notices.front()
		var notice := text(self,Rect2(SceneUiContract.STAGE_RECT.get_center().x-300,0,600,62),path+" путь  +1",35,PATH_INK[path],true)
		notice.name = "PathPoint"
		notice.add_theme_font_override("font",MenuSkin.Type.face(700))
		notice.add_theme_color_override("font_outline_color",Color("221420dd"))
		notice.add_theme_constant_override("outline_size",5)
		notice.add_theme_color_override("font_shadow_color",Color("1a0d19ac"))
		notice.add_theme_constant_override("shadow_offset_y",3)
		notice.visible = not host.in_dialogue() and not host.inspecting() and not host.waiting_for_reaction()
		_animate_notice(notice)

func _back_arrow(leave: Button) -> void:
	var y := 23.0 if leave.is_hovered() else 20.0
	var chevron := PackedVector2Array([Vector2(16,y-3),Vector2(24,y+4),Vector2(32,y-3)])
	leave.draw_polyline(chevron, Color("281908"), 6, true)
	leave.draw_polyline(chevron, LIGHT if leave.is_hovered() else GOLD, 3, true)

func new_page(title: String, width:=950, height:=600) -> Control:
	clear(layer)
	var shade := ColorRect.new()
	shade.color = MenuSkin.SHADE
	shade.size = size
	layer.add_child(shade)
	var root := panel(layer,Rect2((1280-width)/2.0,(720-height)/2.0,width,height),15,65)
	MenuSkin.title(text(root,Rect2(29,16,width-100,48),title,25,GOLD))
	button(root,Rect2(width-69,22,46,39),"×",host.close_page,"close",25)
	return root

func has_action(x: Dictionary) -> bool:
	if x.id=="secret.02" and not host.model.did("niche"): return false
	if x.group=="2.2" and host.model.taken(x.name): return false
	return x.has("do") or x.group=="2.2" or not host.model.goals_for(x.id).is_empty()

func point_menu(x: Dictionary) -> void:
	var m = host.model
	var entries := []
	entries.append(["Осмотреть",host.act.bind(x.id,"look","")])
	var ordinary: bool = x.id not in ["song.02","stores.05","race.02"] and not (x.id=="line.05" and m.did("race_start"))
	if ordinary and x.has("do") and not (x.group=="2.2" and m.taken(x.name)):
		var label := "Поговорить" if x.group=="2.3" else "Забрать" if x.group=="2.2" else "Действовать"
		label = {"line.05":"Запустить гонку","fight.01":"Окликнуть Крона","varn.01":"Позвать Варна"}.get(x.id,label)
		label = ACTIONS.get(x.id,label)
		entries.append([label,host.act.bind(x.id,"take" if x.group=="2.2" else "do","")])
	if (x.group!="2.3" or not ordinary) and not host.speech.proposals(x.id).is_empty():
		var topic: String = {"stores.01":"Заговорить с купцом","stores.05":"Поговорить",
			"song.03":"Обратиться к кормчим","zoom-05.03":"Обратиться к собравшимся",
			"court.04":"Обратиться к собравшимся","war.03":"Обсудить находку"}.get(x.id,"Обсудить")
		entries.append([topic,host.discuss.bind(x.id)])
	for number in m.goals_for(x.id):
		if number in ["21","22","24","25","26","30","31","32","33"] and m.need_goal(number).is_empty():
			entries.append([m.choice(number).label,host.choose.bind(number),true])
	var field: Rect2 = host.surface.window
	if host.is_detail(): field.size.y -= SceneUiContract.DETAIL_BACK.size.y
	var h := mini(int(field.size.y),165+entries.size()*46)
	var w := 497
	var p: Vector2 = host.art_space.to_global(host.canvas.marker(x))
	var pos := Vector2(p.x+40 if p.x<field.get_center().x else p.x-w-40, p.y-h*0.5)
	pos = pos.clamp(field.position, field.end - Vector2(w,h))
	var outside := Button.new()
	outside.flat = true
	outside.position = field.position
	outside.size = field.size
	outside.focus_mode = FOCUS_NONE
	outside.pressed.connect(host.close_page)
	layer.add_child(outside)
	var c := panel(layer,Rect2(pos,Vector2(w,h)),11,54)
	MenuSkin.title(text(c,Rect2(22,14,w-83,38),object_label(x),20,GOLD),1)
	button(c,Rect2(w-57,18,39,32),"×",host.close_page,"close",22)
	var line: String = x.revisit if m.taken(x.name) or m.did(x.id) else x.look
	if x.id=="secret.02" and not m.did("niche"):
		line = x.need
	text(c,Rect2(22,59,w-44,84),line,16,SOFT)
	for i in entries.size():
		var row: Array = entries[i]
		var b := button(c,Rect2(20,148+i*46,w-40,40),row[0],row[1],"primary" if row.size()==3 else "normal",15)
		if row[0].length()>48:
			b.text = ""
			text(b,Rect2(15,0,w-70,40),row[0],14,LIGHT,true)

func bag() -> void:
	if host.inspecting(): host.tell("")
	_item_beads.clear()
	var contents: Dictionary = host.inventory()
	var items: Array = contents.items
	var root := new_page(_tr("Сумка     ·     %d","Bag     ·     %d") % items.size())
	if items.is_empty():
		return
	var pages := ceili(items.size()/16.0)
	page = clampi(page,0,pages-1)
	if items.find(selection) not in range(page*16,(page+1)*16):
		selection = items[page*16]
	for i in mini(16,items.size()-page*16):
		var id: String = items[page*16+i]
		var b := item_button(root,Rect2(26+(i%4)*121,82+floori(i/4.0)*112,114,106),pick.bind(id),id==selection)
		image(b,Rect2(14,3,86,60),host.good(id))
		text(b,Rect2(4,62,106,43),contents.entries.get(id,{}).get("label",id),12,LIGHT,true)
		if reading.unread_item(id):
			Bead.attach(b,Vector2(101,13))
			_item_beads[id] = b.get_node("Unread")
			_item_beads[id].show()
	if pages>1:
		button(root,Rect2(28,541,66,38),"←",change_page.bind(-1))
		text(root,Rect2(98,540,317,38),"%d / %d"%[page+1,pages],15,SOFT,true)
		button(root,Rect2(431,541,66,38),"→",change_page.bind(1))
	var inv: Dictionary = contents.entries.get(selection,{})
	recess(root,Rect2(526,80,395,159))
	image(root,Rect2(618,84,210,151),host.good(selection))
	text(root,Rect2(526,245,395,54),inv.get("label",selection),22,GOLD,true)
	var observation: String = inv.get("inspect","")
	if not observation.is_empty() and not host.in_dialogue():
		button(root,Rect2(532,309,384,44),_tr("Осмотреть","Examine"),host.inspect_good.bind(observation))
	if host.in_dialogue():
		return
	if inv.has("memento"):
		var fragment: bool = inv.memento in host.world.Gifts.GLASS
		var verb := "Осмотреть наплечник" if fragment else "Примерить на наруч"
		var note := "Фрагмент линзы Френеля" if fragment else "Бирюлька для наруча"
		if not fragment and host.world.pin_position(inv.memento) >= 0:
			verb = "Осмотреть наруч"
			note = "На наруче"
		text(root,Rect2(528,405,390,48),note,17,SOFT,true)
		button(root,Rect2(532,520,384,47),verb,_show_keepsake.bind(inv.memento),"primary")
		return
	if host.is_blueprint_part(selection):
		button(root,Rect2(532,520,384,47),"Открыть Чертёж",_item_blueprint,"primary")
		return
	if not combining.is_empty():
		text(root,Rect2(532,420,382,80),"Выберите второй предмет для «"+combining+"».",16,GOLD)
		button(root,Rect2(532,530,384,47),"Отмена",combine.bind(""),"quiet")
		return
	if items.size()>1 and contents.combine: button(root,Rect2(532,440,384,46),"Соединить с предметом…",combine.bind(selection))
	button(root,Rect2(532,520,384,47),_tr("Взять в руку","Take in hand"),host.arm_item.bind(selection),"primary")

var combining := ""

func _show_keepsake(key: String) -> void:
	item_viewed(selection)
	host.snd.cue("button")
	preload("res://scripts/chapter/r26/KeepsakePage.gd").draw(self,key)

func item_viewed(id: String) -> void:
	reading.view_item(id)
	if is_instance_valid(_item_beads.get(id)):
		_item_beads[id].hide()

func _item_blueprint() -> void:
	item_viewed(selection)
	host.document("plan")

func combine(item: String) -> void:
	combining = item
	bag()

func change_page(by: int) -> void:
	page += by
	bag()

func pick(item: String) -> void:
	if combining!="":
		var first := combining
		combining = ""
		item_viewed(first)
		item_viewed(item)
		for i in host.model.data.pairs.size():
			var pair: Dictionary = host.model.data.pairs[i]
			if first!=item and first in [pair.a,pair.b] and item in [pair.a,pair.b]:
				host.mix(i)
				return
		host.close_page()
		host.tell("Эти вещи друг к другу не подходят.")
		return
	selection = item
	host.snd.cue("button")
	bag()

func menu(finale:=false) -> void:
	if finale:
		var c := new_page("Конец первой главы",620,482)
		recess(c,Rect2(30,78,560,151))
		text(c,Rect2(46,78,528,151),"Дорога в Таши-Ло ещё впереди. Письма и наблюдения остались в Журнале. По карте можно вернуться на знакомые диски.",20,LIGHT)
		button(c,Rect2(36,248,548,50),"Открыть карту",host.document.bind("map"))
		button(c,Rect2(36,310,548,50),_tr("Сохранить и выйти в главное меню","Save and return to main menu"),host.return_to_menu)
		button(c,Rect2(36,372,548,50),"Остаться",host.close_page,"primary")
		return
	var action: String = host.trial.menu_action() if is_instance_valid(host.trial) else ""
	var extra := 62 if not action.is_empty() else 0
	var pause := new_page(host.menu_title(),520,296+extra)
	button(pause,Rect2(32,84,456,50),_tr("Продолжить","Resume"),host.close_page,"primary").name = "Resume"
	button(pause,Rect2(32,146,456,50),_tr("Настройки","Settings"),host.settings_menu).name = "Settings"
	if extra:
		button(pause,Rect2(32,208,456,50),action,host.trial_action).name = "TrialAction"
	button(pause,Rect2(32,208+extra,456,50),_tr("Сохранить и выйти в главное меню","Save and return to main menu"),host.return_to_menu)
