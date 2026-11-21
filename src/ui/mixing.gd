## MixingOverlay — рабочее место смешивания (§4.3, переработка по фидбеку):
## клик по бутыли → окошко «сколько налить» (умолчание — недостающее по рецепту),
## дрожь сопла ±0.8 мл искажает объём. Колба в центре, карта спектра справа.
class_name MixingOverlay
extends OverlayPanel

var runner: DayRunner = null
var selected_product_id := ""
var jitter_override := NAN   # тесты: фиксированная дрожь вместо случайной
var trail: Array = []

var _pending_reagent := ""
var _pending_ml := 0.0
var _pour_dialog: PanelContainer
var _pour_dim: ColorRect
var _pour_title: Label
var _pour_info: Label
var _pour_ml_label: Label

var _bottles: GridContainer
var _bottle_by_id: Dictionary = {}  # reagent_id -> BottleButton (обновление без пересоздания)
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
	var left_title := add_label(left, "РЕАГЕНТЫ (клик — указать объём налива)", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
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
	status.custom_minimum_size = Vector2(240, 44)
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
	_build_pour_dialog()


# --- Окошко «сколько налить» (только мышь, НТО-требование) ---
func _build_pour_dialog() -> void:
	_pour_dim = ColorRect.new()
	_pour_dim.name = "PourDim"
	_pour_dim.color = Color(0, 0, 0, 0.55)
	_pour_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pour_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pour_dim.visible = false
	add_child(_pour_dim)
	var center := CenterContainer.new()
	center.name = "PourCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_pour_dim.add_child(center)
	_pour_dialog = PanelContainer.new()
	_pour_dialog.name = "PourDialog"
	var style := UITheme.make_box_style(Color(0.03, 0.04, 0.06, 0.98), UITheme.ACCENT)
	_pour_dialog.add_theme_stylebox_override("panel", style)
	_pour_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_pour_dialog.visible = false
	center.add_child(_pour_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(480, 0)
	_pour_dialog.add_child(box)
	_pour_title = add_label(box, "", UITheme.FONT_SIZE_BIG, UITheme.ACCENT)
	_pour_title.custom_minimum_size = Vector2(440, 34)  # autowrap-лейблу без ширины min-height взлетает до тысяч px
	_pour_info = add_label(box, "", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	_pour_info.custom_minimum_size = Vector2(440, 56)
	_pour_ml_label = add_label(box, "0.0 мл", UITheme.FONT_SIZE_BIG, UITheme.TEXT_WARM)
	_pour_ml_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var adj_row := HBoxContainer.new()
	adj_row.alignment = BoxContainer.ALIGNMENT_CENTER
	adj_row.add_theme_constant_override("separation", 6)
	for cfg: Array in [["−10", -10.0], ["−5", -5.0], ["−1", -1.0], ["+1", 1.0], ["+5", 5.0], ["+10", 10.0]]:
		var b := Button.new()
		b.text = cfg[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
		b.add_theme_color_override("font_color", UITheme.TEXT_WARM)
		b.add_theme_color_override("font_hover_color", UITheme.ACCENT)
		var d: float = cfg[1]
		b.pressed.connect(func() -> void: _adjust_ml(d))
		adj_row.add_child(b)
	box.add_child(adj_row)
	var preset_row := HBoxContainer.new()
	preset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preset_row.add_theme_constant_override("separation", 6)
	for v: int in [5, 10, 15, 20, 25, 30, 40]:
		var b2 := Button.new()
		b2.text = str(v)
		b2.flat = true
		b2.focus_mode = Control.FOCUS_NONE
		b2.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
		b2.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
		b2.add_theme_color_override("font_hover_color", UITheme.TERMINAL_GREEN)
		b2.pressed.connect(_set_ml.bind(float(v)))
		preset_row.add_child(b2)
	box.add_child(preset_row)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	add_button(actions, "[ НАЛИТЬ ]", _confirm_pour, true)
	add_button(actions, "[ ОТМЕНА ]", _cancel_pour)
	box.add_child(actions)
	# Центрирование окошка
	_pour_dialog.anchor_left = 0.5
	_pour_dialog.anchor_right = 0.5
	_pour_dialog.anchor_top = 0.5
	_pour_dialog.anchor_bottom = 0.5
	_pour_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pour_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH


func _open_pour_dialog(reagent_id: String) -> void:
	if runner == null:
		return
	_pending_reagent = reagent_id
	_pending_ml = _default_ml(reagent_id)
	_update_pour_dialog()
	_pour_dim.visible = true
	_pour_dialog.visible = true
	AudioBus.play("click")


func _close_pour_dialog() -> void:
	_pour_dim.visible = false
	_pour_dialog.visible = false
	_pending_reagent = ""


## Умолчание: сколько не хватает по рецепту выбранного продукта (мин 1 мл).
func _default_ml(reagent_id: String) -> float:
	var need := _recipe_need(reagent_id)
	var have := runner.flask.amount_of(reagent_id)
	if need <= 0.0:
		return 10.0
	return maxf(1.0, snappedf(need - have, 0.1))


func _adjust_ml(delta_ml: float) -> void:
	_pending_ml = maxf(0.0, snappedf(_pending_ml + delta_ml, 0.1))
	_update_pour_dialog()
	AudioBus.play("click", -14.0)


func _set_ml(v: float) -> void:
	_pending_ml = maxf(0.0, snappedf(v, 0.1))
	_update_pour_dialog()
	AudioBus.play("click", -14.0)


func _update_pour_dialog() -> void:
	if _pending_reagent == "":
		return
	var reagent := DB.get_reagent(_pending_reagent)
	_pour_title.text = "%s — сколько налить?" % String(reagent.get("name", _pending_reagent))
	var need := _recipe_need(_pending_reagent)
	var have := runner.flask.amount_of(_pending_reagent)
	var stock := float(runner.stocks.get(_pending_reagent, 0.0))
	var sb := "По рецепту: %s мл (в колбе %.1f)\nВ бутыли: %.1f мл · pH %.1f · реактивность %+.0f" % [
		_fmt_ml(need), have, stock, float(reagent.get("ph", 7.0)), float(reagent.get("reactivity", 0.0)),
	]
	if need > 0.0:
		var left_need := need - have
		if absf(_pending_ml - left_need) < 0.05 and left_need > 0:
			sb += "\n= точно не хватает по рецепту"
		elif left_need <= 0:
			sb += "\n⚠ по рецепту уже налито достаточно"
	_pour_info.text = sb
	_pour_ml_label.text = "%.1f мл" % _pending_ml


func _fmt_ml(ml: float) -> String:
	return str(int(ml)) if absf(ml - roundf(ml)) < 0.01 else "%.1f" % ml


func _confirm_pour() -> void:
	if _pending_reagent == "" or _pending_ml <= 0.0:
		_close_pour_dialog()
		return
	var res := runner.begin_pour(_pending_reagent)  # −10 мин, счётчик активности
	if not bool(res["ok"]):
		status.text = _error_text(String(res["error"]))
		_close_pour_dialog()
		return
	# Дрожь сопла: ±(лаборант × посуда × база) — искажает запрошенный объём
	var j := runner.pour_jitter()
	var delta_ml := jitter_override if is_finite(jitter_override) else randf_range(-j, j)
	jitter_override = NAN
	var requested := _pending_ml + delta_ml
	var actual := runner.pour_ml(_pending_reagent, requested)
	AudioBus.play("pour", -4.0)
	EventBus.reagent_poured.emit(_pending_reagent, actual)
	EventBus.time_spent.emit(runner.minute)
	if absf(delta_ml) > 0.05:
		status.text = "Налито %.1f мл (дрожь %+.1f)." % [actual, delta_ml]
	else:
		status.text = "Налито %.1f мл." % actual
	var need := _recipe_need(_pending_reagent)
	if need > 0.0:
		var over := runner.flask.amount_of(_pending_reagent) - need
		if over > 0.05:
			status.text += " Перелив %+.1f мл сверх рецепта." % over
	_close_pour_dialog()
	_update_all()
	_maybe_pulse()


func _cancel_pour() -> void:
	AudioBus.play("click", -10.0)
	_close_pour_dialog()


func _drain() -> void:
	if runner != null and runner.drain_flask():
		trail.clear()
		status.text = "Смесь слита. Реагенты потеряны, −15 мин."
		EventBus.mixture_drained.emit()
		EventBus.time_spent.emit(runner.minute)
		_update_all()


## Автодозатор: долить ВСЁ недостающее по рецепту точно (без дрожи).
func _use_autodoser() -> void:
	var rec := _selected_recipe()
	if runner == null or rec.is_empty():
		status.text = "Автодозатору нужен выбранный заказ и рецепт."
		return
	if not runner.use_autodoser():
		status.text = "Зарядов автодозатора на сегодня нет."
		return
	var added_lines := []
	for st: Dictionary in rec["steps"]:
		var deficit := float(st["ml"]) - runner.flask.amount_of(String(st["reagent"]))
		if deficit > 0.05:
			var added := runner.pour_ml(String(st["reagent"]), deficit)
			if added > 0.0:
				added_lines.append("%s %s мл" % [DB.get_reagent(String(st["reagent"]))["name"], _fmt_ml(added)])
	if added_lines.is_empty():
		status.text = "По рецепту всё уже налито — заряд вернулся в копилку... нет, потрачен."
	else:
		status.text = "Автодозатор долил точно: " + ", ".join(added_lines) + "."
	EventBus.time_spent.emit(runner.minute)
	_update_all()
	_maybe_pulse()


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
		for id: String in DB.reagents.keys():
			var btn := BottleButton.new()
			btn.setup(id, DB.get_reagent(id), float(runner.stocks.get(id, 0.0)), runner.is_contaminated(id))
			btn.pressed.connect(_open_pour_dialog.bind(id))
			_bottles.add_child(btn)
			_bottle_by_id[id] = btn
	else:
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
	counter.text = "%.1f / %.0f мл" % [total, mix.max_ml]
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
				parts.append("%s %s" % [_fmt_ml(float(st["ml"])), DB.get_reagent(String(st["reagent"]))["name"]])
			return " + ".join(parts)
	return ""


func _refresh() -> void:
	_update_all()
