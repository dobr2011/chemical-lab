## HUD — верхняя полоса (день, часы, репутация, заказ) и нижняя подсказка (§3).
class_name HUD
extends Control

signal end_shift_requested
signal tutorial_requested

var _day_time: Label
var _rep: Label
var _money: Label
var _order: Label
var _hint: PanelContainer
var _hint_label: Label
var end_shift_btn: Button
var tutorial_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- Верхняя полоса ---
	var top := PanelContainer.new()
	top.name = "TopBar"
	var strip := UITheme.make_flat_style(UITheme.WINDOW)
	strip.border_width_bottom = 2
	strip.border_color = UITheme.EDGE
	top.add_theme_stylebox_override("panel", strip)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_bottom = 44
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	top.add_child(row)
	_day_time = _make_label(19)
	row.add_child(_day_time)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_rep = _make_label(19, UITheme.ACCENT)
	row.add_child(_rep)
	_money = _make_label(19, Color("#9be7c4"))
	row.add_child(_money)
	_order = _make_label(19)
	_order.mouse_filter = Control.MOUSE_FILTER_PASS
	_order.add_theme_color_override("font_color", UITheme.TERMINAL_GREEN)
	_order.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_order.custom_minimum_size.x = 180
	_order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_order)
	tutorial_btn = Button.new()
	tutorial_btn.text = "?"
	tutorial_btn.tooltip_text = "Повторить обучение первого заказа"
	tutorial_btn.custom_minimum_size.x = 36
	tutorial_btn.pressed.connect(func() -> void: tutorial_requested.emit())
	row.add_child(tutorial_btn)
	end_shift_btn = Button.new()
	end_shift_btn.text = "Закончить смену"
	end_shift_btn.flat = true
	end_shift_btn.focus_mode = Control.FOCUS_ALL
	end_shift_btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	end_shift_btn.add_theme_color_override("font_color", UITheme.ACCENT)
	end_shift_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	end_shift_btn.pressed.connect(func() -> void: AudioBus.play("click"); end_shift_requested.emit())
	row.add_child(end_shift_btn)

	# --- Нижняя подсказка ---
	_hint = PanelContainer.new()
	_hint.name = "HintBox"
	_hint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hint.add_theme_stylebox_override("panel", UITheme.make_pixel_panel(10.0))
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_left = -400
	_hint.offset_right = 400
	_hint.offset_top = -44
	_hint.offset_bottom = -8
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_hint_label.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_hint.add_child(_hint_label)


func _make_label(size: int, color: Color = UITheme.TEXT_WARM) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


## Обновить верхнюю полосу из состояния дня.
func refresh(runner: DayRunner) -> void:
	if runner == null:
		return
	_day_time.text = "ДЕНЬ %d · %s" % [runner.day, runner.clock_string()]
	_rep.text = "РЕПУТАЦИЯ %d" % runner.reputation
	_money.text = "₽ %d" % int(runner.money)
	_order.text = _order_text(runner)
	_order.tooltip_text = _order.text
	# Смену можно закончить досрочно, если всё взятое закрыто и приборы свободны
	end_shift_btn.visible = not runner.is_day_over()
	tutorial_btn.visible = runner.day == 1 and not runner.is_day_over()


func _order_text(runner: DayRunner) -> String:
	if not runner.batch.is_empty():
		return "ПАРТИЯ ГОТОВА — пневмопочта"
	var open := runner.taken_open()
	if not open.is_empty():
		var o: Dictionary = open[0]
		var product := DB.get_product(String(o["product_id"]))
		if not product.is_empty():
			return "ЗАКАЗ: %s ×%d (кач. ≥%d)" % [product["name"], int(o["qty"]), int(o["min_quality"])]
	for order: Dictionary in runner.orders:
		if String(order.get("status", "")) == "failed":
			return "ЕСТЬ БРАК — повторите заказ в терминале"
	return "ЗАКАЗ: возьмите на терминале" if runner.offered_count() > 0 else "Заявки смены обработаны"


## Подсказка снизу (hover-зоны и контекст).
func show_hint(text: String) -> void:
	_hint_label.text = text
	_hint.visible = not text.is_empty()


func hide_hint() -> void:
	_hint.visible = false
