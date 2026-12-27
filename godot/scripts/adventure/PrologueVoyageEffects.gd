extends RefCounted
## Physical responses of the sail, winch and glass. The field owns all UI.
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const Crane := preload("res://scripts/adventure/VoyageCrane.gd")
const TRANSFER_SECONDS := Crane.DURATION
const HAND_SECONDS := 1.85
var host

func flash(item: AdventureItem, side:=0) -> void:
	var size := item.current_rect().size
	var center := size*0.5
	var radius := minf(size.x,size.y)*0.41
	if str(item.definition.item_id) in ["case","bow"]:
		var is_case := item.definition.item_id==&"case"
		var span := .19
		if is_case: span = .16 if host.at=="camp" else .205
		for dir in [-1,1]:
			if side!=0 and dir!=side: continue
			var lamp := center + Vector2(dir*size.x*span,0)
			_light(item,lamp,size.x*(0.15 if is_case else 0.16))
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
	# After the hit, carry the sling in front of devices placed on the deck.
	item.z_index = host.adventure.resonance_field().z_index + 1
	item.set_interaction_enabled(false)
	host.stage.plate.delivery = Crane.new()

func advance_load(crane: Crane, time: float) -> void:
	var item: AdventureItem = host.adventure.item_by_id(&"load")
	var bundle: AdventureItem = host.adventure.item_by_id(&"distant_bonnet")
	if not is_instance_valid(item) or not is_instance_valid(bundle): return
	if host._audio:
		for cue in [[.3,"weight"], [1.97,"wood"], [2.12,"pin"], [3.1,"latch"]]:
			if crane.seconds < cue[0] and time >= cue[0]:
				host._audio.play_material(cue[1])
	crane.pose(time)
	var release := smoothstep(Crane.RELEASE - .06, Crane.RELEASE + .12, time)
	if release < 1:
		var pivot := Vector2(item.current_rect().size.x * .5, 0)
		var origin := item.current_rect().position + pivot
		var offset := crane.eye * SceneUiContract.VIEW_RECT.size / Places.Camp.get_size() - Crane.HOOK
		item.rotation = crane.sway * .65
		item.scale = Vector2.ONE * crane.zoom * lerpf(1.0, .83, smoothstep(1.1, 1.85, time))
		item.position = origin + offset - (pivot * item.scale).rotated(item.rotation)
	item.modulate.a = 1.0 - smoothstep(.4, 1.0, release)
	if release > 0:
		# The net goes slack on contact. Its resting pose and contact shadow
		# persist on this deck until the teacher fits the bonnet to the sail.
		bundle.visible = true
		bundle.modulate.a = smoothstep(0.0, .6, release)
		var settle := .08 * sin(PI * smoothstep(Crane.RELEASE, Crane.RELEASE + .19, time))
		bundle.scale = Vector2(1 + .4 * settle, 1 - settle)
		bundle.position = Crane.LANDED.position + Crane.LANDED.size * Vector2(-.2 * settle, settle)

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
	# Powered stroke. The tail of the halyard is already on the drum.
	var rig: AdventureItem = host.adventure.item_by_id(&"winch")
	if not is_instance_valid(rig): return
	rig.create_tween().tween_method(_stroke.bind(true),0.0,1.0,.84).set_trans(Tween.TRANS_SINE)

func wind_by_hand(fixed: bool) -> void:
	var rig: AdventureItem = host.adventure.item_by_id(&"winch")
	if not is_instance_valid(rig): return
	var motion := rig.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if host._audio: host._audio.play_material("weight")
	motion.tween_method(_stroke.bind(false),0.0,1.0,1.42 if fixed else 1.02)
	if fixed:
		if host._audio: motion.tween_callback(host._audio.play_material.bind("latch"))
	else:
		motion.tween_interval(.18)
		motion.tween_method(_stroke.bind(false),1.0,0.0,.52)
		if host._audio: motion.tween_callback(host._audio.play_material.bind("blocked"))

func _stroke(progress: float, powered: bool) -> void:
	var rig: AdventureItem = host.adventure.item_by_id(&"winch")
	var crank: AdventureItem = host.adventure.item_by_id(&"crank")
	if not is_instance_valid(rig) or not is_instance_valid(crank): return
	var angle := TAU*progress
	rig.definition.effects.rig.angle = angle
	rig.definition.effects.rig.take = 1.0 if powered else progress
	if progress == 0.0 or progress == 1.0:
		crank.definition.effects.erase("angle")
	else:
		crank.definition.effects.angle = angle
	rig.queue_redraw()
	crank.queue_redraw()
