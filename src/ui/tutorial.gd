## Контекстное обучение первого заказа. Подсказки видны и внутри приборов.
class_name TutorialDriver
extends CanvasLayer

var steps: Array = []
var idx := -1
var waiting := ""
var active := false
var room: Node
var card: PanelContainer
var message: Label
var detail: Label
var progress: Label
var action_button: Button
var skip_button: Button
var target: Control
var _outline: Panel
var _pointer: Label
var _highlight_zone: ZoneButton
var _recipe_seen := false
var _failure := ""
var _bounce := 0.0


func _ready() -> void:
	layer = 10
	_outline = Panel.new()
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := UITheme.make_box_style(Color.TRANSPARENT, UITheme.ACCENT)
	border.set_content_margin_all(0)
	_outline.add_theme_stylebox_override("panel", border)
	add_child(_outline)
	_pointer = _label(26, UITheme.ACCENT)
	_pointer.text = "▼"
	add_child(_pointer)
	card = PanelContainer.new()
	card.name = "TutorialCard"
	card.theme = UITheme.build()
	var style := UITheme.make_box_style(UITheme.WINDOW, UITheme.ACCENT)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	progress = _label(16, UITheme.ACCENT)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(progress)
	skip_button = Button.new()
	skip_button.text = "Пропустить"
	skip_button.flat = true
	skip_button.add_theme_font_size_override("font_size", 16)
	skip_button.pressed.connect(stop)
	head.add_child(skip_button)
	message = _label(20, UITheme.TEXT_WARM)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(message)
	detail = _label(18, UITheme.MUTED)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(detail)
	action_button = Button.new()
	action_button.add_theme_font_size_override("font_size", 20)
	action_button.pressed.connect(_on_action)
	box.add_child(action_button)
	stop()


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func start(p_steps: Array, p_room: Node) -> void:
	stop()
	room = p_room
	steps = p_steps.duplicate(true)
	_recipe_seen = false
	_failure = ""
	active = not steps.is_empty()
	idx = -1
	if active:
		_advance()
		_sync_progress()
		_refresh()


func stop() -> void:
	active = false
	if is_instance_valid(room) and is_instance_valid(room.mixing):
		room.mixing.set_tutorial_mode(false)
	target = null
	_set_zone(null)
	if card != null:
		card.hide()
		_outline.hide()
		_pointer.hide()


func notify(event: String) -> void:
	if not active:
		return
	if event == "begin" and waiting == "begin":
		_advance()
	_sync_progress()
	_refresh()


func _on_action() -> void:
	if waiting == "complete":
		stop()
	else:
		notify("begin")


func _advance() -> void:
	idx += 1
	if idx >= steps.size():
		stop()
		return
	waiting = String(steps[idx].get("until", ""))
	EventBus.tutorial_step.emit(String(steps[idx].get("id", "")))


func _go_to(event: String) -> void:
	for i: int in steps.size():
		if String(steps[i].get("until", "")) == event:
			if i != idx:
				idx = i - 1
				_advance()
			return


func _product_id() -> String:
	return "" if room.runner.orders.is_empty() else String(room.runner.orders[0]["product_id"])


func _recipe() -> Array:
	return DB.main_recipe(_product_id()).get("steps", [])


func _missing_ingredient() -> Dictionary:
	var tolerance: float = room.runner.pour_jitter() + 0.1
	for ingredient: Dictionary in _recipe():
		if room.runner.flask.amount_of(String(ingredient["reagent"])) < float(ingredient["ml"]) - tolerance:
			return ingredient
	return {}


func _wrong_mixture() -> bool:
	var allowed := {}
	for ingredient: Dictionary in _recipe():
		allowed[String(ingredient["reagent"])] = float(ingredient["ml"])
	for id: String in room.runner.reagents:
		var have: float = room.runner.flask.amount_of(id)
		if have > 0.001 and (not allowed.has(id) or have > float(allowed[id]) + room.runner.pour_jitter() + 0.1):
			return true
	return false


func _mixture_ready() -> bool:
	return not _recipe().is_empty() and not room.runner.flask.is_empty() and _missing_ingredient().is_empty() and not _wrong_mixture() and room.runner.mix_quality(_product_id()) >= 0.75


func _sync_progress() -> void:
	var order: Dictionary = room.runner.orders[0] if not room.runner.orders.is_empty() else {}
	var state := String(order.get("status", "offered"))
	if state == "done":
		_go_to("complete")
	elif not room.runner.batch.is_empty():
		_go_to("batch_sent")
	elif not room.runner.pending_run.is_empty():
		_go_to("run_finished" if room.reactor.started else "power_on")
	elif state == "failed":
		_failure = "Партия не прошла проверку. В терминале нажмите «Повторить»."
		_go_to("order_taken")
	elif waiting in ["power_on", "run_finished", "batch_sent"]:
		_failure = "При браке смесь теряется. Приготовим её заново."
		_go_to("mix_ready")
	elif waiting in ["device", "run_started"] and not _mixture_ready():
		_go_to("mix_ready")
	elif waiting == "mix_ready" and _mixture_ready():
		_failure = ""
		_go_to("device")
	elif state == "taken" and waiting in ["begin", "terminal", "order_taken"]:
		_failure = ""
		_go_to("recipe")
	elif waiting == "terminal" and room.terminal.visible:
		_advance()
	elif waiting == "recipe" and room.compositions.visible:
		_recipe_seen = true
		_advance()
	elif waiting == "recipe_closed" and _recipe_seen and not room.compositions.visible:
		_advance()
	elif waiting == "table" and room.mixing.visible:
		_advance()
	elif waiting == "device" and room.reactor.visible and room.reactor.chosen_vessel == _vessel():
		_advance()


func _vessel() -> String:
	var chain := OrderEvaluator.vessel_chain(DB.get_product(_product_id()))
	return "microreactor" if chain.is_empty() else String(chain[0])


func _process(delta: float) -> void:
	if not active or not is_instance_valid(room) or room.runner == null:
		return
	_bounce += delta * 6.0
	_sync_progress()
	_refresh()


func _open_overlay() -> OverlayPanel:
	for overlay: OverlayPanel in [room.mixing, room.reactor, room.terminal, room.book, room.board, room.compositions]:
		if overlay.visible:
			return overlay
	return null


func _button(parent: Node, text: String) -> Button:
	for node: Node in parent.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and not button.disabled and text in button.text:
			return button
	return null


func _refresh() -> void:
	if not active or room.runner == null:
		return
	card.show()
	progress.text = "МАРК СЕМЁНОВИЧ · %d / %d" % [idx + 1, steps.size()]
	message.text = String(steps[idx].get("text", ""))
	detail.text = ""
	action_button.visible = waiting in ["begin", "complete"]
	action_button.text = "Начать обучение" if waiting == "begin" else "Понятно, спасибо!"
	skip_button.visible = waiting != "complete"
	var overlay := _open_overlay()
	if overlay != null and waiting == "begin":
		action_button.hide()
	target = room.zones.get(String(steps[idx].get("focus", "")), null) as Control
	match waiting:
		"order_taken":
			if room.terminal.visible:
				target = _button(room.terminal, "ПОВТОРИТЬ" if not _failure.is_empty() else "ПРИНЯТЬ")
			else:
				message.text = "Откройте терминал заказов справа."
			detail.text = _failure
		"recipe":
			detail.text = "Ищем продукт «%s»." % DB.get_product(_product_id()).get("name", "")
		"recipe_closed":
			target = _button(overlay, "✕") if overlay != null else null
			detail.text = _recipe_text()
		"mix_ready":
			_mix_hint()
		"device":
			target = room.zones.get(_vessel(), null) as Control
			if room.mixing.visible:
				target = _button(room.mixing, "ГОТОВО")
				message.text = "Смесь готова. Нажмите «Готово», затем откройте прибор."
		"run_started":
			target = _button(room.reactor.launch_row, "ЗАПУСК") if room.reactor.visible else room.zones.get(_vessel(), null) as Control
		"power_on":
			target = room.reactor.slider
			var win: Vector2 = room.reactor.gauge.win
			detail.text = "Зона: %.1f–%.1f %s. До включения время прогона не идёт." % [win.x, win.y, room.reactor.gauge.unit_label]
			if room.reactor.slider.value >= win.x and room.reactor.slider.value <= win.y:
				target = room.reactor.power_btn
				message.text = "Мощность выставлена. Нажмите «Включить»."
		"run_finished":
			target = room.reactor.slider
			detail.text = "Верните стрелку в зону: вне неё можно быть не дольше 3 секунд." if room.reactor.outside_time > 1.0 else "Точная смесь и выдержка в зоне повышают качество партии."
		"batch_sent":
			if room.reactor.visible:
				target = _button(room.reactor.launch_row, "ОТПРАВИТЬ")
				detail.text = "Качество: %d%%. Нажмите «Отправить пневмопочтой»." % int(room.runner.batch.get("quality", 0))
		"complete":
			target = room.hud.end_shift_btn
			detail.text = "Оплата: %d ₽ · репутация: %d. Закройте окно и закончите смену сверху." % [int(room.runner.money), room.runner.reputation]
	# В другом окне сначала показываем путь обратно, не блокируя игру.
	if overlay != null and target is ZoneButton:
		target = _button(overlay, "✕")
		message.text = "Закройте это окно крестиком, чтобы продолжить обучение."
	if waiting in ["power_on", "run_finished"] and not room.reactor.visible:
		target = room.zones.get(_vessel(), null) as Control
		message.text = "Вернитесь к прибору: прогон продолжается в его окне."
	elif waiting == "complete" and overlay != null:
		target = _button(overlay, "✕")
	detail.visible = not detail.text.is_empty()
	_place_card(overlay)
	_show_target()


func _recipe_text() -> String:
	var parts: Array[String] = []
	for ingredient: Dictionary in _recipe():
		parts.append("%s — %.1f мл" % [DB.get_reagent(String(ingredient["reagent"])).get("name", ""), float(ingredient["ml"])])
	return "; ".join(parts)


func _mix_hint() -> void:
	var ingredient := _missing_ingredient()
	if not ingredient.is_empty():
		var required_id := String(ingredient["reagent"])
		var remaining: float = float(ingredient["ml"]) - room.runner.flask.amount_of(required_id)
		if float(room.runner.stocks.get(required_id, 0)) < remaining - room.runner.pour_jitter() - 0.1:
			message.text = "Реагента не хватает. Закончите смену и начните день заново в итогах."
			detail.text = "Перезапуск дня восстановит утренние запасы."
			var overlay := _open_overlay()
			target = _button(overlay, "✕") if overlay != null else room.hud.end_shift_btn
			return
	if not room.mixing.visible:
		target = room.zones["table"]
		message.text = "Нажмите на колбу над горелкой: приготовим смесь для заказа."
		detail.text = _failure
		return
	if _wrong_mixture() or (_missing_ingredient().is_empty() and not _mixture_ready()):
		message.text = "Состав отклонился от рецепта. Слейте смесь и приготовьте заново."
		detail.text = "Слив расходует реагенты и 15 минут смены."
		target = _button(room.mixing, "СЛИТЬ")
		return
	if ingredient.is_empty():
		return
	var id := String(ingredient["reagent"])
	var need := float(ingredient["ml"])
	var have: float = room.runner.flask.amount_of(id)
	message.text = "Добавьте %.1f мл «%s»." % [maxf(0, need - have), DB.get_reagent(id).get("name", id)]
	detail.text = "В колбе: %.1f / %.1f мл. Нажмите подсвеченную бутыль." % [have, need]
	target = room.mixing._bottle_by_id.get(id, null) as Control
	if room.mixing._pour_dim.visible:
		if room.mixing._pending_reagent != id:
			message.text = "Сейчас нужна другая бутыль. Нажмите «Отмена»."
			target = _button(room.mixing._pour_dialog, "ОТМЕНА")
		else:
			message.text = "Проверьте объём: %.1f мл. Затем нажмите «Налить»." % maxf(0, need - have)
			detail.text = "Объём меняется кнопками − / +. Небольшая дрожь при наливе допустима."
			target = _button(room.mixing._pour_dialog, "НАЛИТЬ")


func _place_card(overlay: OverlayPanel) -> void:
	var parent: Node = self
	var width := 570.0
	var pos := Vector2(24, 60)
	if overlay == room.mixing:
		if room.mixing._pour_dim.visible:
			width = 310.0
			pos = Vector2(18, 60)
		else:
			parent = room.mixing.body
			width = 0
	elif overlay != null:
		parent = overlay.body
		width = 0
	room.mixing.set_tutorial_mode(parent == room.mixing.body)
	if card.get_parent() != parent:
		card.reparent(parent, false)
		if parent is VBoxContainer:
			parent.move_child(card, parent.get_child_count() - 2 if parent == room.mixing.body else 1)
	if parent == self:
		card.custom_minimum_size = Vector2(width, 0)
		card.size = Vector2(width, 0)
		card.position = pos
	else:
		card.custom_minimum_size = Vector2.ZERO
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _set_zone(zone: ZoneButton) -> void:
	if _highlight_zone == zone:
		return
	if is_instance_valid(_highlight_zone):
		_highlight_zone.set_highlight(false)
	_highlight_zone = zone
	if zone != null:
		zone.set_highlight(true)


func _show_target() -> void:
	_set_zone(target as ZoneButton)
	var show_target := is_instance_valid(target) and target.is_visible_in_tree()
	_outline.visible = show_target and not target is ZoneButton
	_pointer.visible = show_target
	if not show_target:
		return
	var rect := target.get_global_rect()
	_outline.position = rect.position - Vector2(3, 3)
	_outline.size = rect.size + Vector2(6, 6)
	_pointer.position = Vector2(rect.get_center().x - 10, maxf(0, rect.position.y - 32 + sin(_bounce) * 3))
