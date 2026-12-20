extends RefCounted
## Native scene layers for actors originally painted together with the set.
## A group uses its exact pose from the approved drawing as a masked texture.
## Background extras belong to the scenery. No player proxy is drawn in Adventure.

const Locals := preload("res://scripts/chapter/LocalPortraits.gd")
const Painted := preload("res://scripts/chapter/ChapterPaintedActors.gd")
const EMPTY := {
	"ferry":"empty", "camp":"camp_after", "lev":"lev_empty",
	"song":"song_empty", "court":"court_empty", "river":"river_empty",
	"war":"war_empty", "cat":"cat_empty", "line":"line_empty",
}

# A speaker can share a story point with a prop. The name distinguishes
# their action. Use these rectangles to place them and pad their silhouettes.
const COMPANY := {
	"port": [
		["porter","port.03",Rect2(617,303,58,111)],
		["Грузчик","port.03",Rect2(655,302,102,150)],
		["Разносчик","port.04",Rect2(397,353,96,181)],
	],
	"stores": [
		["Разносчик","stores.05",Rect2(673,357,85,159)],
	],
	"town": [
		["Стражник","town.06",Rect2(396,303,78,152)],
		["Писец","town.04",Rect2(737,339,56,158)],
		["Посыльный","town.04",Rect2(575,338,84,157)],
	],
	"after": [
		["cron","after.01",Rect2(436,249,116,221)],
		["knight","after.01",Rect2(569,280,138,190)],
	],
	"recogn": [
		["cron","recogn.01",Rect2(498,273,116,227)],
	],
	"exit": [
		["cron_after","exit.01",Rect2(399,298,183,244)],
	],
}

const NAMES := {
	"porter":"Носильщик", "cron":"Крон", "cron_after":"Крон", "knight":"Рыцарь Двух Фонарей",
	"warn":"Варн", "irvel":"Ирвель", "tiu":"Тиу", "merchant":"Купец", "orum":"Орум",
	"guard":"Начальник дозора",
}

static func actor_at(id: String, p: Vector2) -> Array:
	for actor in COMPANY.get(id,[]):
		var bounds: Rect2 = actor[2]
		if bounds.has_point(p): return actor
	if id=="port" and Rect2(764,286,64,59).has_point(p):
		return ["Красильщик","port.01",Rect2(764,286,64,59)]
	return []

static func target(id: String, p: Vector2) -> String:
	var actor := actor_at(id,p)
	if not actor.is_empty(): return actor[1]
	if id=="war" and Rect2(952,281,140,134).has_point(p): return "war.01"
	if id=="court" and Rect2(548,426,102,32).has_point(p): return "court.02"
	return ""

static func draw_company(c) -> void:
	if c.rm.id=="port" and not c.in_dialogue("Красильщик"):
		var dyer := Locals.portrait("Красильщик")
		var at: Rect2 = c.standing(dyer,Vector2(796,433),146)
		var sill: PackedVector2Array = c.foreground([Vector2(732,272),Vector2(748,258),Vector2(800,257),Vector2(823,263),
			Vector2(823,353),Vector2(732,353)],1079)
		c.focus.actor("port.01","Красильщик",at,dyer,"Красильщик",[sill])
	for actor in COMPANY.get(c.rm.id,[]):
		var key: String = actor[0]
		if c.host.model.has_method("company_present") and not c.host.model.company_present(key): continue
		if c.in_dialogue(key): continue
		var bounds: Rect2 = actor[2]
		var dest: Rect2
		var image: Texture2D
		if c.art.actors.has(key):
			dest = c.figure(key,bounds.get_center(),bounds.size,Color.WHITE,key=="cron")
		else:
			image = c.texture(c.CHANGE+"cron_after.png") if key=="cron_after" else Locals.portrait(key)
			dest = c.standing(image,Vector2(bounds.get_center().x,bounds.end.y),bounds.size.y,key=="Посыльный")
		c.focus.actor(actor[1],key,dest,image,NAMES.get(key,key))

# Each cut stores the width of the reference composition followed by its
# outline, clockwise. The coordinates refer to the art, never to hit boxes.
const CUTS := {
	"camp": [
		[1280, 219,359, 421,359, 434,448, 475,483, 553,483, 554,527,
			449,535, 476,764, 570,770, 565,819, 380,838, 226,824],
	],
	"lev": [
		[690, 91,436, 89,322, 108,249, 114,197, 138,162, 194,162,
			198,212, 257,222, 271,276, 227,302, 196,319, 190,450, 99,448],
		[690, 182,294, 200,262, 259,247, 282,186, 316,184, 348,139,
			391,139, 420,194, 426,278, 356,290, 244,296],
	],
	"song": [
		[630, 0,85, 114,85, 182,112, 195,155, 227,135, 282,136,
			310,173, 309,263, 286,341, 187,354, 150,320, 61,320, 0,369],
		[630, 299,198, 314,174, 362,174, 388,197, 447,202,
			522,275, 528,351, 564,392, 630,407, 630,420, 281,420,
			289,391, 239,390, 240,349, 318,305],
	],
	"court": [
		[690, 0,249, 53,248, 68,291, 107,294, 120,234, 176,232,
			198,298, 271,274, 316,304, 255,354, 218,397, 12,392, 0,366],
		[690, 280,406, 301,385, 295,334, 330,310, 351,263, 392,251,
			445,337, 476,460, 412,460, 350,416],
	],
	"river": [
		[690, 45,249, 63,232, 93,235, 101,256, 150,242, 179,245,
			188,313, 170,349, 42,348],
	],
	"war": [
		[690, 0,167, 107,165, 124,204, 125,239, 93,270, 162,292,
			184,278, 242,284, 256,460, 0,460],
		[690, 448,460, 455,338, 465,294, 515,270, 576,293, 605,253,
			603,206, 633,169, 690,164, 690,460],
	],
	"cat": [
		[1024, 156,465, 163,403, 181,387, 209,392, 234,381, 251,398,
			277,487, 265,499, 236,502, 234,467],
		[1024, 258,427, 270,358, 305,350, 321,365, 312,395, 298,426],
	],
	"line": [
		[690, 0,97, 108,98, 109,160, 0,171],
		[690, 76,454, 127,203, 119,136, 179,113, 231,123, 245,183,
			293,177, 298,193, 381,169, 437,201, 485,370, 513,439,
			373,439, 370,361, 326,349, 282,331, 217,368, 162,378, 115,459],
	],
}

# A single patch fits the unchanged camera in all three rebuilt vaults.
const MASON_FLOOR := [1024, 133,432, 166,396, 169,379, 232,377, 268,350,
	307,349, 329,369, 349,382, 351,457, 411,475, 314,486, 272,496,
	255,505, 228,501, 220,470, 139,465]
# Only the old rope, never its original patch of water or the old bollard.
const MOORING := [1535, 567,769, 576,765, 604,770, 631,770, 656,764, 664,767,
	666,781, 699,805, 717,819, 747,835, 770,847, 770,860, 739,849,
	702,826, 680,809, 670,805, 706,855, 719,866, 770,864, 770,879,
	722,883, 709,876, 690,854, 664,818, 595,818, 560,812, 558,801,
	567,794, 566,786, 570,780]
# Foreground occlusion on the full 16:9 pier. The ferry itself still moves
# through the original 3:2 space shared with the wheel and its receiver.
const STEPS := [1280, 306,483, 374,487, 377,461, 383,459, 443,461,
	446,465, 450,499, 470,501, 474,525, 488,528, 490,561, 496,565,
	497,581, 507,576, 508,522, 503,515, 494,512, 491,504, 495,497,
	513,490, 538,488, 557,491, 569,496, 574,504, 571,511, 565,514,
	557,523, 558,574, 569,579, 570,589, 594,592, 596,613, 306,613]
const BETWEEN_ARMS := [1280, 906,452, 914,460, 922,467, 919,460, 936,467,
	936,474, 926,477, 912,479, 910,476, 912,469]

static func empty_plate(c) -> Texture2D:
	if not EMPTY.has(c.rm.id): return c.base
	return c.texture("res://chapter/changes/" + EMPTY[c.rm.id] + ".png")

static func draw_cut(c, source: Texture2D, cut: Array, wide := false) -> void:
	var bounds: Rect2 = c.frame_rect if wide else c.rect
	var polygon := PackedVector2Array()
	var coords := PackedVector2Array()
	for i in range(1, cut.size(), 2):
		var pos: Vector2 = Vector2(cut[i], cut[i+1]) * (bounds.size.x / float(cut[0]))
		polygon.append(bounds.position + pos)
		coords.append(pos / bounds.size)
	c.draw_polygon(polygon, PackedColorArray([Color.WHITE]), coords, source)

static func draw_rope(c) -> void:
	# Continue the two strands that passed behind the traveller's boots.
	# This part of the same hawser is clear of both figures and their shadows.
	var scale: float = c.rect.size.x / 1280.0
	var src := Rect2(Vector2(792,722),Vector2(152,19))
	src.position *= c.base.get_width()/1280.0
	src.size *= c.base.get_width()/1280.0
	for strand in [Rect2(636,721,168,19),Rect2(801,722,162,19),
			Rect2(960,724,163,19),Rect2(1120,726,161,19),Rect2(1279,727,124,19)]:
		c.draw_texture_rect_region(c.base,Rect2(c.rect.position+strand.position*scale,strand.size*scale),src)
	c.draw_set_transform(c.rect.position-c.position+Vector2(637,703)*scale,.43)
	c.draw_texture_rect_region(c.base,Rect2(Vector2.ZERO,Vector2(72,14)*scale),
		Rect2(src.position,Vector2(src.size.x*.47,src.size.y)))
	c.draw_set_transform(-c.position)
	draw_cut(c,c.base,MOORING)

static func draw_ferry_quay(c) -> void:
	if not c.outcome.is_empty():
		draw_cut(c,empty_plate(c),STEPS,true)
	draw_rope(c)
	if c.visible_speech(): return
	# Reuse the silhouette that the player points at. A rectangular restoration
	# would bring back the old grey water between the legs and around the hair.
	var shape: PackedVector2Array = Painted._plates.ferry["ferry.01"][0]
	var projected := Transform2D(0.0, c.factor, 0.0, c.rect.position)
	var uv := Transform2D(0.0, Vector2.ONE / c.base.get_size(), 0.0, Vector2.ZERO)
	# Both feet stay on the quay. The line through the soles in this pose
	# rises by 8 pixels per 100 (y = 1002 - .08x) in the source.
	var shadow := Transform2D(Vector2(1.08,-.1056), Vector2(1.0,-.32), Vector2(-1002,1322.64))
	var shade := projected * shadow * shape
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		c.draw_colored_polygon(Transform2D(0.0,offset*.76) * shade,Color("3728501d"))
	c.draw_polygon(projected * shape, PackedColorArray([Color.WHITE]), uv * shape, c.base)
	draw_cut(c,empty_plate(c),BETWEEN_ARMS,true)

static func draw_set(c, speaking: bool) -> void:
	var id: String = c.rm.id
	if not EMPTY.has(id):
		c.paint_plate(c.base)
		return
	var blank := empty_plate(c)
	if id=="cat" and c.outcome!="":
		c.paint_plate(c.base)
		draw_cut(c,blank,MASON_FLOOR)
	elif id=="song" and c.outcome!="" and not speaking:
		c.paint_plate(c.base)
		return
	else:
		c.paint_plate(blank)
	if id=="camp" and c.outcome=="":
		# The army and closed leaves remain even when Rahn is in close-up.
		draw_cut(c,c.base,[1280,0,490,178,491,177,603,0,603])
		draw_cut(c,c.base,[1280,821,296,1064,296,1073,640,821,640])
	if id=="ferry": return # The ferry must pass behind the mooring.
	if speaking or (id=="camp" and c.outcome!=""): return
	for cut in CUTS[id]:
		draw_cut(c,c.base,cut)
