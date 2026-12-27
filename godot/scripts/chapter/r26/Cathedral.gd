extends RefCounted

## У модели можно провести оба опыта. Обязательство возникает только
## при работе с настоящим ребром, первым образцом или креплениями.
const Ledge := preload("res://scripts/chapter/r26/CathedralLedge.gd")
const PLATES := {
	"cat":"vaults/cat","glass":"vaults/glass","z37":"vaults/z37","z38":"vaults/z38","z39":"vaults/z39",
	"d06/entry":"vaults/entry","d06/lift":"vaults/lift","d06/nest":"vaults/nest","z09":"vaults/z09",
	"d06/outside":"vaults/outside","d06/down":"vaults/down","d06/rose":"vaults/rose","d06/mould":"vaults/mould",
	"d06/A1":"combat/nave","d06/A2":"combat/nave","d06/A3":"combat/nave",
	"d06/A4":"combat/clerestory","d06/A5":"combat/clerestory"
}
const PORTRAITS := {"Каменщик":"vaults/stonecutter","Витражист":"vaults/glazier","Возчик":"vaults/carter"}
const TARGETS := {
	"cat":{"o241":[541,152,"s"],"o241.opposite":[741,150,"s"],"o241.distant":[699,334,"s"]},
	"glass":{"o244":[965,526,"s"]},
	"z38":{"o253.left":[336,343,"ss"],"o253.middle":[640,396,"ss"],"o253.right":[944,353,"ss"]},
	"d06/rose":{"o256":[639,302,"ss"]}
}
const ROUTES := {
	"cat":{
		"district":[39,369,141,220,"L","На улицу мастерских",-79,[116,514]],
		"glass":[1117,367,125,236,"R","Во двор витражиста",76,[1173,519]],
		"d06/entry":[850,435,210,178,"TR","К верхней площадке лесов",31,[980,545]],
		"road":[500,658,284,62,"B","Спуститься к Последней линии",180,[642,688]]},
	"glass":{
		"cat":[28,152,125,325,"L","К каменщику",-69,[72,373]],
		"d06/lift":[356,0,124,492,"T","По лестнице к лебёдке",-3,[414,382]],
		"z38":[481,193,453,224,"Z","Шнуры над зеркалом",0,[703,306]],
		"z39":[1033,211,228,147,"Z","Пробная арка",0,[1193,307]],
		"z37":[720,477,471,98,"Z","Розы на верстаке",0,[854,535]]},
	"d06/entry":{
		"cat":[18,345,174,161,"L","Спуститься в нижний двор",-45,[107,454]],
		"d06/A1":[279,300,917,155,"R","Ступить на балку",79,[870,363]]},
	"d06/lift":{
		"d06/A4":[924,111,308,265,"TR","К встречным грузам",36,[1089,229]],
		"glass":[104,378,271,282,"BL","Спуститься во двор витражиста",-134,[226,460]]},
	"d06/nest":{
		"d06/A5":[16,597,291,94,"BL","Назад на балку",-108,[187,624]],
		"d06/outside":[1085,162,183,161,"TR","По доскам на наружное ребро",59,[1174,255]],
		"z09":[351,180,653,190,"Z","Два гнезда",0,[492,245]]},
	"d06/outside":{
		"d06/nest":[19,248,172,278,"L","Вдоль старых гнёзд",-64,[115,421]],
		"d06/down":[978,375,275,144,"R","К лебёдке спуска",78,[1114,449]]},
	"d06/down":{"cat":[1005,412,265,299,"BR","Вниз по ступеням",141,[1175,597]]},
	"d06/mould":{"cat":[455,627,370,93,"B","Спуститься к мастеру",180,[640,666]]},
	"d06/rose":{
		"d06/A5":[0,505,312,211,"BL","К балке над гнездом",-133,[159,664]],
		"cat":[847,280,427,179,"R","На другое ребро",87,[1034,344]]}
}


static func exit_at(id:String,to:String,w) -> Array:
	if Ledge.ROUTES.has(id): return Ledge.ROUTES[id].get(to,[])
	match id:
		"cat":
			if to=="d06/entry" and (w.has_fact("flag:ladder") or w.has_fact("result:L6")): return []
		"glass":
			if to=="d06/lift" and (w.has_fact("result:L6") or w.has_fact("step:L6/O2")): return []
	return ROUTES.get(id,{}).get(to,[])


static func plate(_h) -> String:
	return ""


static func paint(c) -> void:
	c.cathedral.draw(c)


static func click(h,id:String,mode:String) -> void:
	h.view.cathedral.click(h,id,mode)


static func use(h,id:String,item:String) -> bool:
	return h.view.cathedral.use(h,id,item)


static func wave(h,id:String,kind:String) -> void:
	h.view.cathedral.wave(h,id,kind)
