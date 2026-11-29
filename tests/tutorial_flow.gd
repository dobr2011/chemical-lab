## Регрессия обучения: настоящие клики, полный заказ и возврат после ошибок.
## Запускать в изолированной копии с config/name="chemical-lab-qa-...".
extends Node

var checks := 0
var failures := 0
var room: Room


func check(value: bool, text: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("TUTORIAL: " + text)
	print("OK " if value else "FAIL ", text)


func _ready() -> void:
	if not "chemical-lab-qa-" in OS.get_user_data_dir().to_lower():
		push_error("Use an isolated QA project to protect save data")
		get_tree().quit(2)
		return
	get_tree().create_timer(35).timeout.connect(func() -> void: get_tree().quit(2))
	_run.call_deferred()


func settle() -> void:
	for i: int in 4:
		await get_tree().process_frame


func click(control: Control) -> void:
	check(is_instance_valid(control) and control.is_visible_in_tree(), "Цель клика существует и видна")
	if not is_instance_valid(control):
		return
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await settle()


func snap(label: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tutorial-" + label + ".png")


func pour(id: String, ml: float) -> void:
	await click(room.mixing._bottle_by_id[id])
	room.mixing.jitter_override = 0.0
	room.mixing._set_ml(ml)
	await click(room.tutorial._button(room.mixing._pour_dialog, "НАЛИТЬ"))


func _run() -> void:
	GameState.reset_all()
	room = load("res://scenes/room.tscn").instantiate() as Room
	add_child(room)
	await settle()
	var tut := room.tutorial
	check(tut.active and tut.waiting == "begin", "Обучение предлагает начать")
	check(tut.card.is_visible_in_tree(), "Карточка видна сразу")
	await snap("01-welcome")
	check(room.flask_amount.text.begins_with("0.0"), "В комнате виден нулевой объём")
	check(room.zones["table"].size.x == 76, "Смешивание привязано к колбе, а не ко всему столу")
	tut.notify("run_finished")
	tut.notify("click")
	check(tut.waiting == "begin", "Будущие события и случайные клики не пропускают шаги")
	await click(tut.action_button)
	check(tut.waiting == "terminal", "Явный запуск обучения")
	room._on_zone_clicked("invalid_zone")
	await settle()
	check(tut.waiting == "terminal", "Клик на другое место не продвигает обучение")
	await click(room.zones["terminal"])
	check(tut.waiting == "order_taken", "Открытие терминала подтверждено состоянием")
	check(tut.card.get_parent() == room.terminal.body, "Подсказка внутри терминала")
	await snap("02-terminal")
	await click(tut.target)
	check(room.runner.taken_open().size() == 1 and tut.waiting == "recipe", "Реальный клик принимает заказ")
	await click(tut.target)
	await click(room.zones["compositions"])
	check(tut.waiting == "recipe_closed", "Справочник с рецептами открыт")
	check("40" in tut.detail.text and "15" in tut.detail.text and "10" in tut.detail.text, "Состав берётся из JSON-рецепта")
	await snap("03-recipe")
	await click(tut.target)
	check(tut.waiting == "table", "Чтение завершено только после закрытия")
	await click(room.zones["table"])
	check(tut.waiting == "mix_ready", "Обучение ждёт всю смесь")
	check(tut.card.get_parent() == room.mixing.body, "Подсказка занимает место в компоновке стола")
	check(not tut.card.get_global_rect().intersects((room.mixing._bottles.get_parent() as Control).get_global_rect()), "Подсказка не перекрывает область бутылей")
	check(room.mixing.panel.size.y <= 720, "Стол с обучением помещается на экран")
	await snap("04-mixing")
	await click(room.mixing._bottle_by_id["r_oksitin"])
	check("Отмена" in tut.message.text, "Неподходящую бутыль предлагают отменить")
	await click(tut.target)
	await click(room.mixing._bottle_by_id["r_gydrolit"])
	await snap("05-pour")
	room.mixing.jitter_override = 0.0
	await click(tut.target)
	check(tut.waiting == "mix_ready", "Один компонент не завершает смешивание")
	check("итог до 30%" in room.mixing.q1_label.text, "неполный состав показывает низкий предел качества")
	check(room.flask_amount.text.begins_with("40.0"), "Объём в комнате обновляется после налива")
	check(room.mixing.flask_view.pour_color == UITheme.reagent_color(DB.get_reagent("r_gydrolit")), "Струя имеет цвет реагента")
	check(tut.target == room.mixing._bottle_by_id["r_lumenit"], "Показана следующая бутыль")
	# Ошибочная смесь -> слив -> обучение не застревает.
	room.runner.pour_ml("r_oksitin", 2)
	await settle()
	check("отклонился" in tut.message.text, "Лишний реагент обнаружен")
	await click(tut.target)
	check(room.runner.flask.is_empty() and tut.waiting == "mix_ready", "После слива можно повторить рецепт")
	await pour("r_gydrolit", 40)
	await pour("r_lumenit", 15)
	await pour("r_neitrozin", 10)
	check(tut.waiting == "device", "Все компоненты подтверждены до перехода к прибору")
	room.mixing._drain()
	await settle()
	check(tut.waiting == "mix_ready", "Слив готовой смеси возвращает к приготовлению")
	# Восполняем тестовые запасы после намеренных сливов.
	room.runner.stocks = GameState.stocks_for_day()
	await pour("r_gydrolit", 40)
	await pour("r_lumenit", 15)
	await pour("r_neitrozin", 10)
	await snap("06-mixture-ready")
	await click(tut.target)
	await click(room.zones["microreactor"])
	check(tut.waiting == "run_started", "Открытие нужного прибора")
	await click(tut.target)
	check(tut.waiting == "power_on", "Запуск ждёт настройки и включения")
	await snap("07-power")
	# Брак возвращает к приготовлению, а не завершает обучение.
	room.reactor._fail_run()
	await settle()
	check(room.reactor.reaction.failed, "Брак запускает почернение")
	check(tut.waiting == "mix_ready", "Брак возвращает к смешиванию")
	check("Закройте" in tut.message.text and tut.target != null, "Из окна брака есть путь обратно")
	await click(tut.target)
	await click(room.zones["table"])
	await pour("r_gydrolit", 40)
	await pour("r_lumenit", 15)
	await pour("r_neitrozin", 10)
	await click(tut.target)
	await click(room.zones["microreactor"])
	await click(tut.target)
	room.reactor.slider.value = (room.reactor.gauge.win.x + room.reactor.gauge.win.y) / 2
	await settle()
	check(tut.target == room.reactor.power_btn, "После настройки подсвечена кнопка питания")
	await click(tut.target)
	check(tut.waiting == "run_finished", "Только включение начинает выдержку")
	check(room.reactor.reaction.reacting, "При нагреве пузырьки анимируются")
	await snap("10-heating")
	room.reactor.drift_override = 0
	# Ускоряем физику, сохраняя настоящее вычисление качества.
	room.reactor.set_process(false)
	for i: int in 100:
		if room.reactor.active:
			room.reactor._tick(0.1)
	await settle()
	check(not room.runner.batch.is_empty() and tut.waiting == "batch_sent", "Успешный прогон переводит к отправке")
	check(room.reactor.reaction.phase == "ГОТОВО", "Успешный результат запускает искры")
	await snap("08-send")
	await click(tut.target)
	check(room.runner.closed_orders == 1 and room.runner.money > 0, "Полный цикл заканчивается оплатой")
	check(tut.waiting == "complete", "Финал обучения только после зачёта заказа")
	await snap("09-complete")
	await click(tut.action_button)
	check(not tut.active and not tut.card.visible, "Обучение можно завершить")
	room.reactor.close_panel()
	room._open_table()
	await settle()
	check(room.mixing.status.text.is_empty(), "пустая колба нового заказа не показывает старый налив")
	room.mixing.close_panel()
	await click(room.hud.tutorial_btn)
	check(tut.active and tut.waiting == "complete", "Повтор учитывает уже выполненный заказ")
	tut.stop()
	GameState.reset_all()
	room.start_day()
	await settle()
	await click(tut.skip_button)
	check(not tut.active and not room.zones["terminal"].highlight, "Пропуск снимает подсветку")
	await click(room.hud.tutorial_btn)
	check(tut.active and tut.waiting == "begin", "Кнопка ? снова запускает обучение")
	# Ошибочная отправка не считается успехом; можно повторить заказ.
	room.terminal._accept("d1_o1")
	room.runner.batch = {"product_id":"p_luminal3", "quality":10, "q1":0.0, "q2":0.0}
	room.reactor.open_for("microreactor")
	await settle()
	room.reactor._send_batch()
	await settle()
	check(tut.waiting == "order_taken" and "прошла" in tut.detail.text, "Некачественная партия требует повторного заказа")
	check("повторите" in room.hud._order.text, "HUD предлагает повторить неудачный заказ")
	room.reactor.close_panel()
	room.terminal.open()
	await settle()
	await click(tut.target)
	check(room.runner.taken_open().size() == 1, "После отказа заказ можно повторить")
	room.terminal.close_panel()
	tut._go_to("mix_ready")
	room.runner.stocks["r_gydrolit"] = 0
	await settle()
	check("не хватает" in tut.message.text and tut.target == room.hud.end_shift_btn, "При пустых запасах показан путь к перезапуску дня")
	room._end_shift_early()
	await settle()
	check(not tut.active and not tut.card.is_visible_in_tree(), "В итогах смены обучение скрыто")
	print("TUTORIAL: %d checks, %d failures" % [checks, failures])
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values():
		player.stop()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if failures == 0 else 1)

