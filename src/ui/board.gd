class_name BoardOverlay
extends OverlayPanel

var _content: VBoxContainer


func _init() -> void:
	panel_size = Vector2(1050, 560)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ДОСКА СОСТАВОВ")
	add_label(root, "Все составы и рабочие режимы. Чтение занимает 3 минуты смены.", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	var sections := HBoxContainer.new()
	sections.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation", 18)
	root.add_child(sections)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sections.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	add_recipes(self, _content)
	var scratch := VBoxContainer.new()
	scratch.custom_minimum_size.x = 290
	scratch.add_theme_constant_override("separation", 10)
	sections.add_child(scratch)
	add_label(scratch, "Черновик", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	var pad := ChalkPad.new()
	pad.name = "ChalkPad"
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.tooltip_text = "Зажмите левую кнопку мыши и ведите мелом"
	scratch.add_child(pad)
	var erase := add_button(scratch, "✧  Стереть рисунок", pad.erase)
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
		strokes.clear()
		queue_redraw()


static func add_recipes(view: OverlayPanel, parent: VBoxContainer) -> void:
	for pid: String in DB.products:
		var product := DB.get_product(pid)
		var card := PanelContainer.new()
		var style := UITheme.make_box_style(UITheme.PANEL, UITheme.EDGE)
		style.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", style)
		var box := VBoxContainer.new()
		card.add_child(box)
		parent.add_child(card)
		view.add_label(box, product["name"], UITheme.FONT_SIZE, UITheme.ACCENT)
		for recipe: Dictionary in DB.all_recipes(pid):
			var parts := PackedStringArray()
			for step: Dictionary in recipe["steps"]:
				parts.append("%s %s мл" % [DB.get_reagent(step["reagent"])["name"], str(snappedf(step["ml"], 0.1)).trim_suffix(".0")])
			view.add_label(box, " + ".join(parts), UITheme.FONT_SIZE_SMALL)
		var modes := PackedStringArray()
		if product["pressure_window"].size() == 2:
			modes.append("Автоклав %d-%d атм" % product["pressure_window"])
		if product["temp_window"].size() == 2:
			modes.append("Микрореактор %d-%d °C" % product["temp_window"])
		view.add_label(box, "  →  ".join(modes), UITheme.FONT_SIZE_SMALL, UITheme.LIQ_CYAN)
		var note := String(DB.main_recipe(pid).get("mark_note", ""))
		if not note.is_empty():
			view.add_label(box, note, UITheme.FONT_SIZE_SMALL, Color("#b5c3b8"))
