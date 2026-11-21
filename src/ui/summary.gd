## SummaryOverlay — сводка дня (§4.10): итог заказов, репутация, фраза дня,
## предупреждение/увольнение, кнопки продолжения и рестарта дня (всё мышью).
class_name SummaryOverlay
extends OverlayPanel

signal continue_pressed
signal restart_pressed

var last_summary: Dictionary = {}
var _lines_box: VBoxContainer
var _phrase_label: Label
var _stats_label: Label
var _btn_row: HBoxContainer


func _init() -> void:
	dismissible = false
	panel_size = Vector2(760, 560)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "СМЕНА ОКОНЧЕНА")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_lines_box = VBoxContainer.new()
	_lines_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_lines_box)
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", UITheme.make_box_style(UITheme.PANEL, UITheme.EDGE))
	root.add_child(stats_panel)
	_stats_label = add_label(stats_panel, "", UITheme.FONT_SIZE)
	_phrase_label = add_label(root, "", UITheme.FONT_SIZE, UITheme.ACCENT)
	_phrase_label.custom_minimum_size = Vector2(0, 60)
	_btn_row = HBoxContainer.new()
	_btn_row.add_theme_constant_override("separation", 16)
	root.add_child(_btn_row)


func show_summary(s: Dictionary) -> void:
	last_summary = s
	var fired := bool(s.get("fired", false))
	var warning := bool(s.get("warning", false))
	if fired:
		AudioBus.play("doomer", -4.0)
	if fired:
		title_label.text = "КАЗЁННЫМ ПОРЯДКОМ ВЫ УВОЛЕНЫ"
		title_label.add_theme_color_override("font_color", UITheme.DANGER)
	else:
		title_label.text = "СМЕНА ОКОНЧЕНА · ДЕНЬ %d" % int(s.get("day", 1))
		title_label.add_theme_color_override("font_color", UITheme.ACCENT)
	# Строки заказов
	for c: Node in _lines_box.get_children():
		_lines_box.remove_child(c)
		c.queue_free()
	for line: Dictionary in s.get("lines", []):
		var kind := String(line.get("kind", ""))
		var color := UITheme.TERMINAL_GREEN if kind == "ok" else (UITheme.DANGER if kind == "fail" else Color(0.7, 0.75, 0.8))
		var mark := "✓ " if bool(line.get("passed", false)) else ("✗ " if kind == "fail" else "· ")
		add_label(_lines_box, mark + String(line.get("text", "")), UITheme.FONT_SIZE_SMALL, color)
	if int(s.get("unaccepted", 0)) > 0:
		add_label(_lines_box, "· Непринятых заявок: %d (по −5 репутации)" % int(s["unaccepted"]), UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	if bool(s.get("idle", false)):
		add_label(_lines_box, "⚠ СМЕНА ПРОСТОЯЛА: ни заказа, ни капли. Марк: «Ставка платится за работу, не за присутствие». Предупреждение.", UITheme.FONT_SIZE_SMALL, UITheme.DANGER)
	if warning and not fired:
		add_label(_lines_box, "⚠ РЕПУТАЦИЯ НИЖЕ 40: предупреждение Марка. Следующее — увольнение.", UITheme.FONT_SIZE_SMALL, UITheme.DANGER)
	_stats_label.text = "Заработано: %d ₽  ·  Репутация: %d → %d (%+d)  ·  Время смены: %d мин" % [
		int(float(s.get("money", 0.0))),
		int(s.get("rep_start", 0)),
		int(s.get("rep_end", 0)),
		int(s.get("rep_delta", 0)),
		int(float(s.get("time_spent_min", 0.0))),
	]
	_phrase_label.text = "«%s»" % DB.phrase(String(s.get("result_key", "ok")))
	# Кнопки
	for c: Node in _btn_row.get_children():
		_btn_row.remove_child(c)
		c.queue_free()
	if fired:
		var fired_note := add_label(_btn_row, "Пропуск сдайте охране.", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
		fired_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_button(_btn_row, "[ НОВЫЙ ЛАБОРАНТ ]", func() -> void: continue_pressed.emit(), true)
	else:
		add_button(_btn_row, "[ ПРОДОЛЖИТЬ ]", func() -> void: continue_pressed.emit(), true)
		add_button(_btn_row, "[ НАЧАТЬ ДЕНЬ ЗАНОВО ]", func() -> void: restart_pressed.emit())
	open()
