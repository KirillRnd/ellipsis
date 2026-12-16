extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")
const DocumentSurface := preload("res://scripts/ui/DocumentSurface.gd")
const Plate := preload("res://scripts/ui/MenuPlate.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")

const INK := MenuSkin.INK
const GOLD := Color("efce8c")
const LIGHT := MenuSkin.PAPER
const SOFT := MenuSkin.MUTED
const DISCS := {"violet":"Фиолетовый", "indigo":"Сине-фиолетовый", "blue":"Синий"}
const TINT := {"violet":Color("deb3ff"),"indigo":Color("bbbaff"),"blue":Color("8dcfff")}
const INSERTS := ["Вставка Крона","Вставка из ниши","Вставка из галереи","Вставка Варна"]
const EFFECTS := [
	"Пара волн срабатывает и при небольшом опоздании одной из них.",
	"У границы поля волна отражается и возвращается с другой стороны прибора.",
	"Перенесённый прибор даёт ещё один залп с прежнего места.",
	"Все волны достигают предела и идут обратно. Ритм сохраняется."
]

const ACTIONS := {
	"district.01":"Проверить щиток", "district.04":"Сверить риску",
	"ferry.02":"Проверить оба окошка", "ferry.03":"Рассмотреть паз", "ferry.05":"Приглядеться к причалу",
	"vh.05":"Подойти к стенду", "zoom-01.03":"Проверить риску", "zoom-01.04":"Сверить интервал",
	"zoom-01.05":"Проверить ход ползунка", "secret.01":"Провести по борозде",
	"lev.02":"Сравнить вес", "lev.03":"Посмотреть изнанку", "lev.05":"Сверить сумму",
	"stores.04":"Совместить зарубки", "zoom-02.03":"Взвесить порожнюю подвеску",
	"treasure.01":"Добраться до груза", "zoom-03.04":"Проверить ход салазок",
	"zoom-03.05":"Проверить натяжение", "zoom-03.06":"Осмотреть паз", "port.04":"Узнать цену",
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
var footer: Label
var layer: Control
var selection := ""
var page := 0
var info := ""

func setup(owner_node) -> void:
	host = owner_node
	Surface.watch(host, _material_changed)
	size = Vector2(1280,720)
	mouse_filter = MOUSE_FILTER_IGNORE

func _material_changed() -> void:
	if is_inside_tree() and host.active_id == host.model.s.room:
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
	l.size = rect.size
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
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

func socket(parent: Control, center: Vector2, radius: int, cb: Callable, fits:=false) -> Button:
	var half := Vector2(radius, radius)
	var b := button(parent, Rect2(center - half, 2 * half), "", cb, "")
	# Let the printed circle show through. Only a selected insert or the pointer
	# adds a highlight, without changing the usable area of the socket.
	b.add_theme_stylebox_override("normal", skin(Color("ffdd7970"), Color("96611d"), radius) if fits else StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", skin(Color("ffdd7970"), Color("96611d"), radius))
	b.add_theme_stylebox_override("pressed", skin(Color("c28b4d80"), INK, radius))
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
	return TITLES.get(id,host.model.data.rooms[id].name)

func exit_label(id: String) -> String:
	if host.model.room().kind=="zoom": return "Отойти"
	if id=="secret": return "Бронзовая плита в нише"
	if host.active_id=="secret" and not host.model.did("slab"): return "Верхний шов"
	if id=="sea": return "Выйти в море"
	for door in host.model.room().routes:
		if door.to==id and id not in host.model.s.seen:
			return door.get("landmark",location(id))
	return location(id)

func object_label(x: Dictionary) -> String:
	if x.id=="secret.02" and not host.model.did("niche"): return "Щель под кромкой"
	if x.id=="camp.03" and host.model.taken(x.name): return "Пустое гнездо"
	return x.name

func redraw_hud() -> void:
	clear(self)
	var surface := Surface.current(self)
	var m = host.model
	var rm: Dictionary = m.room()
	if host.is_detail():
		var leave := button(self, Rect2(568, 10, 188, 60), "←   Отойти", host.leave_detail, "", 21)
		leave.name = "LeaveDetail"
		leave.add_theme_stylebox_override("normal", skin(GOLD, LIGHT))
		leave.add_theme_stylebox_override("hover", skin(LIGHT, GOLD))
		leave.add_theme_stylebox_override("pressed", skin(INK, GOLD))
		leave.add_theme_color_override("font_color", INK)
		leave.add_theme_color_override("font_hover_color", INK)
	elif rm.id=="exit" and not host.speech.visible:
		button(self,Rect2(573,12,174,55),"Отправиться",host.ending,"primary",15)
	else:
		var hint := "Esc  ·  выйти из беседы" if host.speech.visible else "Tab  ·  осмотреться"
		Surface.caption(text(self,Rect2(562,8,198,60),hint,14,SOFT,true), surface)
	for i in 4:
		if i==1 and not m.has("Журнал"): continue
		var doc: String = ["bag","book","map","plan"][i]
		var b := button(self,Rect2(768+i*90,8,84,64),"",host.document.bind(doc),"")
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var shadow := image(b,Rect2(13,2,62,42),host.icons[doc])
		shadow.self_modulate = Color("10090599")
		var icon := image(b,Rect2(11,-1,62,42),host.icons[doc])
		b.mouse_entered.connect(func(): icon.position.y = -3; icon.self_modulate = Color(1.25, 1.2, 1.1))
		b.mouse_exited.connect(func(): icon.position.y = -1; icon.self_modulate = Color.WHITE)
		Surface.caption(text(b,Rect2(1,39,82,22),["Сумка","Журнал","Карта","Чертёж"][i],14,LIGHT,true), surface)
	Plate.decorate(button(self,SceneUiContract.MENU_BUTTON_RECT,"Меню",host.document.bind("menu"),""))

func message(value: String) -> void:
	if is_instance_valid(host.scene_ui):
		host.scene_ui.set_context(value)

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
	text(c,Rect2(22,12,w-83,42),object_label(x),20,GOLD)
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
	var m = host.model
	var items: Array = m.s.bag.duplicate()
	items.erase("Журнал")
	var root := new_page("Сумка     ·     %d" % items.size())
	if items.is_empty():
		text(root,Rect2(20,135,910,300),"Пока здесь только свёрнутая подкладка.",21,SOFT,true)
		return
	if not selection in items:
		selection = items[0]
	var pages := ceili(items.size()/16.0)
	page = clampi(page,0,pages-1)
	for i in mini(16,items.size()-page*16):
		var id: String = items[page*16+i]
		var b := item_button(root,Rect2(26+(i%4)*121,82+floori(i/4.0)*112,114,106),pick.bind(id),id==selection)
		image(b,Rect2(14,3,86,60),host.good(id))
		text(b,Rect2(4,62,106,43),id,12,LIGHT,true)
	if pages>1:
		button(root,Rect2(28,541,66,38),"←",change_page.bind(-1))
		text(root,Rect2(98,540,317,38),"%d / %d"%[page+1,pages],15,SOFT,true)
		button(root,Rect2(431,541,66,38),"→",change_page.bind(1))
	var inv: Dictionary = m.data.inventory.get(selection,{})
	recess(root,Rect2(526,80,395,159))
	image(root,Rect2(618,84,210,151),host.good(selection))
	text(root,Rect2(526,245,395,54),selection,22,GOLD,true)
	text(root,Rect2(532,303,382,100),inv.get("inspect",""),16,LIGHT)
	if host.speech.visible:
		text(root,Rect2(532,420,382,80),"Вещи можно применить после разговора.",16,SOFT)
		return
	if not combining.is_empty():
		text(root,Rect2(532,420,382,80),"Выберите второй предмет для «"+combining+"».",16,GOLD)
		button(root,Rect2(532,530,384,47),"Отмена",combine.bind(""),"quiet")
		return
	if items.size()>1: button(root,Rect2(532,440,384,46),"Соединить с предметом…",combine.bind(selection))
	button(root,Rect2(532,520,384,47),"Взять в руку",host.arm_item.bind(selection),"primary")

var combining := ""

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

func plan() -> void:
	clear(layer)
	var surface := DocumentSurface.new()
	layer.add_child(surface)
	# Keep the layout of the interactive sockets independent of the backdrop.
	var root := Control.new()
	root.position = Vector2(105,40)
	root.size = Vector2(1070,640)
	layer.add_child(root)
	var title := text(root,Rect2(29,16,970,48),"Чертёж    /    Резонаторы",25)
	MenuSkin.title(title)
	surface.caption(title)
	button(layer,Rect2(1212,16,52,46),"×",host.close_page,"close",25)
	var m = host.model
	surface.sheet = image(root,Rect2(14,73,597,539),DocumentSurface.BLUEPRINT)
	var paper := DocumentSurface.fitted(surface.sheet.texture, surface.sheet.get_rect())
	var verts := DocumentSurface.pins(paper, DocumentSurface.VERTICES)
	var sockets := DocumentSurface.pins(paper, DocumentSurface.EDGES + [DocumentSurface.CENTRE])
	for i in 3:
		var b := socket(root,verts[i],42,host.swap_color.bind(i))
		image(b,Rect2(6,6,72,72),ResonatorVisualCatalog.texture_for_instance(host.waves.instruments[i]))
	for i in 4:
		var a: String = m.s.amp[i]
		var fits := selection!="" and (i==3)==(selection==INSERTS[3])
		var b := socket(root,sockets[i],31,host.socket_amp.bind(i),fits)
		if a!="": image(b,Rect2(2,2,58,58),host.good(a))
	surface.caption(text(root,Rect2(627,66,414,49),"Синих приборов   %d / %d" % [m.s.tri.count("С"),m.blue()],18,LIGHT))
	for i in 4:
		var own: bool = m.has(INSERTS[i])
		var y := 123+i*99
		if own:
			var b := item_button(root,Rect2(627,y,411,90),choose_amp.bind(INSERTS[i]),selection==INSERTS[i])
			image(b,Rect2(6,12,63,63),host.good(INSERTS[i]))
			text(b,Rect2(77,4,326,26),INSERTS[i]+("    ✓" if INSERTS[i] in m.s.amp else ""),16,GOLD)
			text(b,Rect2(77,29,326,56),EFFECTS[i],13,SOFT)
		else:
			recess(root,Rect2(627,y,411,90))
			text(root,Rect2(646,y,373,90),"Место для центральной вставки" if i==3 else "Место для вставки на ребро",15,SOFT)
	surface.caption(text(root,Rect2(625,525,410,96),info if info!="" else "Нажмите на вершину, чтобы сменить цвет. Выберите вставку и гнездо. Повторное нажатие на гнездо снимает вставку.",16,LIGHT))

func choose_amp(id: String) -> void:
	selection = "" if selection==id else id
	info = ""
	plan()

func menu(finale:=false) -> void:
	var c := new_page("Конец первой главы" if finale else "Эллипс    /    Глава I",620,482)
	recess(c,Rect2(30,78,560,151))
	if finale:
		text(c,Rect2(46,78,528,151),"Дорога в Таши-Ло ещё впереди. Письма и наблюдения остались в Журнале. По карте можно вернуться на знакомые диски.",20,LIGHT)
		button(c,Rect2(36,248,548,50),"Открыть карту",host.document.bind("map"))
	else:
		var bindings := []
		for action in [&"place_resonator",&"resonator_volley",&"crossbar"]:
			bindings.append(host.settings.get_action_short_text(action).replace("LMB","ЛКМ").replace("RMB","ПКМ"))
		text(c,Rect2(46,78,528,151),"%s   Резонатор    ·    %s   Залп, удерживайте для серии\n%s   Ковырялка    ·    Tab   Показать точки и проходы\nI   Сумка    ·    J   Журнал    ·    M   Карта    ·    B   Чертёж\nEsc   Отойти от крупного плана или убрать предмет\nИгра сохраняется после действия." % bindings,16,SOFT)
		button(c,Rect2(36,248,548,50),"Настройки",host.settings_menu)
	button(c,Rect2(36,310,548,50),"Сохранить и выйти в главное меню",host.return_to_menu)
	button(c,Rect2(36,372,548,50),"Остаться" if finale else "Продолжить",host.close_page,"primary")
