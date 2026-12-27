extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const PLATES := {
	"d08/entry":"azure/d08_entry","d08/pause":"azure/d08_pause_g",
	"d08/A1":"combat/outpost","d08/A2":"combat/fork","d08/A3":"combat/front_gate",
	"d08/A4":"combat/front_gate","d08/A5":"combat/fork","d08/A6":"combat/front_bridge",
	"d08/A7":"combat/front_bridge","d08/B8":"combat/front_bridge","bridge":"azure/bridge",
	"d09/entry":"azure/d09_entry","d09/B1":"combat/observatory","turn":"azure/turn","return":"azure/return"
}
const PORTRAITS := {}
const TARGETS := {}
const ROUTES := {
	"d08/entry":{
		"line":[174,617,788,103,"B","К камню",174,[600,699]],
		"d08/A1":[350,245,368,223,"TL","К отступающим",-22,[496,312]],
		"d08/A4":[445,207,375,365,"T","За арку",2,[633,323]]},
	"d08/pause":{"d08/A7":[472,234,327,304,"T","К развилке",-3,[610,347]]},
	"bridge":{"d09/entry":[997,77,260,478,"TR","Через зал обсерватории",27,[1113,304]]},
	"d09/entry":{"turn":[1104,151,165,271,"TR","К морю",33,[1195,273]]},
	"turn":{"return":[346,366,670,312,"TR","Вниз к проливу",46,[845,488]]}
}

static func exit_at(id:String,to:String,w) -> Array:
	if to=="d08/A4" and w.recall("o272").get("side","")=="": return []
	return ROUTES.get(id,{}).get(to,[])

static func plate(h) -> String:
	match h.world.screen:
		"bridge":
			if not h.voice.intercut.is_empty(): return "azure/"+h.voice.intercut
			if h.step("S2.3/S2"): return "azure/bridge_retreat"
			if h.step("S2.3/S1"): return "azure/bridge_fallen"
		"d08/entry":
			if h.step("S1.3/D1"):
				return "azure/d08_again_g" if h.world.recall("o272").get("side","")=="gold" else "azure/d08_again_s"
		"d08/pause":
			if h.world.has_fact("fight:s"): return "azure/d08_pause_s"
		"return":
			if h.voice.intercut=="return_belt": return "azure/return_belt"
		"d09/entry":
			if h.step("S2.3/P1"): return "azure/d09_open"
	return ""

static func fit(c) -> void:
	match c.rm.id:
		"turn": _path(c,"return",[136,716,779,703,1172,685,953,454,1006,375,852,341,854,418,413,531])
		"bridge":
			if c.exits.has("d09/entry"):
				_path(c,"d09/entry",[997,484,994,102,1094,25,1216,5,1253,126,1254,539,989,555])
		"d08/entry":
			if c.exits.has("d08/A1"):
				_path(c,"d08/A1",[391,235,733,220,651,347,774,453,602,536,404,434,276,367])
			if c.exits.has("d08/A4"):
				_path(c,"d08/A4",[455,234,605,168,760,213,821,462,903,574,384,591,454,470])
		"d08/pause":
			if c.exits.has("d08/A7"):
				_path(c,"d08/A7",[466,279,593,224,738,214,854,241,764,409,699,540,458,548])

static func _path(c,id:String,points:Array) -> void:
	var outline:=PackedVector2Array()
	for i in range(0,points.size(),2):
		outline.append(Vector2(points[i],points[i+1]))
	c.exits[id]=outline

static func paint(c) -> void:
	var h = c.host
	match c.rm.id:
		"turn": c._box("o287",447,274,176,77)
		"return":
			if h.voice.intercut=="return_belt": return
			if not h.step("S2.4/W1"):
				c._contour("o288",[48,487,579,451,651,468,643,570,571,592,466,584,249,615,219,655,113,652,68,557])
				c._box("o287",493,256,177,106)
			elif h.voice.routes.heard("S2.4/K1"):
				var pair=Stage.image(c,"azure/last_walk")
				var along:=Rect2(809,250,270,180)
				Stage.shadow(c,pair,along,Vector2(951,424),.39,.12)
				c.draw_texture_rect(pair,along,false)
			elif h.voice.routes.heard("S2.4/P1"):
				Stage.prop(c,"","azure/kron_sits",Rect2(84,148,384,576))
			elif h.voice.visible:
				var art=Stage.image(c,"azure/kron_walk")
				var box:=Rect2(732,84,-397,596)
				Stage.shadow(c,art,box,Vector2(902,630))
				c.draw_texture_rect(art,box,false)
		"bridge":
			if h.step("S2.3/S2") and h.voice.intercut.is_empty():
				c._box("o282",22,121,350,194)
				Stage.person(c,"rear","Крон","company/kron",Rect2(583,111,-331,497))
		"d08/entry":
			if not h.step("S1.3/D1"):
				c._contour("o301",[38,468,332,312,476,502,563,577,128,589])
				c._contour("wrecked",[699,492,842,371,1221,503,1116,648,870,583])
				if not h.step("S1.3/A3") and not c.in_dialogue("Синий"):
					Stage.prop(c,"stretcher","azure/wounded",Rect2(336,390,507,285))
		"d08/pause":
			if h.world.has_fact("fight:s"):
				Stage.person(c,"o273","Крон","azure/d08_kron_s",Rect2(90,154,531,499))
				Stage.person(c,"flank","Рыцарь Двух Фонарей","azure/d08_knight_s",Rect2(934,31,251,337))
			else:
				Stage.person(c,"o273","Крон","azure/d08_kron_g",Rect2(70,43,483,604))
				Stage.person(c,"flank","Рыцарь Двух Фонарей","azure/d08_knight_g",Rect2(740,63,452,566))
		"d09/entry":
			if h.step("S2.3/P1"):
				Stage.person(c,"o285","Крон","azure/kron_start",Rect2(823,117,263,431))
			else:
				var pos := Rect2(467.75,410.12,283.25,242.55)
				pos.position+=Vector2(-5,7)*cos(c.clock*1.1)
				c.draw_texture_rect(Stage.image(c,"azure/d09_convoy"),pos,false)
			if not c.in_dialogue("Рыцарь Двух Фонарей"):
				Stage.prop(c,"","azure/knight",Rect2(341,128,218,327))
			c._box("o302",286,470,718,188)

static func click(h,id:String,_mode:String) -> void:
	match id:
		"rear": h.voice._begin(h.voice.routes._say("lens/leave"))
		"flank": h.voice._begin(h.voice.routes._say("post/hold" if h.world.has_fact("fight:s") else "post/side"))
		"o301","wrecked": h.tell("Гвозди гнутые, а дерево цело. Это с нашей стороны их выдавили.")
		"stretcher": h.tell("Сколько ж их ещё там, за поворотом?")
		"o302": h.tell("Караванный пролив. Даже тот парус с заплатой видно.")
		"o287": h.tell("Заплата на месте. Интересно, можно отсюда докричаться до кормчего?")
		"o288":
			if h.complete("S2.4/W1",""):
				h.snd.cue("cloth")
		"o282": h.tell("Теперь и с нашей стороны одни золотые щиты.")

static func use(_h,_id:String,_item:String) -> bool:
	return false

static func wave(_h,_id:String,_kind:String) -> void:
	pass
