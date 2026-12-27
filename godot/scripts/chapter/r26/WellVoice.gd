extends RefCounted

## Обе сцены целиком берутся из dialogue r26. Особенно важно сохранить
## конец второй фразы Варна и молчание Бесцветного перед боем.
const PEOPLE := {"o268": "Варн"}
const ONCE := ["P3/I1", "P3/R1"]
const LINES := {}


static func opening(f, id: String) -> Array:
	if id == "d07/talk":
		return f._say("P3/I1")
	if id == "d07/still" and f.s.get("thoughts", {}).has("well_silent"):
		return f._say("P3/R1")
	return []


static func contact(f, id: String, _item: String) -> Array:
	return f._say("P3/I1") if id == "o268" else []


static func options(_f, _id: String) -> Array:
	return []
