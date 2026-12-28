extends "res://tests/last_road.gd"
## Один новый профиль. Вплоть до титров входы только через меню и игровые переходы.
## Предыдущие развороты сохраняем рядом с тестовым слотом, чтобы повторять развилки.

func _milestone(label:String) -> bool:
	if stopped or failures: return false
	var record:=progress.slot_save_path(1)
	var copy:=progress.save_directory.path_join(label+".cfg")
	if not _check(FileAccess.file_exists(record) and DirAccess.copy_absolute(record,copy)==OK,"сохранение "+label):
		return false
	print("Прохождение ",label," · ",checks," · ",dialog_lines," · ",progress.save_directory)
	return true

func _choose_slot() -> void:
	await wait(6)
	await _click(current_scene._play.get_global_rect().get_center())
	await wait(6)
	await _click(current_scene._slot_buttons[0].get_global_rect().get_center())
	await wait(5)

func _menu() -> void:
	continuous_profile=true
	menu=root.get_node("Settings")
	var saved:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("from="): saved=arg.trim_prefix("from=")
	progress.save_directory="user://qa/through/"+str(Time.get_unix_time_from_system()).replace(".","-")
	if not _check(DirAccess.make_dir_recursive_absolute(progress.save_directory)==OK,"личный каталог теста"): return
	if saved!="":
		if not _check(saved.begins_with("user://qa/through/") and not ".." in saved and DirAccess.copy_absolute(saved,progress.slot_save_path(1))==OK,"копия игрового сохранения"): return
	progress.persistence_enabled=true
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await scene_changed
	await _choose_slot()
	if saved!="":
		h=current_scene
		await speak()
		return
	game=current_scene
	if not _check(game is PrologueFourRooms and progress.active_slot==1,"начало в доме"): return
	print("Прохождение с главного меню · ",progress.save_directory)
	await _voyage()
	if failures: return
	if full_read: print("Пролог · реплик после окончания печати ",prologue_lines)
	h=current_scene
	_track()
	_milestone("arrival")

func _across() -> void:
	var solo:bool="solo" in OS.get_cmdline_user_args()
	var explore:bool="explore" in OS.get_cmdline_user_args()
	if h.active_id=="ferry":
		await start("o" if solo else "g")
		if not _milestone("street"): return
	if h.active_id=="port":
		if not solo: await treasure("g")
		if stopped: return
		await sea("o" if solo else "g")
		if stopped: return
		await light()
		if not _milestone("lilac"): return
	if h.active_id=="beacon":
		await entrance()
		if not stopped: await through_fire()
		if not stopped:
			if solo: await bridge()
			else: await parade()
		if stopped: return
		await door("town")
		if not _milestone("town"): return
	if h.active_id=="town":
		if explore and not h.world.has_fact("result:L3"):
			await heirs("g")
			if not stopped: await decide("g")
			if stopped: return
			await door("town")
			if not _milestone("garden"): return
		await door("iout")
		await click(241,329,"o143")
		await speak()
		if stopped: return
		await visit()
		if not _milestone("model"): return
	if h.active_id=="hub":
		if explore: await _detours()
		if stopped: return
		await door("district")
		await door("quay")
		await three("WEN" if explore else ("NEW" if solo else "EWN"))
		if not _milestone("orders"): return
	if h.active_id=="district":
		await door("road")
		await to_the_stone()
		if not _milestone("stone"): return
	if h.active_id=="line":
		var args:=OS.get_cmdline_user_args()
		if solo:
			for key in ["P1/R1","P2/B1","P3/P1","P4/R1","L3/K1","L4/P1","L5/P1","L6/P1"]:
				check(not h.step(key),"без дополнительного дела "+key)
			check(h.model.s.amp==["","","",""],"Чертёж без усилителей")
		var mode:=3 if "race" in args else (2 if "grey" in args else 1)
		if mode==3:
			await board()
			await race()
		else:
			await patrol()
			await formation(mode==1)
		if not _milestone("tower"+str(mode)): return
	if h.active_id in ["line","bridge","start"]:
		var branch:=2 if h.active_id=="bridge" else (3 if h.active_id=="start" else 1)
		await door("d09/entry")
		await observatory(branch)
		if not _milestone("light"+str(branch)): return
	if check(h.active_id=="d09/entry" and h.world.cleared("d09/B1"),"дверь за мостом"):
		await homeward()
		_milestone("credits")

func _detours() -> void:
	if not h.world.received("L4"):
		await door("district")
		await reach_boat()
		if not stopped: await high_water()
		if stopped: return
		await door("district")
		await door("hub")
		if not _milestone("mill"): return
	if not h.world.received("L5"):
		await door("war")
		await _two_helms()
		if stopped: return
		await door("district")
		await door("hub")
		if not _milestone("heirs"): return
	if not h.world.received("L6"):
		await door("district")
		await door("cat")
		await _climb()
		if not stopped: await _open_sky()
		if stopped: return
		await door("district")
		await door("hub")
	# Никаких лабораторных входов. Даём Варну победить, уходим и спускаемся снова.
	if not h.step("P3/P5"):
		if not _milestone("before_well"): return
		await _swap_spare("Ф")
		await door("d07/entry")
		await _approach()
		if not stopped: await _encounter()
		if not stopped: await _combat()
		if not stopped: await _silence()
		if not stopped: await _swap_spare("С")
		if not _milestone("well"): return
	for n in range(1,7):
		check(h.world.received("L%d" % n),"подарок на руках L%d" % n)
	check(h.world.player_maximum()==30 and h.world.lens_count()==3,"линза из трёх осколков")
	check(h.world.has_fact("item:"+CENTER),"винтовка Варна разобрана")
	if h.world.blueprint().center=="":
		await insert("Вставка Варна",Vector2(392,346))
		check(h.world.blueprint().center=="varn","поставить добытую вставку в центр Чертежа")
	if not h.step("P3/T1"):
		await door("z25")
		await click(820,411,"o263")
		await speak()
		if not check(h.step("P3/T1"),"Тиу зачеркивает вторую строку"): return
		await capture("blue-cross-out")
		await back()
	_milestone("six")

func _swap_spare(color:String) -> void:
	if h.model.s.tri[2]==color: return
	await key(KEY_B)
	var cards: Array = h.settings._blueprint_card_entries
	if not check(cards.size()==1,"один свободный прибор перед походом"): return
	await drag(cards[0].rect.get_center(),Vector2(564,442),true)
	await key(KEY_ESCAPE)
	check(h.model.s.tri[2]==color,"переставить прибор перед выходом")

func _run() -> void:
	await _menu()
	if not failures: await _across()
	if not failures: print("Непрерывный маршрут ",visited.keys())
	await finish()
