extends Node2D

const Field := preload("res://scripts/chapter/TrialField.gd")
const Hud := preload("res://scripts/chapter/TrialHud.gd")
const Feedback := preload("res://scripts/chapter/ChapterTrialFeedback.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const AREA := SceneUiContract.ARENA_RECT
# Внутренние кромки пола в координатах исходника 1280×720. Не включаем
# в опору обрыв, воду и парапет. Морской путь задаёт фарватер отдельно.
const WALKABLE_SURFACES := {
	"treasure": Rect2(68, 58, 1128, 622),
	"siege": Rect2(68, 74, 1144, 570),
	"sluice": Rect2(82, 36, 1124, 644),
	"traces": Rect2(61, 69, 1156, 569),
	"vault": Rect2(68, 49, 1144, 611),
	"varn": Rect2(74, 62, 1132, 592),
	"battle": Rect2(88, 72, 1104, 568),
	"race": Rect2(54, 55, 1169, 627),
	"fight": Rect2(59, 66, 1153, 580),
}
const BAR_RED := preload("res://assets/arena/mechanisms/bar_red.png")
const BAR_BLUE := preload("res://assets/arena/mechanisms/bar_blue.png")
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
var feedback := Feedback.new()
var crossbar_key := ""


func start(owner_trial) -> void:
	game = owner_trial
	player = game.player
	hud = game.hud
	crossbar_key = hud.bindings.crossbar
	field = game.field
	flags = game.flags
	room = game.room
	player.set_movement_bounds(Rect2(215, 150, 810, 410))
	setup()
	if player.visible:
		var projection := SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, AREA)
		var surface := walkable_surface()
		player.set_walkable_surface(projection * surface, player.movement_bounds)
	player.reset_for_encounter(origin)
	_describe()


func walkable_surface() -> Rect2:
	return WALKABLE_SURFACES[room]


func setup() -> void:
	pass


func _describe() -> void:
	pass


func pry(_contact: Vector2) -> void:
	pass


func step(now: float, delta: float) -> void:
	beat = now
	fade_effects(delta)
	update_board(delta)
	if game._active:
		_describe()


func fade_effects(delta: float) -> void:
	feedback.advance(delta)
	if player.visible:
		player.modulate = feedback.tint(&"player")
	for i in range(flashes.size() - 1, -1, -1):
		flashes[i].time -= delta
		if flashes[i].time <= 0:
			flashes.remove_at(i)


func update_board(_delta: float) -> void:
	pass


func flash(at: Vector2, color := LIT) -> void:
	flashes.append({"p": at, "time": 0.6, "color": color})


func success(at: Vector2, message := "", sound_key := "goal") -> void:
	flash(at)
	game.sound.emit(sound_key)
	if not message.is_empty():
		hud.hint(message, LIT)


func rejected(at: Vector2) -> void:
	flash(at, GOLD)
	game.sound.emit("blocked")


func damage(amount: int) -> void:
	if not field.protected_at(player.position):
		player.take_hit(amount)


func sprite(tex: Texture2D, center: Vector2, span: float, tint := Color.WHITE) -> void:
	var size := tex.get_size() * span / float(maxi(tex.get_width(), tex.get_height()))
	draw_texture_rect(tex, Rect2(center - size / 2, size), false, tint)


# Keep the brass end caps intact as the gap slides. Repeat the timber
# between them, clipping the last segment to the actual collision edge.
func draw_bar(x: float, top: float, bottom: float, light: Color, blue := false, width := 32.0) -> void:
	var h := bottom - top
	if h < 1:
		return
	var tex := BAR_BLUE if blue else BAR_RED
	var size := tex.get_size()
	var bar := Rect2(x - width * .5, top, width, h)
	var cap := minf(h * .5, width * .4)
	var slice := width / size.x
	var lip := size.y * .1
	var segment := size.y - 2 * lip
	draw_rect(Rect2(bar.position + Vector2(3, 3), bar.size), Color("26161482"))
	draw_texture_rect_region(tex, Rect2(bar.position, Vector2(width, cap)), Rect2(0, 0, size.x, lip))
	draw_texture_rect_region(tex, Rect2(bar.position.x, bottom - cap, width, cap), Rect2(0, size.y - lip, size.x, lip))
	var y := top + cap
	while y < bottom - cap - .01:
		var length := minf(segment * slice, bottom - cap - y)
		draw_texture_rect_region(tex, Rect2(bar.position.x, y, width, length), Rect2(0, lip, size.x, length / slice))
		y += length
	if h > 5:
		draw_rect(bar.grow(-1), Color(light, .09))
		draw_rect(bar.grow(-1), Color(light, .85), false, 1.5)


func tag(at: Vector2, caption: String, tint := WHITE, px := 15) -> void:
	var font := Type.face()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18
	var box := Rect2(at.x - width * 0.5, at.y - px - 4, width, px + 10)
	var inner := AREA.grow(-2)
	box.position = box.position.clamp(inner.position, inner.end - box.size)
	draw_rect(box, Color("2c180e"))
	draw_rect(box.grow(-1), Color("6c4a2b"))
	draw_rect(box.grow(-2), Color("301f1b"))
	draw_rect(box.grow(-1), Color("d6af6b"), false, 1)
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
