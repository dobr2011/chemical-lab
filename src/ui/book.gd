## BookOverlay — справочник Марка Семёновича: ГАЙД по приборам и карта спектра
## (по фидбеку плейтеста рецепты вынесены на доску). Страницы — data/book.json.
class_name BookOverlay
extends OverlayPanel

var _page := 0
var _page_count := 3
var _page_title: Label
var _pages_holder: VBoxContainer
var _spectrum: SpectrumMap
var _spectrum_note: Label
var _page_lbl: Label
var _text_pages: Array = []  # кэш колонок страниц из DB.book_pages


func _init() -> void:
	panel_size = Vector2(760, 560)


func _build_body(root: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	var prev_btn := Button.new()
	prev_btn.text = "‹"
	prev_btn.tooltip_text = "Предыдущая страница"
	prev_btn.flat = false
	prev_btn.custom_minimum_size = Vector2(42, 36)
	prev_btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	prev_btn.pressed.connect(_flip.bind(-1))
	head.add_child(prev_btn)
	_page_title = Label.new()
	_page_title.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	_page_title.add_theme_color_override("font_color", UITheme.ACCENT)
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_page_title)
	var next_btn := Button.new()
	next_btn.text = "›"
	next_btn.tooltip_text = "Следующая страница"
	next_btn.flat = false
	next_btn.custom_minimum_size = Vector2(42, 36)
	next_btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	next_btn.pressed.connect(_flip.bind(1))
	head.add_child(next_btn)
	var close := Button.new()
	close.text = "✕"
	close.tooltip_text = "Закрыть"
	close.flat = true
	close.custom_minimum_size = Vector2(42, 36)
	close.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	close.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	close.pressed.connect(close_panel)
	head.add_child(close)
	root.add_child(head)
	_pages_holder = VBoxContainer.new()
	_pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_pages_holder)
	# Текстовые страницы из данных
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pages_holder.add_child(scroll)
	var first := true
	for p: Dictionary in DB.book_pages:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.visible = first
		for line: String in p["lines"]:
			var lbl := Label.new()
			lbl.text = line
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_WARM)
			col.add_child(lbl)
		if first:
			BoardOverlay.add_recipes(self, col)
			first = false
		scroll.add_child(col)
		_text_pages.append(col)
	# Страница карты спектра
	var map_page := VBoxContainer.new()
	map_page.visible = false
	_spectrum = SpectrumMap.new()
	_spectrum.custom_minimum_size = Vector2(520, 330)
	map_page.add_child(_spectrum)
	_spectrum_note = Label.new()
	_spectrum_note.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_spectrum_note.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_spectrum_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_page.add_child(_spectrum_note)
	_pages_holder.add_child(map_page)
	_page_lbl = Label.new()
	_page_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_page_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_page_lbl)
	_page_count = _text_pages.size() + 1


func _flip(dir: int) -> void:
	AudioBus.play("click")
	_page = wrapi(_page + dir, 0, _page_count)
	_refresh()


func _refresh() -> void:
	var titles: Array = []
	for p: Dictionary in DB.book_pages:
		titles.append(String(p["title"]))
	titles.append("КАРТА СПЕКТРА")
	_page_title.text = String(titles[_page]) if _page < titles.size() else "СПРАВОЧНИК"
	_page_lbl.text = "стр. %d / %d" % [_page + 1, _page_count]
	for i: int in _text_pages.size():
		(_text_pages[i] as Control).visible = i == _page
	_spectrum.get_parent().visible = _page == _text_pages.size()
	(_pages_holder.get_child(0) as ScrollContainer).visible = _page < _text_pages.size()
	(_pages_holder.get_child(0) as ScrollContainer).scroll_vertical = 0
	if _page == _text_pages.size():
		_fill_spectrum()


func _fill_spectrum() -> void:
	var legend := ""
	var first := true
	for pid: String in DB.products.keys():
		var product: Dictionary = DB.get_product(pid)
		var t := Vector2(float(product["target_ph"]), float(product["target_reactivity"]))
		if first:
			_spectrum.set_target(t, float(product["radius"]))
			_spectrum.set_point(t)
			first = false
		legend += "%s: pH %s · реактивность %s (допуск %s)\n" % [product["name"], _fmt(float(product["target_ph"])), _fmt(float(product["target_reactivity"])), _fmt(float(product["radius"]))]
	_spectrum_note.text = legend + "\nОсь X — кислотность pH (0–14). Ось Y — реактивность (−100…+100). Точка смеси должна попасть в кольцо цели продукта. Точное попадание = широкое окно режима."


func _fmt(v: float) -> String:
	return str(snappedf(v, 0.1))
