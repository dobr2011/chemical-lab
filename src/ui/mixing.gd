## MixingOverlay — рабочее место смешивания (§4.3): бутыли слева (налив —
## зажать ЛКМ), колба в центре, карта спектра и цель справа, слив и автодозатор.
class_name MixingOverlay
extends OverlayPanel

const POUR_RATE := 12.0  # мл/с — из rules.pour_ml_per_sec

var runner: DayRunner = null
var selected_product_id := ""
var pouring_reagent := ""
var pour_session_ml := 0.0
var jitter_override := NAN   # тесты: фиксированная дрожь вместо случайной
var trail: Array = []

var _bottles: GridContainer
var _bottle_by_id: Dictionary = {}  # reagent_id -> BottleButton (обновление без пересоздания)
var simulate_hold := false           # тесты: эмуляция зажатой ЛКМ
var flask_view: FlaskView
var map: SpectrumMap
var counter: Label
var q1_label: Label
var status: Label
var target_row: HBoxContainer
var alt_label: Label
var autodoser_btn: Button


func _init() -> void:
	panel_size = Vector2(1120, 640)
	closed.connect(func() -> void: AudioBus.stop_loop("pour"))


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "РАБОЧИЙ СТОЛ — СМЕШИВАНИЕ")
	target_row = HBoxContainer.new()
	target_row.add_theme_constant_override("separation", 8)
	root.add_child(target_row)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)
	# Левая колонка: бутыли
	var left := VBoxContainer.new()
	var left_title := add_label(left, "РЕАГЕНТЫ (зажать ЛКМ — налив)", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	left_title.custom_minimum_size = Vector2(300, 24)
	_bottles = GridContainer.new()
	_bottles.columns = 2
	_bottles.add_theme_constant_override("h_separation", 10)
	_bottles.add_theme_constant_override("v_separation", 8)
	left.add_child(_bottles)
	cols.add_child(left)
	# Центр: колба
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	flask_view = FlaskView.new()
	flask_view.custom_minimum_size = Vector2(220, 320)
	center.add_child(flask_view)
	counter = add_label(center, "", UITheme.FONT_SIZE, UITheme.ACCENT)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status = add_label(center, "", UITheme.FONT_SIZE_SMALL, UITheme.DANGER)
	status.custom_minimum_size = Vector2(240, 40)
	cols.add_child(center)
	# Правая колонка: спектр
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	var right_title := add_label(right, "КАРТА СПЕКТРА", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	right_title.custom_minimum_size = Vector2(380, 24)
	map = SpectrumMap.new()
	map.custom_minimum_size = Vector2(380, 300)
	right.add_child(map)
	q1_label = add_label(right, "", UITheme.FONT_SIZE, UITheme.TERMINAL_GREEN)
	alt_label = add_label(right, "", UITheme.FONT_SIZE_SMALL, Color("#ff8ab0"))
	alt_label.custom_minimum_size = Vector2(380, 56)
	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 4)
	add_button(btn_col, "[ СЛИТЬ ]", _drain).add_theme_color_override("font_color", UITheme.DANGER)
	autodoser_btn = add_button(btn_col, "[ АВТОДОЗАТОР ]", _use_autodoser, true)
	add_button(btn_col, "[ ГОТОВО ]", close_panel)
	right.add_child(btn_col)
	cols.add_child(right)


func _process(delta: float) -> void:
	if not visible:
		return
	# Страховка звука/налива: кнопка отпущена где угодно (в т.ч. потеря release
	# при пересоздании виджетов) — завершаем налив. Фидбек плейтеста.
	if pouring_reagent != "" and not simulate_hold and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_end_pour()
	if pouring_reagent != "":
		_pour_tick(delta)


## Один тик налива (для _process и для тестов): 12 мл/с.
func _pour_tick(delta: float) -> void:
	var rate := runner.pour_rate() if runner != null else POUR_RATE
	var added := runner.pour_ml(pouring_reagent, rate * delta)
	pour_session_ml += added
	if added > 0.0:
		EventBus.reagent_poured.emit(pouring_reagent, added)
	_update_mixture_view()


func _begin_pour(reagent_id: String) -> void:
	if runner == null:
		return
	var res := runner.begin_pour(reagent_id)
	if not bool(res["ok"]):
		status.text = _error_text(String(res["error"]))
		return
	pouring_reagent = reagent_id
	pour_session_ml = 0.0
	status.text = ""
	AudioBus.play_loop("pour")
	EventBus.time_spent.emit(runner.minute)
	_update_all()


func _end_pour() -> void:
	if pouring_reagent == "":
		return
	var id := pouring_reagent
	# Дрожь сопла: ±(лаборант × посуда × база) — применяем один раз на отпускании
	var j := runner.pour_jitter()
	var delta_ml := jitter_override if is_finite(jitter_override) else randf_range(-j, j)
	jitter_override = NAN
	if delta_ml > 0.0:
		delta_ml = runner.pour_ml(id, delta_ml)
	elif delta_ml < 0.0:
		delta_ml = -runner.remove_ml(id, -delta_ml)
	pour_session_ml += delta_ml
	if absf(delta_ml) > 0.001:
		status.text = "дрожь сопла: %+.1f мл" % delta_ml
	pouring_reagent = ""
	AudioBus.stop_loop("pour")
	AudioBus.play("click", -10.0)
	_update_all()
	_maybe_pulse()


func _drain() -> void:
	if runner != null and runner.drain_flask():
		trail.clear()
		pouring_reagent = ""
		AudioBus.stop_loop("pour")
		status.text = "Смесь слита. Реагенты потеряны, −15 мин."
		EventBus.mixture_drained.emit()
		EventBus.time_spent.emit(runner.minute)
		_update_all()


func _use_autodoser() -> void:
	var missing := _biggest_deficit()
	if missing["reagent"] == "":
		status.text = "Автодозатор не нужен: всё по рецепту налито (или рецепт не выбран)."
		return
	if runner == null or not runner.use_autodoser():
		status.text = "Зарядов автодозатора на сегодня нет."
		return
	var ml := float(missing["deficit"])
	if ml > 0.0:
		runner.pour_ml(String(missing["reagent"]), ml)
		status.text = "Автодозатор: %s долит точно (+%s мл)." % [DB.get_reagent(String(missing["reagent"]))["name"], "%.1f" % ml]
	_update_all()
	_maybe_pulse()


## Наибольший недолив по выбранному рецепту.
func _biggest_deficit() -> Dictionary:
	var best := {"reagent": "", "deficit": 0.0}
	var rec := _selected_recipe()
	if rec.is_empty() or runner == null:
		return best
	for st: Dictionary in rec["steps"]:
		var need := float(st["ml"]) - runner.flask.amount_of(String(st["reagent"]))
		if need > best["deficit"]:
			best = {"reagent": String(st["reagent"]), "deficit": need}
	return best


func _maybe_pulse() -> void:
	if runner == null or runner.flask.is_empty():
		return
	var product := DB.get_product(selected_product_id)
	if product.is_empty():
		return
	var radius := OrderEvaluator.effective_radius(float(product["radius"]), runner.difficulty_shift, float(DB.rule("upgrade_shift.radius_mult", 0.85)))
	var dist := runner.flask.point(DB.reagents).distance_to(Vector2(float(product["target_ph"]), float(product["target_reactivity"])))
	if dist <= radius:
		map.pulse()
		AudioBus.play("bubble", -8.0)


func _error_text(code: String) -> String:
	match code:
		"day_over":
			return "18:00 — смена окончена."
		"no_time":
			return "До конца смены не хватает времени на налив."
		"no_stock":
			return "Бутыль пуста. Докупать нельзя."
		_:
			return "Налив невозможен."


# --- Отображение ---
func set_runner(p_runner: DayRunner) -> void:
	runner = p_runner


func _selected_recipe() -> Dictionary:
	return DB.main_recipe(selected_product_id)


func _update_all() -> void:
	_rebuild_bottles()
	_rebuild_targets()
	_update_mixture_view()
	_update_target_info()


func _rebuild_bottles() -> void:
	if runner == null:
		return
	if _bottle_by_id.is_empty():
		# Первый показ: строим кнопки
		for id: String in DB.reagents.keys():
			var btn := BottleButton.new()
			btn.setup(id, DB.get_reagent(id), float(runner.stocks.get(id, 0.0)), runner.is_contaminated(id))
			btn.hold_started.connect(_begin_pour)
			btn.hold_ended.connect(func(_id: String) -> void: _end_pour())
			_bottles.add_child(btn)
			_bottle_by_id[id] = btn
	else:
		# Обновляем остатки на живых кнопках — release-события не теряются.
		for id: String in _bottle_by_id.keys():
			(_bottle_by_id[id] as BottleButton).update_stock(float(runner.stocks.get(id, 0.0)))


func _rebuild_targets() -> void:
	for c: Node in target_row.get_children():
		c.queue_free()
	if runner == null:
		return
	var lbl := Label.new()
	lbl.text = "ЦЕЛЬ:"
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	target_row.add_child(lbl)
	for o: Dictionary in runner.taken_open():
		var pid := String(o["product_id"])
		var product := DB.get_product(pid)
		var btn := Button.new()
		var is_sel := pid == selected_product_id
		btn.text = "%s (кач. ≥%d)%s" % [product.get("name", "?"), int(o["min_quality"]), " ◄" if is_sel else ""]
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_color_override("font_color", UITheme.ACCENT if is_sel else UITheme.TEXT_WARM)
		btn.pressed.connect(func() -> void:
			selected_product_id = pid
			trail.clear()
			_update_all()
			AudioBus.play("click")
		)
		target_row.add_child(btn)
	if selected_product_id == "" and not runner.taken_open().is_empty():
		selected_product_id = String(runner.taken_open()[0]["product_id"])


func _update_mixture_view() -> void:
	if runner == null:
		return
	var mix := runner.flask
	var total := mix.total_ml()
	flask_view.set_liquid(total / mix.max_ml, mix.color(DB.reagents) if not mix.is_empty() else Color(0, 0, 0, 0))
	var counter_text := "%.1f / %.0f мл" % [total, mix.max_ml]
	if pouring_reagent != "":
		var need := _recipe_need(pouring_reagent)
		if need > 0.0:
			counter_text = "%.1f / %.1f мл" % [mix.amount_of(pouring_reagent), need]
			var over := mix.amount_of(pouring_reagent) - need
			if over > 0.05:
				status.text = "Перелив %+.1f мл сверх рецепта — можно [ СЛИТЬ ] или оставить, чистота чуть упадёт." % over
		if mix.free_ml() <= 0.01:
			status.text = "Колба полна (%.0f мл) — дальше только [ СЛИТЬ ]." % mix.max_ml
	flask_view.set_counter(counter_text)
	var point := mix.point(DB.reagents)
	map.set_point(point)
	trail.append(point)
	if trail.size() > 240:
		trail.pop_front()
	map.set_trail(trail)
	_update_q1()


func _recipe_need(reagent_id: String) -> float:
	var rec := _selected_recipe()
	for st: Dictionary in rec["steps"]:
		if String(st["reagent"]) == reagent_id:
			return float(st["ml"])
	return 0.0


func _update_q1() -> void:
	if runner == null:
		return
	var product := DB.get_product(selected_product_id)
	if product.is_empty() or runner.flask.is_empty():
		q1_label.text = "Цель не выбрана — смесь свободная."
		return
	var radius := OrderEvaluator.effective_radius(float(product["radius"]), runner.difficulty_shift, float(DB.rule("upgrade_shift.radius_mult", 0.85)))
	var q1 := OrderEvaluator.q1_for(runner.flask.point(DB.reagents), Vector2(float(product["target_ph"]), float(product["target_reactivity"])), radius)
	q1_label.text = "Чистота смеси: %d%%  (окно режима: %s)" % [int(round(q1 * 100.0)), "широкое" if q1 > 0.75 else ("обычное" if q1 > 0.4 else "узкое")]


func _update_target_info() -> void:
	var product := DB.get_product(selected_product_id)
	if product.is_empty():
		alt_label.text = ""
		return
	var sb := "Цель: pH %s · реактивность %s" % ["%.1f" % float(product["target_ph"]), "%.1f" % float(product["target_reactivity"])]
	# Запрещённый реагент открытого заказа на этот продукт
	for o: Dictionary in runner.taken_open():
		if String(o["product_id"]) == selected_product_id:
			var forbid := String(o.get("forbid_reagent", ""))
			if not forbid.is_empty():
				sb += "\n⚠ заказ строго без %s" % DB.get_reagent(forbid).get("name", forbid)
	var alt := _alt_recipe_summary()
	if not alt.is_empty():
		sb += "\nБез Окситина: %s" % alt
	alt_label.text = sb


func _alt_recipe_summary() -> String:
	for rec: Dictionary in DB.all_recipes(selected_product_id):
		if String(rec["variant"]) == "alt":
			var parts := []
			for st: Dictionary in rec["steps"]:
				parts.append("%s %s" % [_fmt(float(st["ml"])), DB.get_reagent(String(st["reagent"]))["name"]])
			return " + ".join(parts)
	return ""


func _fmt(ml: float) -> String:
	return "%s мл" % (str(int(ml)) if absf(ml - roundf(ml)) < 0.01 else "%.1f" % ml)


func _refresh() -> void:
	_update_all()
