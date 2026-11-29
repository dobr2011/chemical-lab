## Таблица на стене: составы продуктов и требуемые режимы приборов.
class_name CompositionOverlay
extends OverlayPanel

var _content: VBoxContainer


func _init() -> void:
	panel_size = Vector2(900, 560)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ТАБЛИЦА СОСТАВОВ")
	add_label(root, "Составы и рабочие режимы. Чтение занимает 3 минуты смены.", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	for pid: String in DB.products:
		var product := DB.get_product(pid)
		var card := PanelContainer.new()
		var style := UITheme.make_box_style(UITheme.PANEL, UITheme.EDGE)
		style.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", style)
		var box := VBoxContainer.new()
		card.add_child(box)
		_content.add_child(card)
		add_label(box, product["name"], UITheme.FONT_SIZE, UITheme.ACCENT)
		for recipe: Dictionary in DB.all_recipes(pid):
			var parts := PackedStringArray()
			for step: Dictionary in recipe["steps"]:
				parts.append("%s %s мл" % [DB.get_reagent(step["reagent"])["name"], str(snappedf(step["ml"], 0.1)).trim_suffix(".0")])
			add_label(box, " + ".join(parts), UITheme.FONT_SIZE_SMALL)
		var modes := PackedStringArray()
		if product["pressure_window"].size() == 2:
			modes.append("Автоклав %d-%d атм" % product["pressure_window"])
		if product["temp_window"].size() == 2:
			modes.append("Микрореактор %d-%d °C" % product["temp_window"])
		add_label(box, "  →  ".join(modes), UITheme.FONT_SIZE_SMALL, UITheme.LIQ_CYAN)
