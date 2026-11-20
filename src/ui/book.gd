## BookOverlay — справочник Марка Семёновича (§4.2): разворот book_open.png,
## страницы: продукты/рецепты, карта спектра, заметки Марка. Листание [ < ] [ > ].
class_name BookOverlay
extends OverlayPanel

const BOOK_TEX := "res://assets/img/book_open.png"

var _page := 0
var _page_count := 3
var _page_title: Label
var _content: MarginContainer
var _recipes_text: RichTextLabel
var _spectrum: SpectrumMap
var _notes_text: Label
var _page_lbl: Label
var _prev_btn: Button
var _next_btn: Button


func _init() -> void:
	panel_size = Vector2(1080, 660)


func _build_body(root: VBoxContainer) -> void:
	# Панель прозрачна: подложкой служит арт разворота книги
	var transparent := StyleBoxEmpty.new()
	panel.add_theme_stylebox_override("panel", transparent)
	# Разворот книги как подложка (первый ребёнок панели = рисуется под текстом)
	if ResourceLoader.exists(BOOK_TEX):
		var tex_rect := TextureRect.new()
		tex_rect.name = "BookArt"
		tex_rect.texture = load(BOOK_TEX)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tex_rect)
		panel.move_child(tex_rect, 0)
	var head := HBoxContainer.new()
	_prev_btn = Button.new()
	_prev_btn.text = "[ < ]"
	_prev_btn.flat = true
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	_prev_btn.pressed.connect(_flip.bind(-1))
	head.add_child(_prev_btn)
	_page_title = Label.new()
	_page_title.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	_page_title.add_theme_color_override("font_color", UITheme.ACCENT)
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_page_title)
	_next_btn = Button.new()
	_next_btn.text = "[ > ]"
	_next_btn.flat = true
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	_next_btn.pressed.connect(_flip.bind(1))
	head.add_child(_next_btn)
	var close := Button.new()
	close.text = "[ x ]"
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	close.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	close.pressed.connect(close_panel)
	head.add_child(close)
	root.add_child(head)
	_content = MarginContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("margin_left", 90)
	_content.add_theme_constant_override("margin_right", 90)
	_content.add_theme_constant_override("margin_top", 8)
	root.add_child(_content)
	# Страница 1: рецепты
	_recipes_text = RichTextLabel.new()
	_recipes_text.bbcode_enabled = true
	_recipes_text.scroll_active = true
	_recipes_text.add_theme_font_size_override("normal_font_size", UITheme.FONT_SIZE_SMALL)
	_recipes_text.add_theme_font_size_override("bold_font_size", UITheme.FONT_SIZE)
	_recipes_text.add_theme_color_override("default_color", UITheme.TEXT_WARM)
	_content.add_child(_recipes_text)
	# Страница 2: карта спектра
	var mid := VBoxContainer.new()
	_spectrum = SpectrumMap.new()
	_spectrum.custom_minimum_size = Vector2(560, 380)
	mid.add_child(_spectrum)
	_notes_text = Label.new()  # легенда целей на карте
	_notes_text.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_notes_text.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_notes_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_notes_text)
	_content.add_child(mid)
	# Страница 3: заметки Марка
	var notes_holder := VBoxContainer.new()
	var notes := Label.new()
	notes.name = "Notes"
	notes.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	notes.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_holder.add_child(notes)
	_content.add_child(notes_holder)
	_page_lbl = Label.new()
	_page_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_page_lbl)


func _flip(dir: int) -> void:
	AudioBus.play("click")
	_page = wrapi(_page + dir, 0, _page_count)
	_refresh()


func _refresh() -> void:
	_page_title.text = ["ПРОДУКТЫ И РЕЦЕПТЫ", "КАРТА СПЕКТРА", "ЗАМЕТКИ МАРКА"][_page]
	_page_lbl.text = "стр. %d / %d" % [_page + 1, _page_count]
	_recipes_text.visible = _page == 0
	_spectrum.get_parent().visible = _page == 1
	(_content.get_child(2) as Node).visible = _page == 2
	match _page:
		0:
			_fill_recipes()
		1:
			_fill_spectrum()
		2:
			_fill_notes()


func _fill_recipes() -> void:
	var sb := ""
	for pid: String in DB.products.keys():
		var product: Dictionary = DB.get_product(pid)
		var vessel_name := "микрореактор" if String(product["vessel"]) == "microreactor" else "автоклав"
		if String(product["vessel"]) == "chain":
			vessel_name = "автоклав, затем микрореактор"
		sb += "[color=#ffb454][b]%s[/b][/color] — %s\n" % [product["name"], vessel_name]
		for rec: Dictionary in DB.all_recipes(pid):
			var tag := "" if String(rec["variant"]) == "main" else " [color=#ff8ab0](без Окситина)[/color]"
			var parts := []
			for st: Dictionary in rec["steps"]:
				parts.append("%s — %s мл" % [DB.get_reagent(String(st["reagent"]))["name"], _fmt_ml(float(st["ml"]))])
			sb += "   • %s%s\n" % [" + ".join(parts), tag]
			if not String(rec.get("mark_note", "")).is_empty():
				sb += "     [color=#7ddb5a]М.С.: %s[/color]\n" % rec["mark_note"]
		sb += "\n"
	_recipes_text.text = sb


func _fmt_ml(ml: float) -> String:
	return str(int(ml)) if absf(ml - roundf(ml)) < 0.01 else "%.1f" % ml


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
		legend += "%s: pH %s · реактивность %s (допуск %s)\n" % [product["name"], _fmt_ml(float(product["target_ph"])), _fmt_ml(float(product["target_reactivity"])), _fmt_ml(float(product["radius"]))]
	_notes_text.text = legend + "\nОсь X — кислотность pH (0–14). Ось Y — реактивность (−100…+100). Точка смеси должна попасть в кольцо цели продукта."


func _fill_notes() -> void:
	var notes := (_content.get_child(2).get_child(0) as Label)
	var sb := "— Смешивай по рецепту, но точка на карте важнее граммов. Налив меньше — можно долить, больше — только слить.\n"
	sb += "— Окно режима зависит от чистоты смеси: точная смесь — широкое окно, грязная — игольное ушко.\n"
	sb += "— Смена до 18:00. Время тратят дела: налив, слив, чтение, прогоны. Тыкать всё подряд — путь к нищете.\n"
	sb += "— Клиенты строже каждый раз, когда лаборатория получает новое оборудование. С такими темпами скоро потребуют философский камень.\n"
	sb += "— Читай этикетки: мутное не брать. Пахнет понедельником — значит, уже вторник.\n"
	notes.text = sb
