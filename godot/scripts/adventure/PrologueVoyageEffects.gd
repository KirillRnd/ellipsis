extends RefCounted
## Physical responses of the sail, winch and glass. The field owns all UI.
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
var host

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
	var bounds := SceneUiContract.VIEW_RECT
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
