## TerminalOverlay — терминал заказов (§4.2): список заказов дня, приём кликом.
## Непринятый к концу дня заказ = −5 репутации (решение с последствиями).
class_name TerminalOverlay
extends OverlayPanel

var runner: DayRunner = null
var _list: VBoxContainer


func _init() -> void:
	panel_size = Vector2(760, 470)


func set_runner(p_runner: DayRunner) -> void:
	runner = p_runner


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ТЕРМИНАЛ ЗАКАЗОВ")
	var info := add_label(root, "Утренние заявки. Непринятые к концу смены портят репутацию (−5 за каждую).", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	info.custom_minimum_size = Vector2(0, 40)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func _refresh() -> void:
	for c: Node in _list.get_children():
		c.queue_free()
	if runner == null:
		return
	for o: Dictionary in runner.orders:
		var row := PanelContainer.new()
		var style := UITheme.make_flat_style(Color(0.05, 0.09, 0.06))
		style.set_border_width_all(2)
		style.border_color = UITheme.TERMINAL_GREEN if String(o["status"]) != "offered" else Color(0.3, 0.45, 0.35)
		row.add_theme_stylebox_override("panel", style)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row.add_child(hbox)
		var product := DB.get_product(String(o["product_id"]))
		var text := "%s\n%s ×%d · кач. ≥%d · оплата %d ₽" % [o["client"], String(product.get("name", "?")), int(o["qty"]), int(o["min_quality"]), int(o["reward"])]
		var forbid := String(o.get("forbid_reagent", ""))
		if not forbid.is_empty():
			text += "\n⚠ строго без %s (иначе брак)" % DB.get_reagent(forbid).get("name", forbid)
		var lbl := Label.new()
		lbl.text = text
		lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(lbl)
		match String(o["status"]):
			"offered":
				var btn := Button.new()
				btn.text = "[ ПРИНЯТЬ ]"
				btn.flat = true
				btn.focus_mode = Control.FOCUS_NONE
				btn.add_theme_color_override("font_color", UITheme.TERMINAL_GREEN)
				btn.add_theme_color_override("font_hover_color", Color.WHITE)
				btn.pressed.connect(_accept.bind(String(o["id"])))
				hbox.add_child(btn)
			"taken":
				add_status_label(hbox, "ПРИНЯТ", UITheme.TERMINAL_GREEN)
			"done":
				add_status_label(hbox, "ЗАКРЫТ · %d%%" % int(o["quality"]), UITheme.ACCENT)
			"failed":
				add_status_label(hbox, "ПРОВАЛ", UITheme.DANGER)
		_list.add_child(row)


func add_status_label(hbox: HBoxContainer, text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	lbl.add_theme_color_override("font_color", color)
	hbox.add_child(lbl)


func _accept(order_id: String) -> void:
	if runner != null and runner.accept_order(order_id):
		AudioBus.play("success", -8.0)
		EventBus.order_accepted.emit(order_id)
		_refresh()
