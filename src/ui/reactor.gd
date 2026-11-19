## ReactorOverlay — мини-игра реактора/автоклава (§4.4): стрелка дрейфует,
## игрок держит её в окне ползунком и кнопками [−]/[+]. Вне окна >3 с — брак.
## Цепочка сосудов (Прототип-Ω) продолжается в этом же окне прибора.
class_name ReactorOverlay
extends OverlayPanel

const FAIL_OUTSIDE_SEC := 3.0

var runner: DayRunner = null
var chosen_vessel := "microreactor"
var active := false            # идёт мини-игра
var elapsed := 0.0
var in_window_time := 0.0
var outside_time := 0.0
var slider_base := 0.0
var drift_offset := 0.0
var drift_dir := 1.0
var drift_speed := 4.0
var drift_timer := 1.0
var drift_override := NAN      # тесты: фиксируем дрейф
var run_seconds := 8.0
var alarm_played := false

var gauge: Dial
var slider: HSlider
var minus_btn: Button
var plus_btn: Button
var launch_row: HBoxContainer
var info: Label
var timer_label: Label
var action_row: HBoxContainer


func _init() -> void:
	panel_size = Vector2(860, 520)


func set_runner(p_runner: DayRunner) -> void:
	runner = p_runner


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ПРИБОР")
	info = add_label(root, "", UITheme.FONT_SIZE_SMALL)
	info.custom_minimum_size = Vector2(0, 44)
	gauge = Dial.new()
	root.add_child(gauge)
	timer_label = add_label(root, "", UITheme.FONT_SIZE)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 150.0
	slider.step = 0.25
	slider.custom_minimum_size = Vector2(640, 28)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v: float) -> void: slider_base = float(v))
	root.add_child(slider)
	launch_row = HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 10)
	root.add_child(launch_row)
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	minus_btn = Button.new()
	minus_btn.text = "[ − ]"
	plus_btn = Button.new()
	plus_btn.text = "[ + ]"
	for b: Button in [minus_btn, plus_btn]:
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
		b.add_theme_color_override("font_color", UITheme.TEXT_WARM)
		b.add_theme_color_override("font_hover_color", UITheme.ACCENT)
	minus_btn.pressed.connect(func() -> void: _nudge(-3.0))
	plus_btn.pressed.connect(func() -> void: _nudge(3.0))
	ctrl_row.add_child(minus_btn)
	ctrl_row.add_child(plus_btn)
	root.add_child(ctrl_row)
	action_row = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	root.add_child(action_row)


func _nudge(delta_units: float) -> void:
	slider.value = clampf(slider.value + delta_units, slider.min_value, slider.max_value)
	slider_base = slider.value
	AudioBus.play("click", -10.0)


func _process(delta: float) -> void:
	if visible and active:
		_tick(delta)


## Открыть прибор: если идёт прогон — продолжить; если партия — отправка; иначе выбор запуска.
func open_for(vessel: String) -> void:
	chosen_vessel = vessel
	visible = true
	_refresh()
	if active:
		pass  # мини-игра продолжается
	elif runner != null and not runner.pending_run.is_empty():
		_start_stage()
	elif runner != null and not runner.batch.is_empty():
		_show_batch()
	else:
		_show_launch()


func _refresh() -> void:
	# базовая перерисовка — детали наполняют _show_launch/_start_stage/_show_batch
	pass


func _axis_for(vessel: String) -> Vector2:
	return Vector2(0, 20) if vessel == "autoclave" else Vector2(0, 150)


func _unit_for(vessel: String) -> String:
	return "атм" if vessel == "autoclave" else "°C"


func _show_launch() -> void:
	active = false
	_header_for(chosen_vessel)
	gauge.set_axis(_axis_for(chosen_vessel), _unit_for(chosen_vessel))
	gauge.set_window(Vector2.ZERO)
	gauge.set_arrow(-999)
	gauge.set_alert(0)
	slider.visible = false
	minus_btn.visible = false
	plus_btn.visible = false
	timer_label.text = ""
	info.text = "Смесь в колбе: %s мл. Выберите продукт и запустите прибор. Окно режима зависит от чистоты смеси." % "%.1f" % runner.flask.total_ml()
	for c: Node in launch_row.get_children():
		c.queue_free()
	for o: Dictionary in runner.taken_open():
		var pid := String(o["product_id"])
		var product := DB.get_product(pid)
		var chain := OrderEvaluator.vessel_chain(product)
		if not chain.has(chosen_vessel):
			continue
		var btn := Button.new()
		btn.text = "[ ЗАПУСК: %s ]" % product.get("name", "?")
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_color_override("font_color", UITheme.ACCENT)
		btn.pressed.connect(func() -> void: _launch(pid))
		launch_row.add_child(btn)
	if launch_row.get_child_count() == 0:
		info.text = "Нет заказов под этот прибор. Загляните в терминал."


func _launch(product_id: String) -> void:
	var res := runner.start_run(product_id)
	if not bool(res["ok"]):
		info.text = "Запуск невозможен: %s" % _error_text(String(res["error"]))
		return
	AudioBus.play("bubble")
	_start_stage()


## Настроить текущую ступень (старт или продолжение цепочки).
func _start_stage() -> void:
	var run: Dictionary = runner.pending_run
	active = true
	elapsed = 0.0
	in_window_time = 0.0
	outside_time = 0.0
	drift_offset = 0.0
	drift_timer = 0.0
	alarm_played = false
	run_seconds = float(run.get("seconds", 8.0))
	var window: Array = run.get("window", [])
	var vessel := String(run.get("vessel", chosen_vessel))
	_header_for(vessel)
	gauge.set_axis(_axis_for(vessel), _unit_for(vessel))
	gauge.set_window(Vector2(float(window[0]), float(window[1])) if window.size() == 2 else Vector2.ZERO)
	slider.min_value = _axis_for(vessel).x
	slider.max_value = _axis_for(vessel).y
	slider.visible = true
	minus_btn.visible = true
	plus_btn.visible = true
	slider_base = ((float(window[0]) + float(window[1])) * 0.5) if window.size() == 2 else slider.min_value
	slider.value = slider_base
	action_row.visible = false


func _header_for(vessel: String) -> void:
	if title_label != null:
		title_label.text = "МИКРОРЕАКТОР" if vessel == "microreactor" else "АВТОКЛАВ"


func _tick(delta: float) -> void:
	if is_finite(drift_override):
		drift_speed = absf(drift_override)
		drift_dir = signf(drift_override)
		drift_offset += drift_dir * drift_speed * delta
	else:
		drift_timer -= delta
		if drift_timer <= 0.0:
			drift_dir = 1.0 if randf() > 0.5 else -1.0
			drift_speed = randf_range(3.0, 7.0)
			drift_timer = randf_range(0.8, 1.6)
		drift_offset += drift_dir * drift_speed * delta
	var arrow := slider_base + drift_offset
	elapsed += delta
	var run: Dictionary = runner.pending_run
	var window: Array = run.get("window", [])
	var inside := window.size() == 2 and arrow >= float(window[0]) and arrow <= float(window[1])
	if inside:
		in_window_time += delta
		outside_time = maxf(0.0, outside_time - delta * 0.5)
		gauge.set_alert(0)
	else:
		outside_time += delta
		gauge.set_alert(minf(1.0, outside_time / FAIL_OUTSIDE_SEC))
		if outside_time > FAIL_OUTSIDE_SEC * 0.5 and not alarm_played:
			alarm_played = true
			AudioBus.play("alarm", -4.0)
	gauge.set_arrow(arrow)
	timer_label.text = "прогон: %.1f / %.1f с  ·  вне окна: %.1f с (лимит 3.0)" % [elapsed, run_seconds, outside_time]
	if outside_time > FAIL_OUTSIDE_SEC:
		_fail_run()
		return
	if elapsed >= run_seconds:
		_finish_stage(in_window_time / maxf(0.001, elapsed))


func _finish_stage(q2_stage: float) -> void:
	active = false
	var res := runner.report_run(q2_stage)
	if bool(res.get("next", false)):
		AudioBus.play("success", -10.0)
		_start_stage()
		return
	if bool(res.get("done", false)):
		_show_batch()


func _fail_run() -> void:
	active = false
	runner.cancel_run()
	AudioBus.play("alarm")
	gauge.set_alert(1)
	info.text = "БРАК: стрелка вне окна дольше 3 секунд. Партия потеряна, реактивы сгорели."
	timer_label.text = ""
	for c: Node in launch_row.get_children():
		c.queue_free()
	var btn := add_button(launch_row, "[ ЗАКРЫТЬ ]", close_panel)
	btn.add_theme_color_override("font_color", UITheme.DANGER)
	EventBus.run_failed.emit()


func _show_batch() -> void:
	active = false
	var product := DB.get_product(String(runner.batch.get("product_id", "")))
	var q := int(runner.batch.get("quality", 0))
	info.text = "Партия «%s» готова. Качество: %d%%. Отправьте пневмопочтой." % [product.get("name", "?"), q]
	timer_label.text = ""
	AudioBus.play("success")
	EventBus.run_finished.emit(String(runner.batch.get("product_id", "")), q)
	for c: Node in launch_row.get_children():
		c.queue_free()
	add_button(launch_row, "[ ОТПРАВИТЬ ПНЕВМОПОЧТОЙ ]", _send_batch, true)


func _send_batch() -> void:
	var res := runner.close_batch()
	for c: Node in launch_row.get_children():
		c.queue_free()
	if not bool(res["ok"]):
		info.text = "Отправка невозможна: %s" % _error_text(String(res["error"]))
		return
	if bool(res.get("free", false)):
		info.text = "Капсула уехала, но заказа под неё не было — продукт ушёл в стол. (%d%%)" % int(res.get("quality", 0))
	else:
		var verdict := "ЗАЧТЁН" if bool(res.get("passed", false)) else "ПРОВАЛ"
		info.text = "Свист — капсула уехала! Заказ %s: %s, качество %d%%, репутация %+d." % [String(res.get("order_id", "?")), verdict, int(res.get("quality", 0)), int(res.get("rep_delta", 0))]
		EventBus.order_closed.emit(String(res.get("order_id", "")), bool(res.get("passed", false)), int(res.get("quality", 0)))
	EventBus.batch_sent.emit(String(res.get("order_id", "")), bool(res.get("free", false)))
	EventBus.time_spent.emit(runner.minute)
	add_button(launch_row, "[ ЗАКРЫТЬ ]", close_panel)


func _error_text(code: String) -> String:
	match code:
		"day_over":
			return "18:00 — смена окончена."
		"no_time":
			return "На прогон не хватает времени до конца смены."
		"batch_pending":
			return "Сначала отправьте готовую партию."
		"maintenance":
			return "Прибор на профилактике."
		"forbidden":
			return "Заказ строго без этого реагента! Слейте смесь на столе и приготовьте заново."
		_:
			return "прибор занят или смесь не подготовлена"
