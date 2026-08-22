class_name TutorialCatalog
extends RefCounted


static func get_room_entry(room_index: int) -> Dictionary:
	return {}


static func get_pickup(kind: String) -> Dictionary:
	match kind:
		"edge_amplifier":
			return {
				"id": "old_sluice.edge_amplifier",
				"title": {"ru": "УСИЛИТЕЛЬ РЕБРА", "en": "EDGE AMPLIFIER"},
				"body": {
					"ru": "Вершины Чертежа держат Резонаторы. Усилитель ставится не в вершину, а на физическое ребро между двумя вершинами.",
					"en": "Blueprint vertices hold Resonators. An amplifier is installed on a physical edge between two vertices, not in a vertex.",
				},
				"diagram": "edge_amplifier",
			}
		_:
			return {}
