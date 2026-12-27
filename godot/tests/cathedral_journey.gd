extends "res://tests/azure_journey.gd"

## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/cathedral_journey.gd
## Подготовлен только первый экран каждого маршрута. Резонансы, выбор
## предмета, лестница, ходы на модели и бои проходят через игровой ввод.


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for id in ["cat","glass","d06/entry","d06/A1","d06/A2","d06/A3","d06/lift","d06/A4","d06/A5","d06/nest",
			"z09","z37","z38","z39","d06/rose","d06/mould","d06/outside","d06/down"]:
		var saved := Checkpoint.snapshot(id,2)
		if saved.is_empty():
			push_error("Нет входа "+id)
			quit(1)
			return
	var paths := ["climb","o","model","s","pry","return"]
	for path in paths:
		if paths.any(func(x):return x in args) and path not in args: continue
		match path:
			"climb": await _climb()
			"o": await _open_sky()
			"model": await _model()
			"s": await _measure()
			"pry": await _loosen()
			"return": await _shards(true)
		if stopped: break
		await reset_session()
	await finish()


func _resume() -> void:
	if stopped: return
	var memo: Dictionary = h.world.save_state().local
	var id: String = h.active_id
	var count: Dictionary = h.world.save_state().survivors
	change_scene_to_file(Checkpoint.SCENE)
	await scene_changed
	h = current_scene
	await wait(5)
	check(h.active_id==id and not h._load_failed and h.world.save_state().survivors==count and h.world.save_state().local==memo,"загрузка "+id)


func _walk_board(driver:Pilot,p:Vector2) -> void:
	for i in 235:
		if driver.won or not is_instance_valid(driver.trial) or driver.trial.player.position.distance_to(p)<14: break
		driver.move(p)
		await process_frame
	driver.release()
	await process_frame


func _traverse(n:int) -> void:
	if not check(h.active_id=="d06/A%d"%n and is_instance_valid(h.trial),"ярус "+str(n)): return
	var fight = h.trial
	var driver := Pilot.new(fight)
	match n:
		1:
			driver.click(Vector2(577,402),MOUSE_BUTTON_RIGHT)
			await wait(2)
			check(fight.field.placed_count()==0,"прибору нужна опора")
			await _walk_board(driver,Vector2(432,367))
			await _walk_board(driver,Vector2(432,277))
			await capture("cat-shadow")
			await _walk_board(driver,Vector2(752,277))
			await _walk_board(driver,Vector2(752,370))
		2:
			await _walk_board(driver,Vector2(481,368))
			await wait(49)
			await capture("cat-cross")
			check(fight.player.position.x>610,"площадка над пустотой")
		3:
			await _walk_board(driver,Vector2(586,468))
			await _walk_board(driver,Vector2(586,244))
		4:
			await _walk_board(driver,Vector2(209,281))
			await capture("cat-weights")
			await _walk_board(driver,Vector2(856,281))
			await _walk_board(driver,Vector2(856,368))
		5:
			for p in [Vector2(812,276),Vector2(905,280),Vector2(854,372)]:
				driver.click(p,MOUSE_BUTTON_RIGHT)
				await wait(19)
			driver.mouse(Vector2(875,364),MOUSE_BUTTON_LEFT,true)
			for i in 1020:
				if not fight._active: break
				if i==46: await capture("cat-wings")
				await process_frame
			driver.release()
			if not check(driver.won and fight.board.displaced>0,"Хозяйка вернулась к гнезду"): return
	if not driver.won: await _walk_board(driver,fight.board.passage)
	if not driver.won:
		check(false,"переход с балки %d, позиция %s"%[n,fight.player.position])
		return
	for i in 65:
		if not is_instance_valid(fight): break
		await process_frame
	await wait(5)
	check(h.world.cleared("d06/A%d"%n),"ярус пройден "+str(n))
	await speak()


func _climb() -> void:
	await launch("cat",4)
	if stopped: return
	await capture("cat-court")
	await click(300,474,"o240")
	await speak()
	if not check(h.step("L6/P1"),"окно мастера"): return
	await click(300,474,"o240")
	await speak("vault/window")
	await click(300,474,"o240")
	await speak("vault/ribs")
	await place(161,556)
	await place(412,560)
	await place(541,283)
	await shoot(65)
	check(h.view.cathedral.nave.pulse>0,"отозвались вкрапления в камне")
	await door("d06/entry")
	await click(644,251,"o299")
	await read_comment()
	await wait(27)
	await capture("cat-ledge")
	await door("cat")
	await door("d06/entry")
	await door("d06/A1")
	for i in range(1,4):
		if stopped: return
		await _traverse(i)
	check(h.active_id=="d06/lift" and not h.step("L6/K1"),"к лестнице без розы")
	await capture("cat-lift")
	check(not h.canvas.exits.has("glass"),"лестница ещё наверху")
	await click(193,635,"o248")
	await wait(15)
	await capture("cat-half-ladder")
	await wait(32)
	await capture("cat-ladder")
	check(h.step("L6/P2") and h.canvas.exits.has("glass"),"лестница опущена")
	await _resume()
	await door("d06/A4")
	await _traverse(4)
	await _traverse(5)
	check(h.active_id=="d06/nest","гнёзда после пяти арен")
	await wait(53)
	await capture("cat-nest")
	await door("z09")
	await capture("cat-chicks")
	await click(957,332,"o249")
	await read_comment()
	check(h.step("L6/K09") and not h.step("pickup/o250"),"оставили осколки и птенцов")
	await back()
	await door("d06/A5")
	await capture("cat-roost")
	check(not is_instance_valid(h.trial) and not h.canvas.exits.has("d06/rose"),"Хозяйка у гнезда, прививка пока недоступна")
	await door("d06/A4")
	await capture("cat-still")
	check(not is_instance_valid(h.trial),"грузы не перекрывают путь назад")
	await door("d06/lift")
	await capture("cat-once")
	check(h.canvas.exits.has("glass"),"готовый спуск на месте")


func _open_sky() -> void:
	await launch("d06/nest",4)
	await door("z09")
	await back()
	await door("d06/outside")
	await click(341,331,"o251")
	await read_comment()
	await capture("cat-outside")
	if not check(h.step("L6/O1") and not h.canvas.exits.has("d06/down"),"вековые гнёзда"): return
	await key(KEY_E)
	await click(590,433,"o260.0")
	await wait(17)
	if not check(not h.step("L6/O2") and h.world.recall("o260").size()==1,"первый штырь"): return
	await _resume()
	await key(KEY_E)
	await click(934,430,"o260.1")
	await wait(19)
	await capture("cat-pins")
	if not check(h.step("L6/O2") and not h.canvas.exits.has("d06/nest"),"оба штыря"): return
	await door("d06/down")
	await capture("cat-top")
	await click(985,239,"o261")
	await wait(30)
	await capture("cat-turning")
	await wait(55)
	await capture("cat-ground")
	await door("cat")
	if not check(h.step("L6/O3") and not h.step("L6/O4"),"площадок нет"): return
	for i in 5:
		await click([533,539,555,569,581][i],[35,150,227,284,334][i],"o262.%d.0"%i)
	await capture("cat-finials")
	await click(1008,634,"o262.stones")
	await click(812,646,"o262.planks")
	await speak()
	if not check(h.step("L6/33"),"синие полосы доходят до неба"): return
	await wait(36)
	await capture("cat-freedom")
	await wait(95)
	await capture("cat-church")
	await _keepsake("o")


func _keepsake(path:String) -> void:
	if stopped: return
	var score: int = h.world.score(path)
	check(h.world.has_fact("result:L6:"+path) and not h.world.received("L6"),"решение отдельно от подарка")
	await door("district")
	await door("cat")
	await _resume()
	await click(300,474,"o240")
	await speak()
	check(h.world.received("L6") and h.voice.routes.heard("keepsake/L6"),"подарок каменщика")
	await _resume()
	await click(300,474,"o240")
	await speak()
	check(h.world.received("L6") and h.world.score(path)==score,"не получить второе очко")
	await click(630,401,"o241")
	await speak()
	check(h.step("L6/P3") and h.canvas.exits.has("road"),"последний взгляд и выход")


func _level() -> void:
	await drag(Vector2(1124,424),Vector2(336,578))
	await drag(Vector2(1124,424),Vector2(640,579))
	await read_comment()
	await capture("cat-rim")
	for i in 3:
		await click(336+304*i,[249,294,257][i],"o254.w"+str(i))
	await read_comment()
	await wait(18)
	await capture("cat-level")
	check(h.step("L6/S1") and not h.step("L6/S2"),"любой камень такого размера")


func _stitch(x:float,y:float) -> void:
	await place(184,551)
	await place(x-129,y)
	await place(x+129,y)
	await shoot(91)


func _model() -> void:
	await launch("z38",2)
	await capture("cat-before")
	await _level()
	await take_second()
	for i in [1,2,0]:
		var x: int = 336+304*i
		var y: int = [343,396,353][i]
		await drag(Vector2(152,426),Vector2(x,y))
		await wait(15)
		if not check(h.world.recall("o252").shard==i,"осколки на узле "+str(i)): return
		await _stitch(x,y)
		if not check(i in h.world.recall("o252").joined,"стык "+str(i)): return
		await capture("cat-sewn"+str(i))
	check(h.step("L6/G1") and h.step("L6/S1"),"оба опыта, нет выбора")
	await back()
	await door("z39")
	check("L6/S2" in h.world.available_events(),"заказ ещё доступен")
	await back()
	await door("d06/lift")
	await door("d06/A4")
	await door("d06/A5")
	await door("d06/rose")
	await door("d06/A5")
	await door("d06/rose")
	await capture("cat-heights")
	await click(446,345,"o255.0.0")
	await read_comment()
	if not check(not h.step("L6/G2"),"средний сросся первым"): return
	await click(526,185,"o255.1.0")
	if not check(h.step("L6/G2"),"прививка на камне"): return
	await _stitch(639,152)
	await capture("cat-healed")
	if not check(h.step("L6/G3"),"по арке пешком"): return
	await door("cat")
	await wait(62)
	await speak()
	await capture("cat-living")
	await _keepsake("g")


func _shards(broken:bool) -> void:
	await launch("d06/nest",4)
	await door("z09")
	await click(331,334,"o250")
	await read_comment()
	check(h.world.has_fact("item:Осколки"),"взять стекло")
	await back()
	await door("d06/A5")
	await door("d06/A4")
	await door("d06/lift")
	await door("glass")
	await capture("cat-yard")
	await click(500,448,"o242")
	await speak()
	await place(232,493)
	await place(461,264)
	await place(931,381)
	await shoot(91)
	if not check(h.view.cathedral.light.shoots.has("o244"),"стекло откликнулось"): return
	await door("z37")
	await capture("cat-flowers")
	await click(254,534,"o244.latch0")
	await click(667,534,"o244.latch1")
	await drag(Vector2(254,354),Vector2(667,354))
	await wait(9)
	await capture("cat-both")
	await wait(22)
	await speak()
	if not check(h.world.recall("o244").has("demo"),"в чужой оправе"): return
	await click(1031,354,"o245")
	await wait(21)
	if not check(h.world.has_fact("item:Роза"),"маленькая роза"): return
	if broken:
		await key(KEY_E)
		await click(1031,354,"o247")
	else:
		await click(1031,472,"o246")
	await wait(12)
	await capture("cat-split" if broken else "cat-latch")
	await wait(42)
	await speak()
	if not check(h.step("L6/M1") and h.world.has_fact("bypass:L6/M1")==broken,"оправа и осколок"): return
	await back()
	await door("z38")
	await drag(Vector2(152,426),Vector2(336,343))
	await place(935,517)
	await place(661,536)
	await place(194,343)
	await key(KEY_SPACE)
	await wait(24)
	await capture("cat-reaching")
	await wait(88)
	if not check(h.view.cathedral.light.shoots.has("o253.left") and not h.step("L6/G1"),"одного Синего не хватает"): return
	if not broken: return
	await back()
	await door("cat")
	await door("district")
	await door("quay")
	await ferryboat()
	await take_second()
	await door("district")
	await door("cat")
	await door("glass")
	await door("z38")
	await _stitch(336,343)
	if not check(h.world.recall("o252").joined==[0],"оставленный росток сросся"): return
	await _resume()
	await _level()
	await back()
	await door("d06/lift")
	await door("d06/A4")
	await door("d06/A5")
	await door("d06/nest")
	await door("d06/outside")
	await click(341,331,"o251")
	await read_comment()
	check("L6/O2" in h.world.available_events(),"даже теперь можно снять леса")


func _measure() -> void:
	await _shards(false)
	if stopped: return
	await _level()
	await back()
	await door("z39")
	await capture("cat-sample")
	await click(321,237,"o258")
	await click(1188,209,"o257.raw.00")
	await read_comment()
	if not check(h.world.recall("o257").fits.is_empty(),"замок не подходит к основанию"): return
	for triple in [
			[Vector2(93,415),Vector2(1197,214),Vector2(900,432)],
			[Vector2(202,262),Vector2(909,245),Vector2(765,441)],
			[Vector2(321,237),Vector2(1096,257),Vector2(1011,463)],
			[Vector2(198,495),Vector2(755,281),Vector2(1148,490)]]:
		await drag(triple[0],triple[1])
		await click(triple[2].x,triple[2].y)
		if triple[0].x==202:
			await wait(16)
			await _resume()
			await capture("cat-templates")
	await read_comment()
	await wait(34)
	if not check(h.world.recall("o257").fits.size()==8 and not h.step("L6/S2"),"две партии"): return
	await capture("cat-pair")
	await drag(Vector2(937,144),Vector2(937,353))
	await wait(9)
	await capture("cat-swap")
	await wait(22)
	if not check(h.world.recall("o257").swap==2,"поменяли замки"): return
	await click(947,157)
	await read_comment()
	await capture("cat-seam")
	if not check(h.world.recall("o257").checked,"швы сошлись"): return
	await click(979,606,"o257.dispatch")
	await wait(35)
	if not check(h.step("L6/S2") and not h.world.has_fact("bypass:L6/S2"),"четыре цеха"): return
	await back()
	await _operate()


func _loosen() -> void:
	await launch("z39",4)
	await key(KEY_E)
	await click(321,237,"o258")
	await wait(13)
	await capture("cat-strike")
	await wait(44)
	await speak()
	if not check(h.world.has_fact("bypass:L6/S2") and h.voice.routes.heard("vault/strike"),"четыре образца"): return
	await capture("cat-empty")
	await back()
	await door("d06/lift")
	await door("d06/A4")
	check(h.canvas.exits.has("d06/mould") and not h.canvas.exits.has("d06/A5"),"путь к противовесам")


func _operate() -> void:
	await door("d06/lift")
	await door("d06/A4")
	check(h.canvas.exits.has("d06/mould") and not h.canvas.exits.has("d06/A5"),"путь к противовесам")
	await door("d06/mould")
	await capture("cat-cart")
	await drag(Vector2(1178,197),Vector2(1178,366))
	await wait(64)
	await capture("cat-lock")
	await _resume()
	await click(103,201,"o259.left")
	await wait(39)
	await drag(Vector2(296,437),Vector2(559,438))
	await wait(45)
	await capture("cat-rails")
	await click(1176,211,"o259.right")
	await wait(62)
	await speak()
	if not check(h.step("L6/S3"),"второй пролёт"): return
	await wait(84)
	await capture("cat-tilt")
	await wait(79)
	await capture("cat-row")
	await door("cat")
	await wait(62)
	await speak()
	await capture("cat-cart-stop")
	if not check(h.step("L6/32"),"куда угодно"): return
	await _keepsake("s")
