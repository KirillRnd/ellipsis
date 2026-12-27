extends "res://tests/lilac_journey.gd"

func assemble(path:String) -> void:
	var i := ["g","s","o"].find(path)
	await launch("z41",i+1)
	if stopped: return
	if not check(h.world.score(path)>=5,"пять решений "+path+" "+str(h.world.score(path))): return
	await capture("blue-bench-"+path)
	await drag(Vector2(256,555),Vector2(640,310))
	await click(527,550,"o154.left")
	await drag(Vector2(527,550),Vector2(493,310))
	await click(715,550,"o154.right")
	await drag(Vector2(715,550),Vector2(787,310))
	var p := Vector2(1011,467+84*i)
	if path=="g":
		await drag(Vector2(1011,551),Vector2(640,310))
		check(not h.world.recall("o154").has("key"),"не хватает серых")
	await drag(p,Vector2(640,310))
	if not check(h.world.recall("o154").get("key","")==path,"выбор перемычки "+path+" "+str(h.world.recall("o154"))): return
	await click(774,315,"o155")
	check(not h.world.recall("o154").has("key"),"временная примерка")
	await drag(p,Vector2(640,310))
	await place(546,310)
	await place(734,310)
	await shoot()
	if not check(h.world.recall("o154").has("seen") and h.world.reward(5)=="","только примерка"): return
	await drag(Vector2(597,328),Vector2(667,328))
	await read_comment()
	await capture("blue-aligned-"+path)
	await shoot()
	check(h.world.reward(5)==path and not h.world.has_fact("item:Путевой усилитель"),"выбран, ещё лежит")
	await back()
	await door("z41")
	await click(618,315,"o157")
	await read_comment()
	check(h.world.has_fact("item:Путевой усилитель"),"снять со стенда")
	await back()
	await insert(h.model.EDGES[path],Vector2(307,289))
	await key(KEY_B)
	await capture("blue-insert-"+path)
	await key(KEY_ESCAPE)
	check(path in h.world.blueprint().edges,"установлен на чертеже")
	var copy := Checkpoint.World.new()
	check(copy.load_data() and copy.restore_state(h.world.save_state()) and copy.reward(5)==path and path in copy.blueprint().edges,"восстановить "+path)

func _run() -> void:
	for path in ["g","s","o"]:
		await assemble(path)
		if stopped: break
		await reset_session()
	await finish()
