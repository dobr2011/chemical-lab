class_name BoardOverlay
extends OverlayPanel

func _init() -> void:
	panel_size = Vector2(1050, 560)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ДОСКА ДЛЯ ЗАМЕТОК")
	add_label(root, "Зажмите левую кнопку мыши, чтобы рисовать и делать отметки.", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	var pad := ChalkPad.new()
	pad.name = "ChalkPad"
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.tooltip_text = "Зажмите левую кнопку мыши и ведите мелом"
	root.add_child(pad)
	var erase := add_button(root, "✧  Стереть рисунок", pad.erase)
	erase.tooltip_text = "Очистить всю доску"


class ChalkPad extends Control:
	var strokes: Array[PackedVector2Array] = []
	var drawing := false

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_CROSS

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			drawing = event.pressed
			if drawing:
				strokes.append(PackedVector2Array([_point(event.position)]))
				queue_redraw()
			accept_event()
		elif event is InputEventMouseMotion and drawing:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				drawing = false
				return
			var stroke := strokes.back() as PackedVector2Array
			var pos := _point(event.position)
			if stroke[-1] != pos:
				stroke.append(pos)
				strokes[-1] = stroke
				queue_redraw()
			accept_event()

	func _point(pos: Vector2) -> Vector2:
		return pos.snapped(Vector2(2, 2)).clamp(Vector2(6, 6), size - Vector2(6, 6))

	func _draw() -> void:
		var frame := UITheme.make_box_style(Color("#294741"), Color("#688779"))
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
		for stroke: PackedVector2Array in strokes:
			if stroke.size() == 1:
				draw_rect(Rect2(stroke[0], Vector2(3, 3)), Color("#eee6c8"))
			else:
				draw_polyline(stroke, Color("#9cae98"), 5.0)
				draw_polyline(stroke, Color("#eee6c8"), 2.0)

	func erase() -> void:
		drawing = false
		strokes.clear()
		queue_redraw()
