extends Node

var room: Room
var out: String
var rendered: bool
var movie: bool
var pointer: Polygon2D
var saved := {}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().is_absolute_path() or not "chemical-lab-qa-" in OS.get_user_data_dir().to_lower():
		push_error("Run with tools/playthrough.ps1 to isolate save data")
		get_tree().quit(2)
		return
	seed(3103)
	out = OS.get_environment("CHEM_LAB_MEDIA")
	rendered = DisplayServer.get_name() != "headless"
	movie = not Engine.get_write_movie_path().is_empty()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	pointer = Polygon2D.new()
	pointer.polygon = PackedVector2Array([Vector2.ZERO, Vector2(2, 19), Vector2(6, 13), Vector2(13, 11)])
	pointer.color = Color("#fff2ad")
	pointer.visible = movie
	layer.add_child(pointer)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await get_tree().scene_changed
	mark("start")
	await pause(1.5)
	await snap("01-menu")
	await button(get_tree().current_scene, "НОВАЯ СМЕНА")
	room = get_tree().current_scene as Room
	await require(room != null and room.runner.day == 1, "Начало смены")
	await pause(2.0)
	await snap("02-room")
	await click(room.zones["book"])
	await button(room.book, "›")
	await snap("03-book")
	await button(room.book, "✕")
	await click(room.zones["compositions"])
	await snap("03-compositions")
	await button(room.compositions, "✕")
	await click(room.zones["board"])
	await draw_chalk()
	await snap("04-board")
	await button(room.board, "Стереть рисунок")
	await require(room.board.find_child("ChalkPad", true, false).strokes.is_empty(), "Рисунок стёрт")
	await button(room.board, "✕")
	mark("game")
	await accept_order()
	await mix_product("p_luminal3", true)
	await heat("p_luminal3", true)
	await button(room.reactor, "ЗАКРЫТЬ")
	mark("core")
	await mix_product("p_luminal3")
	mark("mixed")
	await heat("p_luminal3")
	await send_batch(1)
	mark("reward")
	await next_day(2)
	for product: String in ["p_germetik_p", "p_frost7"]:
		await accept_order()
		await mix_product(product)
		await heat(product)
		await send_batch(1 if product == "p_germetik_p" else 2)
	await next_day(3)
	await require(room.runner.reactor_locked(), "Третья смена и профилактика прибора")
	await pause(1.5)
	mark("end")
	if not movie:
		for day: int in [3, 4, 5]:
			var products: Array = room.runner.orders.map(func(o: Dictionary): return o["product_id"])
			for i: int in products.size():
				var pid := String(products[i])
				await accept_order()
				await mix_product(pid, false, pid == "p_kataliz_m")
				await heat(pid)
				await send_batch(i + 1)
			if day < 5:
				await next_day(day + 1)
		await click(room.hud.end_shift_btn)
		await button(room.summary, "ПРОДОЛЖИТЬ")
		await require(room.final_card.visible, "Финал пяти смен")
		await snap("11-final")
		await button(room.final_card, "БЕССРОЧНАЯ")
		room = get_tree().current_scene as Room
		await require(room != null and room.runner.day == 6, "Практика после финала")
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values():
		player.stop()
	var stopped_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stopped_at < 300:
		await get_tree().process_frame
	print("PLAYTHROUGH OK")
	get_tree().quit()

func require(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		push_error(msg)
		get_tree().quit(1)
		await get_tree().process_frame
		await get_tree().process_frame

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds if movie else minf(seconds, 0.06)).timeout
	await get_tree().process_frame

func snap(id: String) -> void:
	if rendered and not out.is_empty() and not saved.has(id):
		saved[id] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		await require(img.save_png(out.path_join(id + ".png")) == OK, id)

func mark(id: String) -> void:
	print("FRAME ", id, " ", Engine.get_frames_drawn())

func click(ctrl: Control, ratio := Vector2(0.5, 0.5)) -> void:
	await require(is_instance_valid(ctrl) and ctrl.is_visible_in_tree(), "Доступен элемент")
	var pos := ctrl.get_global_transform_with_canvas() * (ctrl.size * ratio)
	await require(get_viewport().get_visible_rect().has_point(pos), "Элемент в области окна")
	var motion := InputEventMouseMotion.new()
	pointer.position = pos
	motion.position = pos
	motion.global_position = pos
	get_viewport().push_input(motion, true)
	await pause(0.25)
	pos = ctrl.get_global_transform_with_canvas() * (ctrl.size * ratio)
	pointer.position = pos
	motion.position = pos
	motion.global_position = pos
	get_viewport().push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		pointer.color = Color.ORANGE if down else Color("#fff2ad")
		get_viewport().push_input(event, true)
		await pause(0.65)

func button(parent: Node, label: String, exact := false) -> void:
	for node: Node in parent.find_children("*", "Button", true, false):
		var btn := node as Button
		if btn.is_visible_in_tree() and not btn.disabled and (btn.text == label if exact else label in btn.text):
			await click(btn)
			return
	await require(false, "Кнопка «" + label + "»")

func accept_order() -> void:
	await click(room.zones["terminal"])
	await button(room.terminal, "ПРИНЯТЬ")
	await require(not room.runner.taken_open().is_empty(), "Заказ принят")
	await snap("05-terminal")
	await button(room.terminal, "✕")

func mix_product(pid: String, trial := false, alt := false) -> void:
	await click(room.zones["table"])
	await button(room.mixing.target_row, DB.get_product(pid)["name"])
	var recipe: Dictionary = DB.all_recipes(pid).back() if alt else DB.main_recipe(pid)
	var steps: Array = recipe["steps"]
	for step: Dictionary in steps:
		await click(room.mixing._bottle_by_id[step["reagent"]])
		if alt:
			await button(room.mixing._pour_dialog, str(int(step["ml"])), true)
		await button(room.mixing, "НАЛИТЬ")
		await require(room.runner.flask.amount_of(step["reagent"]) > 0.0, "Налив " + String(step["reagent"]))
		if trial:
			break
	await snap("06-mixing")
	await button(room.mixing, "ГОТОВО")

func heat(pid: String, trial := false) -> void:
	var device := String(DB.get_product(pid)["vessel"])
	await click(room.zones["autoclave" if device == "chain" else device])
	await button(room.reactor, "ЗАПУСК")
	await require(room.reactor.active, "Режим прибора выбран")
	await set_power(trial)
	await snap("07-heating-start" if trial else "07-power")
	var elapsed := 0.0
	while room.reactor.active and elapsed < 25.0:
		if not room.reactor.started:
			await set_power(false)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if not trial and elapsed >= 4 and not saved.has("07-heating-middle") and rendered:
			await snap("07-heating-middle")
	if trial:
		await require("БРАК" in room.reactor.info.text and room.runner.taken_open().size() == 1, "Брак допускает повтор заказа")
		await snap("08-reject")
	else:
		await require(not room.runner.batch.is_empty(), "Партия готова")
		await snap("07-heating-finished")
	await pause(1.0)

func set_power(trial: bool) -> void:
	var dial := room.reactor.gauge
	var target := (dial.win.x + dial.win.y) * 0.5
	var slider := room.reactor.slider
	var fraction := (target - slider.min_value) / (slider.max_value - slider.min_value)
	await click(slider, Vector2(0.99 if trial else fraction, 0.5))
	await click(room.reactor.power_btn)

func send_batch(total: int) -> void:
	await button(room.reactor, "ОТПРАВИТЬ")
	await require(room.runner.closed_orders == total, "Отправка продукта и зачёт заказа")
	await pause(1.5)
	await snap("09-receipt")
	await button(room.reactor, "ЗАКРЫТЬ")

func next_day(day: int) -> void:
	await click(room.hud.end_shift_btn)
	await require(room.summary.visible, "Итог смены")
	await pause(2.0)
	await snap("10-summary")
	await button(room.summary, "ПРОДОЛЖИТЬ")
	if room.upgrade.visible:
		await button(room.upgrade, "ОТКАЗ")
	await require(room.runner.day == day, "Переход на день %d" % day)


func draw_chalk() -> void:
	var pad := room.board.find_child("ChalkPad", true, false) as Control
	var start := pad.get_global_rect().position
	var points := [start + Vector2(80, 80), start + Vector2(110, 120), start + Vector2(175, 55)]
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = points[0]
	get_viewport().push_input(press, true)
	for i in range(1, points.size()):
		var motion := InputEventMouseMotion.new()
		motion.position = points[i]
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion, true)
		await pause(0.25)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = points[-1]
	get_viewport().push_input(release, true)
	await require(pad.strokes.size() == 1 and pad.strokes[0].size() == 3, "Мел рисует при перетаскивании")
