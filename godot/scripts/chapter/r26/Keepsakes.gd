extends RefCounted
## L1–L6. The outcome, an NPC handing over the object, and the player pinning
## it to the bracer happen independently. No path score is spent here.
const DONORS := {
	"L1": ["o030", "Купец Раковины", "в лавке Раковины"],
	"L2": ["o068", "Преемница", "на Старой пристани"],
	"L3": ["o131", "Старшая дочь", "в Верхнем саду"],
	"L4": ["o195", "Хозяин мастерской", "у реки"],
	"L5": ["o221", "Семьи обоих домов", "во дворе"],
	"L6": ["o240", "Каменщик", "у окна собора"],
}
const LABEL := {
	"L1": "Стекло Раковины", "L4": "Стекло с мельницы", "L6": "Стекло мастера",
	"L2": "Застёжка кормчей", "L3": "Заводной павлин", "L5": "Два ключа",
}
const LOOK := {
	"L1":"С одной стороны разводы от соли. А к наплечнику подходит так, словно с него и сняли.",
	"L4":"Тёплое ещё. Долго же его на мельнице точили!",
	"L6":"У него целое окно из таких стёкол. А я и этому рад.",
	"L2":"А я-то думал, она держит воротник, чтобы не продуло. У неё застёжки не было!",
	"L3":"Вот же хитрость. Сложишь крылья, а он распустит хвост.",
	"L5":"Выходит, оба ключа от одной двери. Попробую при случае.",
}
const GLASS := ["L1","L4","L6"]
const PINS := ["L2","L3","L5"]
const HOLES := 12
const START_HP := 27
const RING_HP := 3


static func available(world, quest: String) -> bool:
	if not DONORS.has(quest) or world.received(quest): return false
	if not world.has_fact("result:" + quest): return false
	return quest != "L2" or world.has_fact("step:L2/P3")


static func offer(world, id: String) -> String:
	for key in DONORS:
		if DONORS[key][0] == id and available(world,key) and id in world.visible_objects():
			return key
	return ""


static func valid(world, rewards: Variant) -> bool:
	if not rewards is Dictionary: return false
	var occupied := {}
	for key in rewards:
		if not DONORS.has(key) or not world.has_fact("result:" + key): return false
		if key == "L2" and not world.has_fact("step:L2/P3"): return false
		var place: String = world.data.objects[DONORS[key][0]].screen
		if not world.has_fact("visited:" + place): return false
		var slot = rewards[key]
		if not (slot is int or slot is float) or int(slot) != slot: return false
		if slot == -1: continue
		if key not in PINS or slot < 0 or slot >= HOLES or occupied.has(int(slot)): return false
		occupied[int(slot)] = true
	return true


static func question(world, key: String) -> String:
	if not available(world,key): return ""
	return {
		"L1":"Интересно, чем теперь расплатится со мной купец Раковины? Загляну в лавку.",
		"L2":"Загляну на Старую пристань за наградой. Кормчая должна была уже вернуться.",
		"L3":"У старшей дочери для меня подарок. Загляну в Верхний сад.",
		"L4":"Хозяин мастерской у реки обещал кое-что отдать мне лично.",
		"L5":"Оба дома зовут меня во двор. Говорят, есть что дать мне на память.",
		"L6":"Каменщик оставил мне кое-что у своего окна в соборе.",
	}[key]


static func inventory(world, state: Dictionary, entries: Dictionary) -> void:
	for quest in LABEL:
		if not world.received(quest): continue
		var title: String = LABEL[quest]
		entries[title] = {"label":title, "inspect":LOOK[quest], "memento":quest}
		state.bag.append(title)
		if title not in state.collected: state.collected.append(title)
