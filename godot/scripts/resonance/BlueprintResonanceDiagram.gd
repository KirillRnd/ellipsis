class_name BlueprintResonanceDiagram
extends Control
## All permanent marks belong to the paper artwork. Only illuminate valid
## drop targets while a device is in the player's hand.

const DEFAULT_SAFE_ZONE_RADIUS := 28.0

var _targets: Array[Vector2] = []
var _required_vertex := -1
var _safe_zone_radius := DEFAULT_SAFE_ZONE_RADIUS


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_layout(required_vertex: int, safe_zone_radius: float) -> void:
	_required_vertex = required_vertex
	_safe_zone_radius = safe_zone_radius


func show_targets(points: Array) -> void:
	_targets.assign(points)
	queue_redraw()


func _draw() -> void:
	for point in _targets:
		for i in 6:
			draw_circle(point, (_safe_zone_radius - 2.0) * (1.0 - i * 0.12), Color(1.0, 0.72, 0.2, 0.09), true, -1.0, true)
