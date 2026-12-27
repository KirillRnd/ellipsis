extends RefCounted

const PLATES := {
	"d07/entry":"well/entry", "d07/A1":"combat/well01", "d07/A2":"combat/well02",
	"d07/A3":"combat/well03", "d07/pane":"well/pane", "z10":"well/z10",
	"d07/talk":"well/hall", "d07/B6":"combat/well04", "d07/still":"well/hall", "z40":"well/z40",
}
const PORTRAITS := {}
const TARGETS := {}
const ROUTES := {
	"d07/entry":{
		"hub":[61,16,167,546,"TL","К Тиу",-45,[137,236]],
		"d07/A1":[1003,146,253,408,"R","Через проходную",81,[1147,404]]},
	"d07/pane":{
		"z10":[308,155,547,385,"Z","Заглянуть за стекло",0,[592,376]],
		"hub":[70,22,131,582,"TL","Подняться к Тиу",-42,[137,231]]},
	"d07/still":{
		"hub":[54,151,202,233,"L","Наверх к Тиу",-85,[132,302]],
		"z40":[189,511,372,120,"Z","Винтовка Варна",0,[407,557]]}
}


static func exit_at(id: String, to: String, _world) -> Array:
	# За стекло ведёт рукоять сдвижной двери. Пропущенная клятва
	# и повторная встреча переходят в бой без второй зоны выхода.
	return ROUTES.get(id, {}).get(to, [])


static func plate(_h) -> String:
	return ""


static func paint(c) -> void:
	var scene = c.well
	match c.rm.id:
		"d07/entry": scene.landing(c)
		"d07/pane", "z10": scene.run(c)
		"d07/talk": scene.meeting(c)
		"d07/still", "z40": scene.rifle(c)


static func click(h, id: String, _mode: String) -> void:
	match id:
		"o300": h.tell("Лампа ещё качается. Кто здесь стрелял?")
		"o265":
			if not h.step("P3/P4"): h.complete("P3/P4", "")
			h.tell("Он уже у другой стены. А волна-то вернулась сюда.")
		"o266": h.view.well.knock(h)
		"o267":
			if not h.step("P3/P4"): h.move("z10")
			else: h.view.well.slide(h)
		"o269": h.move("z40")
		"o270": h.view.well.remove_center(h)
		"breech": h.tell("А тогда и подержать не давал.")


static func wave(_h, _id: String, _kind: String) -> void:
	pass


static func use(_h, _id: String, _item: String) -> bool:
	return false
