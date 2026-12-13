extends RefCounted

## Adventure and trials share the same beat and radius. Travel of a front is
## measured in pixels so that simultaneous arrivals do not depend on frame rate.
const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")
const R := Rules.RESONATOR_EFFECT_RADIUS
const D := Rules.WAVE_STEP_DISTANCE
const SPEED := D / Rules.METRONOME_PERIOD
const SNAP := Rules.SNAP_STEP
const BLUE := Color("58deff")
const VIOLET := Color("d79aff")

var balls: Array = []
var ghost := {}
var cursor := 0
var rays: Array = []
var hits: Array = []
var partial := {}
var travel := 0.0
var limit := R
var board := Rect2()
var feedback := {}
var contacts := 0

func clear() -> void:
	balls.clear()
	ghost = {}
	cursor = 0
	cancel()
	feedback.clear()
	partial.clear()

func cancel() -> void:
	rays.clear()
	hits.clear()
	travel = 0.0

func restore(room: Dictionary, s: Dictionary) -> void:
	clear()
	board = SceneUiContract.ARENA_RECT if room.kind == "arena" else SceneUiContract.ADVENTURE_PLACEMENT_RECT
	var prev: Dictionary = s.get("devices", {}).get(room.id, {})
	balls = prev.get("balls", []).duplicate(true)
	cursor = prev.get("cursor", 0)
	ghost = prev.get("ghost", {}).duplicate()
	update_gear(s)

func update_gear(s: Dictionary) -> void:
	for b in balls:
		b.c = s.tri[b.i]
	if ghost.is_empty(): return
	var source: int = s.amp.find("Вставка из галереи")
	if source<0 or ghost.i not in [source,(source+1)%3]:
		ghost = {}
		remember(s)
	else:
		ghost.c = s.tri[ghost.i]

func remember(s: Dictionary) -> void:
	if not s.has("devices"):
		s.devices = {}
	s.devices[s.room] = {"balls":balls.duplicate(true), "cursor":cursor, "ghost":ghost.duplicate()}

func place(p: Vector2, s: Dictionary) -> String:
	if not board.has_point(p):
		return "Нужно свободное место внутри поля."
	for b in balls:
		if b.i != cursor and p.distance_to(b.p) < SNAP:
			return "Приборы стоят слишком близко друг к другу."
	var next := {"p":p, "i":cursor, "c":s.tri[cursor]}
	if balls.size() > cursor:
		for i in 3:
			if s.amp[i] == "Вставка из галереи" and cursor in [i, (i+1)%3]:
				ghost = balls[cursor]
		balls[cursor] = next
	else:
		balls.append(next)
	cursor = (cursor+1)%3
	remember(s)
	return ""

func fire(model) -> bool:
	if balls.is_empty() or not rays.is_empty():
		return false
	model.begin_volley()
	var amp: Array = model.s.amp
	var sources := balls.duplicate()
	if not ghost.is_empty():
		sources.append(ghost)
		ghost = {}
	remember(model.s)
	rays = sources.duplicate()
	contacts = 0
	partial.clear()
	limit = R*2 if amp[3] == "Вставка Варна" else R
	for b in sources:
		var edge := amp.find("Вставка из ниши")
		if edge < 0 or b.i not in [edge,(edge+1)%3]:
			continue
		var p: Vector2 = b.p
		for mirror in [Vector2(2*board.position.x-p.x,p.y), Vector2(2*board.end.x-p.x,p.y),
				Vector2(p.x,2*board.position.y-p.y),Vector2(p.x,2*board.end.y-p.y)]:
			rays.append({"p":mirror,"i":b.i,"c":b.c})
	for x in model.room().items:
		if not x.has("wave") and not x.has("pair"):
			continue
		var arrivals := []
		var q := Vector2(x.target[0],x.target[1])
		for z in rays:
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
				var edge: int = a.i if (a.i+1)%3 == b.i else b.i
				var width := SNAP * (1.5 if amp[edge]=="Вставка Крона" else 1.0)
				if absf(a.d-b.d) <= width:
					pair = minf(pair,maxf(a.d,b.d))
		if pair==INF and single==INF and x.has("pair"):
			for a in arrivals:
				if a.c in x.pair:
					hits.append({"id":x.id,"d":a.d,"verb":"partial"})
		if pair < INF or single < INF:
			hits.append({"id":x.id,"d":pair if pair < INF else single,"verb":"pair" if pair < INF else "wave"})
	hits.sort_custom(func(a,b):return a.d < b.d)
	travel = 0.0
	return true

func advance(delta: float) -> Array:
	var due := []
	for id in feedback.keys():
		feedback[id] -= delta
		if feedback[id] <= 0:
			feedback.erase(id)
	if rays.is_empty():
		return due
	travel += delta*SPEED
	while not hits.is_empty() and hits[0].d <= travel:
		var hit: Dictionary = hits.pop_front()
		if hit.verb=="partial":
			partial[hit.id] = true
			feedback[hit.id] = .42
		else:
			due.append(hit)
			contacts += 1
			feedback[hit.id] = 1.2
	if travel >= limit:
		cancel()
	return due

func paint(c: Control, offset: Vector2, textures: Dictionary) -> void:
	for ray in rays:
		var dist := R - absf(R-travel)
		var col := BLUE if ray.c == "С" else VIOLET
		c.draw_arc(ray.p-offset,dist,0,TAU,100,Color(col,0.28),9,true)
		c.draw_arc(ray.p-offset,dist,0,TAU,100,col,2.4,true)
	var visible_balls := balls.duplicate()
	if not ghost.is_empty():
		visible_balls.append(ghost)
	for b in visible_balls:
		var pos: Vector2 = b.p-offset
		var tint := Color.WHITE if b!=ghost else Color(1,1,1,0.4)
		c.draw_circle(pos,22,Color("141727d4"))
		c.draw_texture_rect(textures[b.c],Rect2(pos-Vector2(19,19),Vector2(38,38)),false,tint)
		c.draw_arc(pos,21,0,TAU,48,BLUE if b.c=="С" else VIOLET,1.4,true)
