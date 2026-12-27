extends Control
## A small enamel pin. Keep the same mark on the toolbar and the page it points to.

static func attach(button: Control, at: Vector2) -> void:
	var bead := new()
	bead.name = "Unread"
	bead.mouse_filter = MOUSE_FILTER_IGNORE
	bead.position = at
	button.add_child(bead)
	bead.hide()


static func paint(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_circle(at, 6.5, Color("2a1415"), true, -1, true)
	canvas.draw_circle(at, 5.2, Color("9b131c"), true, -1, true)
	canvas.draw_circle(at - Vector2(.35,.8), 4.2, Color("ec3228"), true, -1, true)
	canvas.draw_circle(at - Vector2(1.7,2.4), 1.35, Color("ffe6bc"), true, -1, true)


func _draw() -> void:
	paint(self,Vector2.ZERO)
