class_name BlueprintResonanceDiagram
extends Control

const DEFAULT_SAFE_ZONE_RADIUS := 28.0
const EMPTY_COLOR := Color(0.34, 0.36, 0.40, 0.62)

var _vertices: Array[Vector2] = []
var _entries: Array[Dictionary] = []
var _required_vertex := -1
var _safe_zone_radius := DEFAULT_SAFE_ZONE_RADIUS


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_layout(vertices: Array, entries: Array, required_vertex: int = -1, safe_zone_radius: float = DEFAULT_SAFE_ZONE_RADIUS) -> void:
	_vertices.clear()
	for vertex in vertices:
		_vertices.append(Vector2(vertex))
	_entries.clear()
	for entry in entries:
		_entries.append(Dictionary(entry).duplicate(true))
	_required_vertex = required_vertex
	_safe_zone_radius = maxf(8.0, safe_zone_radius)
	queue_redraw()


func _draw() -> void:
	if _vertices.size() != 3:
		return
	var zones: Array[Dictionary] = []
	for index in range(3):
		var color := _entry_color(index)
		zones.append(SafeZoneGeometry.make_zone("blueprint-%d" % index, _vertices[index], _safe_zone_radius, color, "blueprint"))
	for index in range(3):
		var first := _vertices[index]
		var second := _vertices[(index + 1) % 3]
		var middle := first.lerp(second, 0.5)
		_draw_clipped_static_wave(PackedVector2Array([first, middle]), zones, _entry_color(index))
		_draw_clipped_static_wave(PackedVector2Array([middle, second]), zones, _entry_color((index + 1) % 3))
	for index in range(3):
		_draw_safe_zone(_vertices[index], _entry_color(index))


func _draw_clipped_static_wave(points: PackedVector2Array, zones: Array[Dictionary], color: Color) -> void:
	var clipped := SafeZoneGeometry.clip_polyline(points, zones, color)
	for segment in clipped["visible_segments"]:
		for layer in ResonanceVisualStyle.wave_layers(Color(color, 0.88), 0.88):
			draw_polyline(segment, layer["color"], layer["width"], true)


func _draw_safe_zone(center: Vector2, color: Color) -> void:
	var vertex_index := _vertices.find(center)
	if vertex_index < 0:
		return
	if vertex_index >= _entries.size() or _entries[vertex_index].is_empty():
		draw_circle(center, _safe_zone_radius, Color(0.025, 0.030, 0.040, 0.86))
	for layer in ResonanceVisualStyle.wave_layers(Color(color, 0.82), 0.62):
		var inset_radius := maxf(2.0, _safe_zone_radius - float(layer["width"]) * 0.5)
		draw_arc(center, inset_radius, 0.0, TAU, 48, layer["color"], layer["width"], true)


func _entry_color(index: int) -> Color:
	if index < 0 or index >= _entries.size() or _entries[index].is_empty():
		return EMPTY_COLOR
	return Color(_entries[index].get("color", EMPTY_COLOR))
