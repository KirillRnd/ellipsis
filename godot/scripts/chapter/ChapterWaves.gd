extends RefCounted
## Room-specific receivers for the prologue Adventure field. Each emission
## keeps its own contacts. A new volley never cancels a front in flight.
signal receiver_touched(id: String, kind: String)

const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")
const R := Rules.RESONATOR_EFFECT_RADIUS
const SPEED := Rules.WAVE_STEP_DISTANCE / Rules.METRONOME_PERIOD
const SNAP := Rules.SNAP_STEP
const Equipment := preload("res://scripts/chapter/ChapterEquipment.gd")
var adventure: Adventure
var instruments: Array[ResonatorInstance] = []
var balls := []
var ghost := {}
var rays := []
var partial := {}
var feedback := {}
var contacts := 0
var cursor := 0
var board := SceneUiContract.ADVENTURE_PLACEMENT_RECT
var prepared := []
var prepared_ids: Array[StringName] = []

func bind(scene: Adventure) -> void:
	adventure = scene
	adventure.routed_input = true

func clear() -> void:
	adventure.set_volley_down(false)
	adventure.resonance_field().clear_temporary_setup()
	adventure.select_resonator_slot(0)
	balls.clear()
	ghost.clear()
	cursor = 0
	cancel()
	feedback.clear()
	partial.clear()

func cancel() -> void:
	adventure.set_volley_down(false)
	rays.clear()

# One world location can contain a separate close-up with its own field.
func device_key(room_id: String) -> String:
	return room_id

func restore(room: Dictionary, s: Dictionary, frame := SceneUiContract.VIEW_RECT) -> void:
	prepared = s.tri.duplicate()
	prepared_ids = Equipment.resolved_ids(prepared, s.get("vertex_ids", []), s.get("bag", []))
	instruments.clear()
	for id in prepared_ids:
		instruments.append(Equipment.instance(id))
	mount({"id":room.id, "ui_id":str(room.disc), "title":room.name, "field_rect":frame},s)
	update_gear(s)

# The kit can be incomplete during the voyage. Keep actual player instruments
# in FIFO order, never the companion at the helm or a wave still in flight.
func mount(config: Dictionary, s: Dictionary) -> void:
	cancel()
	partial.clear()
	feedback.clear()
	var field := config.duplicate()
	field.erase("background")
	field.external_background = true
	adventure.configure_playable_scene(field, instruments)
	board = adventure.resonance_field().placement_rect
	var prev: Dictionary = s.get("devices", {}).get(device_key(config.id), {})
	ghost = prev.get("ghost", {}).duplicate()
	var count := instruments.size()
	cursor = int(prev.get("cursor",0)) % maxi(1, count)
	# v9 snapshots were ordered by vertex, not always by placement time.
	var saved: Array = prev.get("balls", [])
	for offset in count:
		var idx := (cursor + offset) % count
		for b in saved:
			if int(b.i) == idx:
				adventure.resonance_field().place(instruments[idx], b.p)
	adventure.select_resonator_slot(cursor)
	_read_field()

func _read_field() -> void:
	balls.clear()
	for entry in adventure.resonance_field().queue_entries():
		var i := instruments.find(entry.instance)
		if i >= 0:
			balls.append({"p":entry.position,"i":i,"c":prepared[i]})
	cursor = adventure.selected_slot()

func update_gear(s: Dictionary) -> void:
	if ghost.is_empty(): return
	var edge: int = s.get("amp",[]).find("Вставка из галереи")
	if edge < 0 or ghost.i not in [edge,(edge+1)%3]:
		ghost = {}
		remember(s)
	else:
		ghost.c = s.tri[ghost.i]

func remember(s: Dictionary) -> void:
	if not s.has("devices"): s.devices = {}
	s.devices[device_key(s.room)] = {"balls":balls.duplicate(true), "cursor":cursor, "ghost":ghost.duplicate()}

## null means ignored input. Only a real placement clears the held item.
func place(p: Vector2, s: Dictionary) -> Variant:
	if adventure.resonance_field().physical_pairs and adventure._place_cooldown > 0.0:
		return null
	if not board.has_point(p):
		return "Слишком близко к краю."
	var old := {}
	var edge: int = s.get("amp",[]).find("Вставка из галереи")
	for b in balls:
		if b.i == cursor and edge >= 0 and cursor in [edge, (edge+1)%3]: old = b
	if not adventure.place_selected_resonator(p):
		return null
	if not old.is_empty(): ghost = old
	_read_field()
	remember(s)
	return ""

func emitted(fronts: Array[Dictionary], model) -> void:
	if rays.is_empty():
		contacts = 0
		partial.clear()
	var amp: Array = model.s.amp
	var sources := []
	for front in fronts:
		for i in instruments.size():
			if instruments[i].resonator_instance_id == front.resonator_instance_id:
				sources.append({"p":front.origin,"i":i,"c":prepared[i]})
	var count := sources.size()
	if not ghost.is_empty():
		sources.append(ghost)
		ghost = {}
		remember(model.s)
	var limit := R*2 if amp[3] == "Вставка Варна" else R
	var edge: int = amp.find("Вставка из ниши")
	for b in sources.duplicate():
		if edge < 0 or b.i not in [edge,(edge+1)%3]: continue
		var p: Vector2 = b.p
		for mirror in [Vector2(2*board.position.x-p.x,p.y), Vector2(2*board.end.x-p.x,p.y),
				Vector2(p.x,2*board.position.y-p.y),Vector2(p.x,2*board.end.y-p.y)]:
			sources.append({"p":mirror,"i":b.i,"c":b.c})
	var hits := []
	for x in model.room().items:
		if not x.has("wave") and not x.has("pair"):
			continue
		var arrivals := []
		var q := Vector2(x.target[0],x.target[1])
		for z in sources:
			var dist := q.distance_to(z.p)
			if dist > R:
				continue
			arrivals.append({"c":z.c,"i":z.i,"d":dist})
			if limit > R:
				arrivals.append({"c":z.c,"i":z.i,"d":2*R-dist})
		var pair := INF
		var single := INF
		for a in arrivals:
			if x.get("wave","") in ["любая",a.c]:
				single = minf(single,a.d)
			for b in arrivals:
				if a.i == b.i or x.get("pair","") not in [a.c+"+"+b.c,b.c+"+"+a.c]:
					continue
				var contact_edge: int = a.i if (a.i+1)%3 == b.i else b.i
				var width := SNAP * (1.5 if amp[contact_edge]=="Вставка Крона" else 1.0)
				if absf(a.d-b.d) <= width:
					pair = minf(pair,maxf(a.d,b.d))
		if pair==INF and single==INF and x.has("pair"):
			for a in arrivals:
				if a.c in x.pair:
					hits.append({"id":x.id,"d":a.d,"verb":"partial"})
		if pair < INF or single < INF:
			hits.append({"id":x.id,"d":pair if pair < INF else single,"verb":"pair" if pair < INF else "wave"})
	hits.sort_custom(func(a,b):return a.d < b.d)
	rays.append({"source":fronts[0],"d":0.0,"hits":hits,"limit":limit,"sources":sources,"native":count,"cascade":false})

func advance(delta: float) -> Array:
	var due := []
	for id in feedback.keys():
		feedback[id] -= delta
		if feedback[id] <= 0: feedback.erase(id)
	for shot in rays.duplicate():
		# Use the actual front until it expires. Only the return from the central
		# insert continues after the end of the underlying outward wave.
		var age := float(shot.source.age)
		shot.d = minf(R,float(shot.source.extent)) if age < Rules.RESONATOR_WAVE_LIFETIME and shot.d < R else maxf(R,shot.d+delta*SPEED)
		while not shot.hits.is_empty() and shot.hits[0].d <= shot.d:
			var hit: Dictionary = shot.hits.pop_front()
			if hit.verb=="partial":
				partial[hit.id] = true
				feedback[hit.id] = .42
			else:
				if hit.id=="town.02": shot.cascade = true
				if hit.id=="town.05" and not shot.cascade: continue
				due.append(hit)
				contacts += 1
				partial.erase(hit.id)
				feedback[hit.id] = 1.2
			# Physical contact can repeat even when the story has already advanced.
			receiver_touched.emit(hit.id, hit.verb)
		if shot.d >= shot.limit: rays.erase(shot)
	return due

func paint(c: Control, offset: Vector2) -> void:
	# The shared field draws all physical instruments, outgoing waves and resonances.
	for shot in rays:
		var dist := R - absf(R-shot.d)
		if dist <= 0: continue
		for i in range(0 if shot.d >= R else shot.native,shot.sources.size()):
			var ray: Dictionary = shot.sources[i]
			var color: Color = ResonanceCatalog.color_spec(1 if ray.c == "С" else 0).color
			c.draw_arc(ray.p-offset,dist,0,TAU,100,Color(color,.35),7,true)
			c.draw_arc(ray.p-offset,dist,0,TAU,100,color,2,true)
	if not ghost.is_empty():
		var tex := ResonatorVisualCatalog.texture_for_instance(instruments[ghost.i])
		var span := ResonatorVisualCatalog.WORLD_KEYPOINT_SPAN * adventure.resonance_field().instrument_scale
		c.draw_texture_rect(tex,ResonatorVisualCatalog.rect_for_keypoint_span(tex,ghost.p-offset,span),false,Color(1,1,1,.4))
