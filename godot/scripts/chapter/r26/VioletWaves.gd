extends "res://scripts/chapter/ChapterWaves.gd"
## Receivers sample the same front and arc that were shown by Adventure.
## The membrane holds a genuine discharge for three beats, even across volleys.
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
const InstrumentWaves := preload("res://scripts/chapter/r26/combat/InstrumentWaves.gd")
const Inlay := preload("res://scripts/chapter/r26/combat/Inlay.gd")
var targets: Dictionary
var physics := InstrumentWaves.new(false)
var screen := ""
var engravings := false
var results: Dictionary
var last_volley := -1
var traces := {}
const HOLD := Rules.METRONOME_PERIOD
const KNOT_HOLD := 3.0 * Rules.METRONOME_PERIOD
var knot_seconds := {}
# A receiver is as wide as its glass. Two windows on the ferry share a drive.
const FACES := {"ferry.02":30.0,"o061":Places.KNOT_RADIUS,"o062":Places.KNOT_RADIUS,
	"telescope":22.0,"regalia":43.0,"upper_road":41.0,"loop":17.0,"o116":32.0,"o145":27.0,
	"o190":32.0,"race_marks":17.0,"square":19.0,"star":15.0,
	"o223":57.0,"o224":57.0,"o233":77.0,"o233.edge":64.0,
	"o241":62.0,"o244":58.0,"o253.left":53.0,"o253.middle":53.0,"o253.right":53.0,"o256":76.0,
	"o159":73.0,"past":76.0,"o208":59.0,"o218":68.0,
	"o133":49.0,"o136":48.0,"o137":48.0,"o139":32.0,"o140":32.0,
	"o022":103.0,"o023":103.0,"o018.glass":72.0,"o150":91.0,"o161":42.0,
	"o178":68.0,"windrose":66.0,"keel":70.0,"traffic":47.0,"o156":78.0}

func device_key(room_id: String) -> String:
	return "breakwater/views" if room_id=="breakwater" and engravings else room_id

func restore(room: Dictionary, s: Dictionary, frame := SceneUiContract.VIEW_RECT) -> void:
	# The charge belongs to the tissue, not to the devices. Recalling the
	# instruments in place is allowed. Leaving the room resets the puzzle.
	knot_seconds.clear()
	screen = room.id
	results = s.results
	targets = Places.TARGETS.get(device_key(screen),Places.Lands.targets(screen))
	var field := adventure.resonance_field()
	field.physical_pairs = true
	field.instrument_scale = frame.size.x / SceneUiContract.VIEW_RECT.size.x
	if field._runtime != physics:
		field._runtime.finish_async_work()
		field._runtime = physics
		physics.glass = Inlay.new()
		physics.glass.show_behind_parent = true
		field.add_child(physics.glass)
	super.restore(room,s,frame)

func update_gear(s: Dictionary) -> void:
	physics.configure(prepared_ids, s.amp, board)
	if not ghost.is_empty() and not physics.applies(int(ghost.i), InstrumentWaves.COPY):
		ghost = {}
		remember(s)
	_preview()

func _preview() -> void:
	physics.echo = {}
	if ghost.is_empty(): return
	ghost.c = prepared[ghost.i]
	physics.echo = instruments[ghost.i].runtime_spec(-10 - int(ghost.i), ghost.p, 0.0, &"player")

func place(p: Vector2, s: Dictionary) -> Variant:
	var old := {}
	if physics.applies(cursor, InstrumentWaves.COPY):
		for ball in balls:
			if ball.i == cursor: old = ball
	var response: Variant = super.place(p,s)
	if response is String and response.is_empty() and not old.is_empty():
		ghost = old
		_preview()
	return response

func cancel() -> void:
	traces.clear()
	super.cancel()

func paint(c: Control, offset: Vector2) -> void:
	super.paint(c,offset)
	# A fading image of the last real arcs, including misses, helps align
	# the next volley. A trace never participates in a receiver check.
	for trace in traces.values():
		var power := smoothstep(0.0,HOLD,trace.life)
		var line := Transform2D(0.0,-offset) * (trace.path as PackedVector2Array)
		c.draw_polyline(line,Color("be73ff",.25*power),5,true)
		c.draw_polyline(line,Color("f7caff",.81*power),1.25,true)

func _remember_arcs(snap: Dictionary, delta: float) -> void:
	for key in traces.keys():
		traces[key].life -= delta
		if traces[key].life<=0: traces.erase(key)
	if not snap.get("safe_zones",[]).is_empty():
		traces.clear()
		return
	for group in snap.get("groups_by_type",{}).get("ff",[]):
		var edge := _edge(group)
		if edge<0 or group.first.volley_index!=group.second.volley_index: continue
		var path: PackedVector2Array = group.get("contact_path",PackedVector2Array())
		if path.size()>1: traces[edge] = {"life":HOLD,"path":path}

func emitted(fronts: Array[Dictionary], model) -> void:
	if fronts.is_empty(): return
	# Both lenses travel with the shutter. An empty recess has no receiver,
	# even on the first volley after loading the room from a save.
	if screen in ["z12","vh"] and model.world.has_fact("step:P2/K1"):
		targets = {} if screen=="z12" else {"o014":Places.TARGETS.vh.o014}
	if screen=="d01/gap" and model.world.has_fact("flag:membrane"):
		targets = {}
	# Образы за стеной и след переставленного прибора входят в тот же
	# физический залп. Ни отдельного рисунка, ни заочного попадания.
	if rays.is_empty():
		contacts = 0
		partial.clear()
	rays.append({"source":fronts[0], "fronts":fronts, "index":fronts[0].volley_index,
		"d":0.0, "sources":[], "native":physics.native_count, "struck":{}, "origins":{}, "ready":false,
		"birds":screen=="garden" and model.world.has_fact("flag:branches")})
	var refresh := not ghost.is_empty()
	ghost = {}
	if physics.exchange(adventure.resonance_field()):
		refresh = true
		_read_field()
	if refresh: remember(model.s)

func _trigger(shot: Dictionary, id: String, kind: String, due: Array) -> void:
	var token := id+kind
	if shot.struck.has(token): return
	shot.struck[token] = true
	if kind=="partial":
		if shot.struck.has(id+"pair") or knot_seconds.has(id): return
		partial[id] = true
		feedback[id] = 1.28 if id=="ferry.02" else .42
		if id=="ferry.02" and not results.has("ferry") and shot.native==1:
			due.append({"id":id,"verb":"partial","volley":shot.index})
		elif id=="o150":
			# Одна Синяя очерчивает берег. Только С/С оставляет отпечаток.
			due.append({"id":id,"verb":"partial","volley":shot.index})
	else:
		partial.erase(id)
		if screen=="d01/gap":
			# One pulse per knot and volley. The moving thread must not keep
			# renewing a single hit every frame, nor must its afterimage count.
			knot_seconds[id] = KNOT_HOLD
			shot.ready = knot_seconds.has("o061") and knot_seconds.has("o062")
		else:
			feedback[id] = 1.15
		contacts += 1
		due.append({"id":id,"verb":kind,"volley":shot.index})
	receiver_touched.emit(id,kind)

func _edge(group: Dictionary) -> int:
	if ResonanceRuntime.pair_side(group) != &"player": return -1
	var a := prepared_ids.find(group.first.resonator_instance_id)
	var b := prepared_ids.find(group.second.resonator_instance_id)
	if a<0 or b<0 or a==b: return -1
	return a if (a+1)%3==b else b

func _activation(shot: Dictionary, id: String, wave: Dictionary, due: Array) -> void:
	if screen=="song":
		# Three eyes, one source. Use crossing times rather than frame numbers.
		var origin: Vector2 = wave.origin
		var distances := []
		for row in targets.values(): distances.append(origin.distance_to(Vector2(row[0],row[1])))
		if distances.max()-distances.min()<=18 and distances.max()<=float(wave.get("effect_radius",R)):
			if not shot.origins.has(wave.id): shot.origins[wave.id] = {}
			shot.origins[wave.id][id] = true
			if shot.origins[wave.id].size()==3: shot.ready = true
	_trigger(shot,id,"wave",due)

func _touch(shot: Dictionary, snap: Dictionary, due: Array) -> void:
	var groups: Dictionary = snap.get("groups_by_type",{})
	var birds := 0
	for id: String in targets:
		if id in ["o139","o140"] and not shot.birds: continue
		var row: Array = targets[id]
		var at := Vector2(row[0],row[1])
		if Contact.suppressed(snap,at): continue
		var wants: String = row[2]
		if wants.length()==2:
			for group in groups.get(wants,[]):
				if maxi(group.first.volley_index,group.second.volley_index)!=shot.index: continue
				var edge := _edge(group)
				if edge<0: continue
				var radius := float(FACES.get(id,17.0))
				if not Contact.pair_hits(group,at,radius,snap.simulation_age): continue
				if id in ["o139","o140"]: birds += 1
				_trigger(shot,id,"pair",due)
				break
			if shot.struck.has(id+"pair"): continue
		for wave in snap.get("waves",[]):
			if wave.volley_index!=shot.index or wave.owner!=&"player": continue
			var color := "s" if wave.color_index==1 else "f"
			if wants!="*" and color not in wants: continue
			if not DeveloperWaveGeometry.front_intersects_circle(wave,at,float(FACES.get(id,11))): continue
			if wants.length()==2:
				# Два стекла на груди видят свой цвет независимо. Приход двух
				# отдельных фронтов не заменяет Ф/С и не даёт поклон.
				if screen=="parade" and not shot.struck.has(id+color):
					shot.struck[id+color] = true
					feedback[id+color] = .86
				_trigger(shot,id,"partial",due)
			else:
				_activation(shot,id,wave,due)
	if screen=="z12" and shot.struck.has("o022wave") and shot.struck.has("o023wave"): shot.ready = true
	# Обе груди должны действительно светиться в одном такте. Не склеиваем
	# два последовательных попадания и не требуем разных пар приборов.
	if screen=="garden" and birds==2: shot.ready = true
	if shot.ready and not shot.struck.has("simultaneous"):
		shot.struck.simultaneous = true
		due.append({"id":screen,"verb":"simultaneous"})
		if screen=="d01/gap": targets = {}

func advance(delta: float) -> Array:
	var due := []
	if screen=="d01/gap":
		for id in knot_seconds.keys():
			knot_seconds[id] -= delta
			if knot_seconds[id] <= 0.0: knot_seconds.erase(id)
		_remember_arcs(adventure.resonance_field()._snapshot,delta)
	for key in feedback.keys():
		feedback[key] -= delta
		if feedback[key] <= 0.0: feedback.erase(key)
	if not rays.is_empty():
		var snap: Dictionary = adventure.resonance_field()._snapshot
		for shot in rays.duplicate():
			if not (screen=="song" and results.has("song")):
				_touch(shot,snap,due)
			var active := false
			for wave in shot.fronts:
				if wave.age < wave.lifetime:
					active = true
					break
			if not active: rays.erase(shot)
	return due
