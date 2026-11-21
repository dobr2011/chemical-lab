## BoardOverlay — доска рецептов на стене (по фидбеку плейтеста): составы всех
## продуктов мелом на тёмной доске. Чтение −3 мин. Рецепты — только из data.
class_name BoardOverlay
extends OverlayPanel

var _content: VBoxContainer


func _init() -> void:
	panel_size = Vector2(880, 560)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ДОСКА: СОСТАВЫ ПРОДУКТОВ")
	add_label(root, "Взглянул — и к столу. Чтение доски: −3 мин смены.", UITheme.FONT_SIZE_SMALL, Color(0.65, 0.72, 0.66))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)


func _refresh() -> void:
	for c: Node in _content.get_children():
		c.queue_free()
	for pid: String in DB.products.keys():
		var product: Dictionary = DB.get_product(pid)
		var block := PanelContainer.new()
		var style := UITheme.make_flat_style(Color(0.055, 0.09, 0.065))
		style.set_border_width_all(2)
		style.border_color = Color(0.35, 0.5, 0.38)
		block.add_theme_stylebox_override("panel", style)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		block.add_child(col)
		# Заголовок: имя + сосуд. БЕЗ text_overrun: сочетание autowrap+ellipsis
		# схлопывает высоту лейбла до 1px (фидбек плейтеста: имён не было видно).
		var vessel := String(product.get("vessel", ""))
		var vessel_txt := "микрореактор" if vessel == "microreactor" else ("автоклав" if vessel == "autoclave" else "автоклав → микрореактор")
		add_label(col, "%s  ·  %s" % [String(product["name"]), vessel_txt], UITheme.FONT_SIZE, UITheme.ACCENT)
		# Рецепты (основной + альтернативы)
		for rec: Dictionary in DB.all_recipes(pid):
			var parts := []
			for st: Dictionary in rec["steps"]:
				parts.append("%s %s мл" % [DB.get_reagent(String(st["reagent"]))["name"], _fmt(float(st["ml"]))])
			var line := add_label(col, "= " + "  +  ".join(parts), UITheme.FONT_SIZE_SMALL, Color(0.88, 0.93, 0.86))
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if String(rec["variant"]) == "alt":
				add_label(col, "   (ветка без Окситина)", UITheme.FONT_SIZE_SMALL, Color("#ff8ab0"))
		var note := String(DB.main_recipe(pid).get("mark_note", ""))
		if not note.is_empty():
			add_label(col, "М.С.: %s" % note, UITheme.FONT_SIZE_SMALL, UITheme.TERMINAL_GREEN)
		_content.add_child(block)


func _fmt(ml: float) -> String:
	return str(int(ml)) if absf(ml - roundf(ml)) < 0.01 else "%.1f" % ml
