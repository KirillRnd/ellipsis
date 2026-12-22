extends RefCounted
## Physical responses of the sail, winch and glass. The field owns all UI.
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const TRANSFER_SECONDS := 1.65
var host

func flash(item: AdventureItem, side:=0) -> void:
	var size := item.current_rect().size
	var center := size*0.5
	var radius := minf(size.x,size.y)*0.41
	if str(item.definition.item_id) in ["case","bow"]:
		var is_case := item.definition.item_id==&"case"
		for dir in [-1,1]:
			if side!=0 and dir!=side: continue
			var lamp := center + Vector2(dir*size.x*(.23 if is_case else .19),0)
			_light(item,lamp,size.x*(0.135 if is_case else 0.16))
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
	glow.z_index = 1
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
	var pivot := Vector2(item.current_rect().size.x*0.5, 0)
	var origin := item.position + pivot
	# After the hit, carry the sling in front of devices placed on the deck.
	item.z_index = host.adventure.resonance_field().z_index + 1
	var swing := func(f: float) -> void:
		var turn := smoothstep(0.0, .56, f) - smoothstep(.64, 1.0, f)
		var offset: Vector2 = host.stage.plate.swing_crane(turn)
		item.rotation = -.12*sin(turn*TAU)
		item.position = origin + offset - pivot.rotated(item.rotation)
		item.modulate.a = 1.0 - smoothstep(.54, .64, f)
	item.create_tween().tween_method(swing,0.0,1.0,TRANSFER_SECONDS)

func fill_sail() -> void:
	# Both launches pull the very same canvas taut. Leave the mast, the
	# gangway, the rope and the visible part of the sky in their own layers.
	var sail: AdventureItem = host.adventure.item_by_id(&"yard")
	if not is_instance_valid(sail): return
	var t := sail.create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(sail,"scale:y",1.55,.32).set_ease(Tween.EASE_OUT)
	t.tween_property(sail,"scale:y",1.18,.25)
	t.tween_property(sail,"scale:y",1.38,.18)
	if host.at == "ship":
		t.tween_property(sail,"scale:y",1.0,.25)
	if host._audio: host._audio.play_material("cloth")

func turn_winch() -> void:
	# The crank rotates about the square shank, including on the idle stroke.
	var crank:AdventureItem = host.adventure.item_by_id(&"crank")
	if not is_instance_valid(crank) or crank.definition.texture == null: return
	var pivot := Vector2(.85,.20)*crank.current_rect().size
	var origin := crank.current_rect().position
	var roll := func(rad:float) -> void:
		crank.rotation = rad
		crank.position = origin+pivot-pivot.rotated(rad)
	crank.create_tween().tween_method(roll,0.0,TAU,.84)
