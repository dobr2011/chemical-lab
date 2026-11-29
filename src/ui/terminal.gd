## TerminalOverlay — терминал заказов (§4.2): список заказов дня, приём кликом.
## Непринятый к концу дня заказ = −5 репутации (решение с последствиями).
class_name TerminalOverlay
extends OverlayPanel

var runner: DayRunner = null
var _list: VBoxContainer
var _briefing: Label


func _init() -> void:
	panel_size = Vector2(906, 528)
	backdrop = UITheme.DEVICE_DIM


func set_runner(p_runner: DayRunner) -> void:
	runner = p_runner


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ТЕРМИНАЛ ЗАКАЗОВ")
	add_label(root, "Утренние заявки. Каждая непринятая заявка к концу смены стоит 5 репутации.", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	_briefing = add_label(root, "", UITheme.FONT_SIZE_SMALL, UITheme.ACCENT)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)


func _refresh() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if runner == null:
		return
	var notes: Array[String] = []
	for event: Dictionary in runner.day_events:
		if not String(event.get("text", "")).is_empty():
			notes.append(String(event["text"]))
	_briefing.text = "УСЛОВИЯ СМЕНЫ\n" + "\n".join(notes)
	_briefing.visible = not notes.is_empty()
	if runner.orders.is_empty():
		add_label(_list, "На эту смену заявок нет.", UITheme.FONT_SIZE, UITheme.MUTED)
		return
	for o: Dictionary in runner.orders:
		var state := String(o["status"])
		var accepted := state == "taken"
		var row := PanelContainer.new()
		row.custom_minimum_size.y = 100
		var style := UITheme.make_box_style(Color("#1b281d") if accepted else UITheme.WINDOW,
			UITheme.TERMINAL_GREEN if accepted else UITheme.EDGE)
		if state == "failed":
			style.border_color = UITheme.DANGER
		style.set_content_margin_all(12)
		row.add_theme_stylebox_override("panel", style)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row.add_child(hbox)
		var product := DB.get_product(String(o["product_id"]))
		var minq := OrderEvaluator.effective_min_quality(int(o["min_quality"]), runner.difficulty_shift, int(runner._rule("upgrade_shift.min_quality_bonus", 5)))
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(details)
		add_label(details, String(o["client"]))
		add_label(details, "%s ×%d · кач. ≥%d%% · оплата %d ₽" % [product.get("name", "?"), o["qty"], minq, int(o["reward"]) * int(o["qty"])], UITheme.FONT_SIZE_SMALL, UITheme.TEXT_WARM)
		var hint := String(product.get("client_hint", ""))
		if not hint.is_empty():
			add_label(details, hint, UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
		var forbid := String(o.get("forbid_reagent", ""))
		if not forbid.is_empty():
			add_label(details, "Строго без %s (иначе брак)" % DB.get_reagent(forbid).get("name", forbid), UITheme.FONT_SIZE_SMALL, UITheme.DANGER)
		match state:
			"offered", "failed":
				var btn := Button.new()
				btn.text = "[ ПОВТОРИТЬ ]" if o["status"] == "failed" else "[ ПРИНЯТЬ ]"
				btn.flat = true
				btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				btn.focus_mode = Control.FOCUS_ALL
				btn.add_theme_color_override("font_color", UITheme.ACCENT)
				btn.add_theme_color_override("font_hover_color", Color.WHITE)
				btn.pressed.connect(_accept.bind(String(o["id"])))
				hbox.add_child(btn)
			"taken":
				add_status_label(hbox, "ПРИНЯТ", UITheme.TERMINAL_GREEN)
			"done":
				add_status_label(hbox, "ЗАКРЫТ · %d%%" % int(o["quality"]), UITheme.ACCENT)
		_list.add_child(row)


func add_status_label(hbox: HBoxContainer, text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	lbl.add_theme_color_override("font_color", color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(lbl)


func _accept(order_id: String) -> void:
	if runner != null and runner.accept_order(order_id):
		AudioBus.play("success", -8.0)
		EventBus.order_accepted.emit(order_id)
		_refresh()
