extends Node2D

const Field := preload("res://scripts/chapter/TrialField.gd")
const Hud := preload("res://scripts/chapter/TrialHud.gd")
const AREA := SceneUiContract.ARENA_RECT
# Внутренние кромки пола в координатах исходника 1280×720. Не включаем
# в опору обрыв, воду и парапет. Морской путь задаёт фарватер отдельно.
const WALKABLE_SURFACES := {
	"treasure": Rect2(68, 58, 1128, 622),
	"siege": Rect2(82, 100, 1136, 528),
	"sluice": Rect2(82, 36, 1124, 644),
	"traces": Rect2(67, 76, 1153, 550),
	"vault": Rect2(64, 44, 1152, 601),
	"varn": Rect2(70, 74, 1130, 564),
	"battle": Rect2(92, 100, 1088, 522),
	"race": Rect2(54, 55, 1169, 627),
	"fight": Rect2(46, 69, 1144, 581),
}
const BEACON := preload("res://assets/actors/beacon_blue_base.png")
const EMITTER := preload("res://assets/actors/emitter_red_base.png")
const GOLD := Color("ffdb88")
const INK := Color("101825")
const ICE := Color("72e4ff")
const RED := Color("ff6c54")
const LIT := Color("92f1bd")
const WHITE := Color("fff3dc")

var game
var player: PlayerController
var hud: Hud
var field: Field
var flags: Array
var room: String
var beat := 0.0
var index := 0
var origin := Vector2.ZERO
var flashes: Array[Dictionary] = []


func start(owner_trial) -> void:
	game = owner_trial
	player = game.player
	hud = game.hud
	field = game.field
	flags = game.flags
	room = game.room
	player.set_movement_bounds(Rect2(215, 150, 810, 410))
	setup()
	if player.visible:
		var projection := SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, AREA)
		var surface: Rect2 = WALKABLE_SURFACES[room]
		player.set_walkable_surface(projection * surface, player.movement_bounds)
	player.reset_for_encounter(origin)
	_describe()


func setup() -> void:
	pass


func _describe() -> void:
	pass


func pry(_contact: Vector2) -> void:
	pass


func step(now: float, delta: float) -> void:
	beat = now
	for i in range(flashes.size() - 1, -1, -1):
		flashes[i].time -= delta
		if flashes[i].time <= 0:
			flashes.remove_at(i)
	update_board(delta)
	if game._active:
		_describe()


func update_board(_delta: float) -> void:
	pass


func flash(at: Vector2, color := LIT) -> void:
	flashes.append({"p": at, "time": 0.6, "color": color})


func success(at: Vector2, message := "", sound_key := "goal") -> void:
	flash(at)
	game.sound.emit(sound_key)
	if not message.is_empty():
		hud.hint(message, LIT)


func damage(amount: int) -> void:
	if not field.protected_at(player.position):
		player.take_hit(amount)


func sprite(tex: Texture2D, center: Vector2, span: float, tint := Color.WHITE) -> void:
	var size := tex.get_size() * span / float(maxi(tex.get_width(), tex.get_height()))
	draw_texture_rect(tex, Rect2(center - size / 2, size), false, tint)


func tag(at: Vector2, caption: String, tint := WHITE, px := 15) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18
	var box := Rect2(at.x - width * 0.5, at.y - px - 4, width, px + 10)
	var inner := AREA.grow(-2)
	box.position = box.position.clamp(inner.position, inner.end - box.size)
	draw_rect(box, Color(INK, 0.91))
	draw_string(font, box.position + Vector2(0, px + 4), caption, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func ring(p: Vector2, r: float, color := GOLD, active := true) -> void:
	var pulse := 1.0 - fposmod(beat, 1)
	draw_circle(p, r, Color(color, 0.15 if active else 0.05))
	draw_arc(p, r, 0, TAU, 48, Color(INK, 0.84), 5, true)
	draw_arc(p, r, 0, TAU, 48, color, 3 if active else 1, true)
	if active:
		draw_arc(p, r + 12 * (1 - pulse), 0, TAU, 48, Color(color, pulse), 2, true)


func route(a: Vector2, b: Vector2, color := GOLD) -> void:
	draw_dashed_line(a, b, Color(INK, 0.7), 5, 12, true)
	draw_dashed_line(a, b, color, 2, 12, true)
	var v := a.direction_to(b)
	var p := a.lerp(b, 0.42 + 0.16 * fposmod(beat, 1.0))
	draw_colored_polygon(PackedVector2Array([p + v*12, p - v*8 + v.orthogonal()*7, p - v*8 - v.orthogonal()*7]), color)


func _draw() -> void:
	for effect in flashes:
		var phase := float(effect.time) / 0.6
		draw_arc(effect.p, 62 - 38 * phase, 0, TAU, 48, Color(effect.color, phase), 4, true)
	if player.visible:
		draw_circle(player.position, 23, Color("10182276"))
		draw_arc(player.position, 26, 0, TAU, 48, Color("fff0b49a"), 2, true)
