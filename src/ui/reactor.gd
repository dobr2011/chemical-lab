class_name ReactorOverlay
extends OverlayPanel

const FAIL_OUTSIDE_SEC := 3.0
const AUTOCLAVE_ART := preload("res://assets/img/autoclave-front.jpg")
const AUTOCLAVE_CUTOUT := preload("res://assets/img/autoclave-cutout.gdshader")
const AUTOCLAVE_REGION := Rect2(460, 155, 350, 367)

var runner: DayRunner = null
var chosen_vessel := "microreactor"
var active := false
var powered := false
var started := false
var temp := 20.0
var elapsed := 0.0
var in_window_time := 0.0
var outside_time := 0.0
var slider_base := 0.0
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
var power_btn: Button
var _chamber: VBoxContainer
var _chamber_status: Label
var _pressure: Label
var _cycle_progress: ProgressBar
var _cycle_time: Label
var _device_loop := ""
var reaction: ReactionView
var reaction_color := Color.WHITE
var reaction_fill := 0.0


func _init() -> void:
	panel_size = Vector2(906, 528)
	backdrop = UITheme.DEVICE_DIM


func set_runner(p_runner: DayRunner) -> void:
	if runner != p_runner:
		active = false
		_sync_device_audio()
	runner = p_runner


func _build_body(root: VBoxContainer) -> void:
	root.add_theme_constant_override("separation", 8)
	add_header(root, "ПРИБОР")
	info = add_label(root, "", UITheme.FONT_SIZE, UITheme.MUTED)
	info.custom_minimum_size.y = 60
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)
	var readouts := HBoxContainer.new()
	readouts.add_theme_constant_override("separation", 24)
	root.add_child(readouts)
	reaction = ReactionView.new()
	readouts.add_child(reaction)
	_chamber = VBoxContainer.new()
	_chamber.custom_minimum_size.x = 226
	_chamber.alignment = BoxContainer.ALIGNMENT_CENTER
	_chamber.add_theme_constant_override("separation", 8)
	readouts.add_child(_chamber)
	var art := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = AUTOCLAVE_ART
	atlas.region = AUTOCLAVE_REGION
	art.texture = atlas
	var cutout := ShaderMaterial.new()
	cutout.shader = AUTOCLAVE_CUTOUT
	art.material = cutout
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(190, 162)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chamber.add_child(art)
	_chamber_status = add_label(_chamber, "ОЖИДАНИЕ", UITheme.FONT_SIZE, UITheme.MUTED)
	_chamber_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chamber.hide()
	var metrics := VBoxContainer.new()
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.add_theme_constant_override("separation", 4)
	readouts.add_child(metrics)
	_pressure = add_label(metrics, "", UITheme.FONT_SIZE, UITheme.MUTED)
	_pressure.hide()
	gauge = Dial.new()
	metrics.add_child(gauge)
	slider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 150.0
	slider.step = 0.25
	slider.custom_minimum_size = Vector2(640, 34)
	slider.focus_mode = Control.FOCUS_ALL
	slider.value_changed.connect(func(v: float) -> void:
		slider_base = v
		if active:
			_readout()
	)
	metrics.add_child(slider)
	timer_label = add_label(metrics, "", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cycle_progress = ProgressBar.new()
	_cycle_progress.custom_minimum_size.y = 14
	_cycle_progress.show_percentage = false
	_cycle_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cycle_progress.add_theme_stylebox_override("background", UITheme.make_box_style(UITheme.PANEL_LIGHT, UITheme.EDGE))
	var progress_fill := UITheme.make_flat_style(UITheme.ACCENT)
	progress_fill.set_content_margin_all(0)
	_cycle_progress.add_theme_stylebox_override("fill", progress_fill)
	metrics.add_child(_cycle_progress)
	_cycle_time = add_label(metrics, "", UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	_cycle_progress.hide()
	_cycle_time.hide()
	launch_row = HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 10)
	launch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(launch_row)
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	minus_btn = Button.new()
	minus_btn.text = "[ − ]"
	plus_btn = Button.new()
	plus_btn.text = "[ + ]"
	for b: Button in [minus_btn, plus_btn]:
		b.flat = false
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
		b.add_theme_color_override("font_color", UITheme.TEXT_WARM)
		b.add_theme_color_override("font_hover_color", UITheme.ACCENT)
	minus_btn.pressed.connect(func() -> void: _nudge(-3.0))
	plus_btn.pressed.connect(func() -> void: _nudge(3.0))
	ctrl_row.add_child(minus_btn)
	ctrl_row.add_child(plus_btn)
	power_btn = add_button(ctrl_row, "ВКЛЮЧИТЬ", _toggle_power, true)
	root.add_child(ctrl_row)
	var footer_space := Control.new()
	footer_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(footer_space)
	visibility_changed.connect(_sync_device_audio)



func _nudge(delta_units: float) -> void:
	slider.value = clampf(slider.value + delta_units, slider.min_value, slider.max_value)
	slider_base = slider.value
	AudioBus.play("click", -10.0)


func _process(delta: float) -> void:
	if visible and active:
		_tick(delta)


func open_for(vessel: String) -> void:
	chosen_vessel = vessel
	visible = true
	if active:
		return
	if not runner.pending_run.is_empty():
		_start_stage()
	elif not runner.batch.is_empty():
		_show_batch()
	else:
		_show_launch()


func _clear_actions() -> void:
	for btn: Node in launch_row.get_children():
		launch_row.remove_child(btn)
		btn.queue_free()


func _controls(show_controls: bool) -> void:
	slider.visible = show_controls
	timer_label.visible = show_controls
	power_btn.get_parent().visible = show_controls


func _axis_for(vessel: String) -> Vector2:
	return Vector2(0, 20) if vessel == "autoclave" else Vector2(0, 150)


func _unit_for(vessel: String) -> String:
	return "атм" if vessel == "autoclave" else "°C"


func _show_launch() -> void:
	active = false
	reaction_color = runner.flask.color(DB.reagents)
	reaction_fill = runner.flask.total_ml() / 100.0
	reaction.show_phase("СМЕСЬ", reaction_color, reaction_fill)
	info.add_theme_color_override("font_color", UITheme.MUTED)
	_header_for(chosen_vessel)
	gauge.set_axis(_axis_for(chosen_vessel), _unit_for(chosen_vessel))
	gauge.set_window(Vector2.ZERO)
	gauge.set_arrow(-999)
	gauge.set_alert(0)
	_controls(false)
	timer_label.text = ""
	if _chamber.visible:
		_pressure.text = "Давление цикла"
		_cycle_progress.value = 0
		_cycle_time.text = "Цикл не начат"
		_set_chamber_status("ОЖИДАНИЕ", UITheme.MUTED)
	info.text = "Смесь в колбе: %s мл. Выберите продукт и запустите прибор. Окно режима зависит от чистоты смеси." % "%.1f" % runner.flask.total_ml()
	_clear_actions()
	for o: Dictionary in runner.taken_open():
		var pid := String(o["product_id"])
		var product := DB.get_product(pid)
		var chain := OrderEvaluator.vessel_chain(product)
		if chain.is_empty() or chain[0] != chosen_vessel:
			continue
		var ceiling := OrderEvaluator.run_quality(runner.mix_quality(pid), 1.0, runner._rule("quality.w1", 0.7), runner._rule("quality.w2", 0.3))
		var needed := OrderEvaluator.effective_min_quality(int(o["min_quality"]), runner.difficulty_shift, int(runner._rule("upgrade_shift.min_quality_bonus", 5)))
		if not runner.flask.is_empty() and ceiling < needed:
			info.text = "Состав неточен: даже идеальный нагрев даст не больше %d%%, а нужно %d%%. Вернитесь к колбе и исправьте смесь." % [ceiling, needed]
			info.add_theme_color_override("font_color", UITheme.DANGER)
		var btn := Button.new()
		btn.text = "[ ЗАПУСК ЦИКЛА: %s ]" % product.get("name", "?") if _chamber.visible else "[ ЗАПУСК: %s ]" % product.get("name", "?")
		btn.flat = false
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_color_override("font_color", UITheme.ACCENT)
		UITheme.tint_action(btn, UITheme.ACCENT)
		btn.pressed.connect(func() -> void: _launch(pid))
		launch_row.add_child(btn)
	if launch_row.get_child_count() == 0:
		info.text = "Нет заказов под этот прибор. Загляните в терминал."
	elif _chamber.visible and runner.flask.is_empty():
		info.text = "Автоклав свободен. Подготовьте смесь на рабочем столе."


func _launch(product_id: String) -> void:
	var res := runner.start_run(product_id)
	if not bool(res["ok"]):
		info.text = "Запуск невозможен: %s" % _error_text(String(res["error"]))
		info.add_theme_color_override("font_color", UITheme.DANGER)
		return
	AudioBus.play("click", -10.0)
	_start_stage()


func _start_stage() -> void:
	var run: Dictionary = runner.pending_run
	active = true
	elapsed = 0.0
	in_window_time = 0.0
	outside_time = 0.0
	powered = false
	started = false
	reaction.show_phase("СМЕСЬ", reaction_color, reaction_fill)
	_sync_device_audio()
	_clear_actions()
	alarm_played = false
	run_seconds = float(run.get("seconds", 8.0))
	var window: Array = run.get("window", [])
	var vessel := String(run.get("vessel", chosen_vessel))
	_header_for(vessel)
	gauge.set_axis(_axis_for(vessel), _unit_for(vessel))
	gauge.set_window(Vector2(float(window[0]), float(window[1])) if window.size() == 2 else Vector2.ZERO)
	slider.min_value = _axis_for(vessel).x
	slider.max_value = _axis_for(vessel).y
	temp = 1.0 if vessel == "autoclave" else 20.0
	gauge.set_arrow(temp)
	gauge.set_alert(0)
	slider.value = slider.min_value
	slider_base = slider.value
	_controls(true)
	power_btn.text = "ВКЛЮЧИТЬ"
	if vessel == "autoclave":
		info.text = "Установите давление в пределах зелёной зоны и включите нагрев."
	else:
		info.text = "Цель %.1f–%.1f °C. Выставьте мощность под зелёной зоной и включите прибор." % [gauge.win.x, gauge.win.y]
	info.add_theme_color_override("font_color", UITheme.MUTED)
	_readout()


func _toggle_power() -> void:
	powered = not powered
	started = true
	reaction.show_phase("НАГРЕВ" if powered else "ПАУЗА", reaction_color, reaction_fill, powered)
	power_btn.text = "ВЫКЛЮЧИТЬ" if powered else "ВКЛЮЧИТЬ"
	AudioBus.play("click")
	_sync_device_audio()
	_readout()


func _sync_device_audio() -> void:
	var next := ""
	if active and powered and is_visible_in_tree():
		next = "autoclave_steam" if gauge.unit_label == "атм" else "reactor_boil"
	if next == _device_loop:
		return
	_stop_device_audio()
	if not next.is_empty():
		_device_loop = next
		AudioBus.play_loop(next, -9.0)


func _stop_device_audio() -> void:
	if not _device_loop.is_empty():
		AudioBus.stop_loop(_device_loop)
		_device_loop = ""


func _exit_tree() -> void:
	_stop_device_audio()


func _readout() -> void:
	if _chamber.visible:
		_pressure.text = "Давление %.1f атм  →  %.1f–%.1f атм" % [temp, gauge.win.x, gauge.win.y]
		_cycle_progress.value = 100.0 * elapsed / maxf(0.001, run_seconds)
		_cycle_time.text = "Время цикла %.1f / %.1f с" % [elapsed, run_seconds]
		var cycle_state := "ЦИКЛ ИДЁТ" if powered else ("НАГРЕВ ВЫКЛЮЧЕН" if started else "ГОТОВ К ЦИКЛУ")
		_set_chamber_status(cycle_state, UITheme.TERMINAL_GREEN if powered else UITheme.MUTED)
		timer_label.text = "Уставка %.2f атм · вне окна %.1f / %.0f с" % [slider.value, outside_time, FAIL_OUTSIDE_SEC]
		timer_label.add_theme_color_override("font_color", UITheme.DANGER if outside_time > FAIL_OUTSIDE_SEC * 0.5 else UITheme.MUTED)
		return
	var pct := roundi(100.0 * slider.value / slider.max_value)
	timer_label.text = "%.1f %s · мощность %d%% · прогон %.1f / %.0f с · вне окна %.1f / %.0f с" % [
		temp, gauge.unit_label, pct, elapsed, run_seconds, outside_time, FAIL_OUTSIDE_SEC,
	]
	timer_label.add_theme_color_override("font_color", UITheme.DANGER if outside_time > FAIL_OUTSIDE_SEC * 0.5 else UITheme.MUTED)


func _header_for(vessel: String) -> void:
	var autoclave := vessel == "autoclave"
	title_label.text = "АВТОКЛАВ" if autoclave else "МИКРОРЕАКТОР"
	_chamber.visible = autoclave
	_pressure.visible = autoclave
	_cycle_progress.visible = autoclave
	_cycle_time.visible = autoclave
	gauge.custom_minimum_size.x = 420 if autoclave else 640
	reaction.visible = true
	slider.custom_minimum_size.x = gauge.custom_minimum_size.x
	minus_btn.tooltip_text = "Уменьшить установленное давление" if autoclave else "Уменьшить мощность"
	plus_btn.tooltip_text = "Увеличить установленное давление" if autoclave else "Увеличить мощность"


func _set_chamber_status(text: String, color: Color) -> void:
	_chamber_status.text = text
	_chamber_status.add_theme_color_override("font_color", color)


func _tick(delta: float) -> void:
	if not started or not active:
		return
	var ambient := 1.0 if gauge.unit_label == "атм" else 20.0
	var target := ambient
	if powered:
		var drift := sin(elapsed * 1.4) * gauge.axis.y * 0.018
		if is_finite(drift_override):
			drift = drift_override
		target = clampf(slider_base + drift, ambient, gauge.axis.y)
	temp = lerpf(temp, target, 1.0 - exp(-delta * 2.2))
	var arrow := temp
	elapsed += delta
	var run: Dictionary = runner.pending_run
	var window: Array = run.get("window", [])
	var inside := window.size() == 2 and arrow >= float(window[0]) and arrow <= float(window[1])
	if inside:
		in_window_time += delta
		outside_time = 0.0
		alarm_played = false
		gauge.set_alert(0)
	else:
		outside_time += delta
		gauge.set_alert(minf(1.0, outside_time / FAIL_OUTSIDE_SEC))
		if outside_time > FAIL_OUTSIDE_SEC * 0.5 and not alarm_played:
			alarm_played = true
			AudioBus.play("alarm", -4.0)
	gauge.set_arrow(arrow)
	_readout()
	if outside_time > FAIL_OUTSIDE_SEC:
		_fail_run()
		return
	if elapsed >= run_seconds:
		_finish_stage(in_window_time / maxf(0.001, elapsed))


func _finish_stage(q2_stage: float) -> void:
	active = false
	_sync_device_audio()
	var res := runner.report_run(q2_stage)
	if gauge.unit_label == "атм" and (bool(res.get("next", false)) or bool(res.get("done", false))):
		AudioBus.play("autoclave_vent", -8.0)
	if bool(res.get("next", false)):
		AudioBus.play("success", -10.0)
		_start_stage()
		return
	if bool(res.get("done", false)):
		_show_batch()
	else:
		runner.cancel_run()
		_controls(false)
		info.text = _error_text(String(res.get("error", "")))
		info.add_theme_color_override("font_color", UITheme.DANGER)
		_set_chamber_status("ЦИКЛ ПРЕРВАН", UITheme.DANGER)
		add_button(launch_row, "[ ЗАКРЫТЬ ]", close_panel)


func _fail_run() -> void:
	active = false
	reaction.show_phase("БРАК", reaction_color, reaction_fill, false, true)
	_sync_device_audio()
	runner.cancel_run()
	_controls(false)
	AudioBus.play("alarm")
	gauge.set_alert(1)
	info.text = "БРАК: стрелка вне окна дольше 3 секунд. Партия потеряна, реактивы сгорели."
	info.add_theme_color_override("font_color", UITheme.DANGER)
	_set_chamber_status("ЦИКЛ ПРЕРВАН", UITheme.DANGER)
	timer_label.text = ""
	_clear_actions()
	var btn := add_button(launch_row, "[ ЗАКРЫТЬ ]", close_panel)
	btn.add_theme_color_override("font_color", UITheme.DANGER)
	EventBus.run_failed.emit()


func _show_batch() -> void:
	active = false
	_sync_device_audio()
	_controls(false)
	var product := DB.get_product(String(runner.batch.get("product_id", "")))
	var q := int(runner.batch.get("quality", 0))
	var min_quality := int(product.get("min_quality", 60))
	for order: Dictionary in runner.taken_open():
		if String(order["product_id"]) == String(runner.batch.get("product_id", "")):
			min_quality = OrderEvaluator.effective_min_quality(int(order["min_quality"]), runner.difficulty_shift, int(runner._rule("upgrade_shift.min_quality_bonus", 5)))
	var good := q >= min_quality
	reaction.show_phase("ГОТОВО" if good else "БРАК", reaction_color, maxf(0.2, reaction_fill), false, not good)
	info.text = "Партия «%s» готова. Качество: %d%%. Отправьте пневмопочтой." % [product.get("name", "?"), q]
	info.add_theme_color_override("font_color", UITheme.TERMINAL_GREEN)
	_set_chamber_status("ЦИКЛ ЗАВЕРШЁН", UITheme.TERMINAL_GREEN)
	if _chamber.visible:
		_cycle_progress.value = 100
		_cycle_time.text = "Цикл завершён"
	timer_label.text = ""
	AudioBus.play("success")
	EventBus.run_finished.emit(String(runner.batch.get("product_id", "")), q)
	_clear_actions()
	add_button(launch_row, "[ ОТПРАВИТЬ ПНЕВМОПОЧТОЙ ]", _send_batch, true)


func _send_batch() -> void:
	var blend := roundi(100.0 * float(runner.batch.get("q1", 0.0)))
	var heat := roundi(100.0 * float(runner.batch.get("q2", 0.0)))
	var res := runner.close_batch()
	_clear_actions()
	if not bool(res["ok"]):
		info.text = "Отправка невозможна: %s" % _error_text(String(res["error"]))
		info.add_theme_color_override("font_color", UITheme.DANGER)
		return
	if bool(res.get("free", false)):
		info.text = "Капсула уехала, но заказа под неё не было — продукт ушёл в стол. (%d%%)" % int(res.get("quality", 0))
		info.add_theme_color_override("font_color", UITheme.MUTED)
	else:
		if bool(res["passed"]):
			var grade := "Отлично" if int(res["quality"]) >= int(runner._rule("quality.bonus_threshold", 95)) else "Удовлетворительно"
			info.text = "%s! Качество %d%%, оплата %.0f ₽, репутация %+d." % [grade, res["quality"], res["reward"], res["rep_delta"]]
		else:
			info.text = "Брак: %d%% при норме %d%%. Проверьте %s. В терминале можно повторить заказ." % [res["quality"], res["min_quality"], "состав и объёмы" if blend < heat else "выдержку в зелёной зоне"]
			info.add_theme_color_override("font_color", UITheme.DANGER)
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
