## Reproducible UI evidence. Run only in the isolated copy prepared for block 03.
## Reuses real input helpers; never assigns game results, stock, quality or jitter.
extends "res://tests/playthrough.gd"

var variant := "core"

func click(ctrl: Control, ratio := Vector2(0.5, 0.5)) -> void:
	await require(is_instance_valid(ctrl) and ctrl.is_visible_in_tree(), "Доступен элемент")
	await get_tree().process_frame
	var pos := ctrl.get_global_transform_with_canvas() * (ctrl.size * ratio)
	await require(get_viewport().get_visible_rect().has_point(pos), "Элемент в области окна")
	pointer.position = pos
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	await pause(0.35)
	get_viewport().notify_mouse_entered()
	get_viewport().push_input(motion, true)
	print("CLICK ", ctrl.name, " at ", pos, " hovered ", get_viewport().gui_get_hovered_control())
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		pointer.color = Color.ORANGE if down else Color("#fff2ad")
		get_viewport().notify_mouse_entered()
		get_viewport().push_input(motion, true)
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await pause(0.65)

func _run() -> void:
	if not "chemical-lab-qa-" in OS.get_user_data_dir().to_lower():
		push_error("Isolated user data is required")
		get_tree().quit(2)
		return
	seed(3103)
	variant = OS.get_environment("CHEM_LAB_DEMO")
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
	mark("intro")
	if variant == "extension":
		await extension_intro()
	await pause(2.0)
	await button(get_tree().current_scene, "НОВАЯ СМЕНА")
	room = get_tree().current_scene as Room
	await require(room != null and room.runner.day == 1, "Новая смена в настоящем UI")
	if room.tutorial.active:
		await button(room.tutorial.card, "Пропустить")
	await snap("01-room")
	mark("L1")
	await click(room.zones["terminal"])
	await pause(2.0)
	await snap("02-orders")
	if variant == "extension":
		await require(DB.products.has("p_buffer7"), "Новый продукт загружен из JSON")
		await button(room.terminal._list.get_child(1), "ПРИНЯТЬ")
	else:
		await button(room.terminal, "ПРИНЯТЬ")
	await snap("03-accepted")
	await button(room.terminal, "✕")
	if variant == "core":
		mark("E0")
		var before := state_snapshot()
		await click(room.zones["microreactor"])
		await pause(2.5)
		await require(room.dialogue.visible and not room.reactor.visible, "Пустая смесь: подсказка вместо запуска прибора")
		var rejected := room.runner.start_run("p_luminal3")
		await require(rejected == {"ok": false, "error": "flask_empty"}, "Ядро тоже отклоняет пустую смесь")
		await require(state_snapshot() == before, "Отказ НЕ меняет время, запасы, заказ, смесь и партии")
		print("BOUNDARY_BEFORE ", JSON.stringify(before))
		print("BOUNDARY_AFTER ", JSON.stringify(state_snapshot()))
		await pause(3.0)
		await snap("04-empty-rejected")
		mark("book")
		await click(room.zones["book"])
		await pause(2.0)
		await snap("05-book")
		await button(room.book, "✕")
	var pid := "p_buffer7" if variant == "extension" else "p_luminal3"
	mark("L2")
	await mix_product(pid)
	await require(room.runner.mix_quality(pid) > 0.6, "Смесь пригодна для обработки")
	print("MIX ", JSON.stringify({"contents": room.runner.flask.contents, "ml": room.runner.flask.total_ml(), "q1": room.runner.mix_quality(pid), "minute": room.runner.minute}))
	mark("L3")
	await heat(pid)
	print("BATCH ", JSON.stringify(room.runner.batch))
	mark("L4")
	await send_batch(1)
	if room.reactor.visible:
		await button(room.reactor, "✕")
	await require(not room.reactor.visible, "Окно прибора закрыто")
	await require(room.runner.money >= (180.0 if variant == "extension" else 120.0), "Награда начислена после отправки")
	print("RESULT ", JSON.stringify({"money":room.runner.money, "reputation":room.runner.reputation, "orders":room.runner.orders, "minute":room.runner.minute}))
	mark("L5")
	await click(room.hud.end_shift_btn)
	await require(room.summary.visible, "Итог смены отображён")
	await pause(5.0)
	await snap("10-summary")
	mark("end")
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values():
		player.stop()
	var stopped_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stopped_at < 300:
		await get_tree().process_frame
	print("BLOCK03 OK ", variant)
	get_tree().quit()

func state_snapshot() -> Dictionary:
	return {"minute":room.runner.minute, "stocks":room.runner.stocks.duplicate(true),
		"flask":room.runner.flask.contents.duplicate(true), "orders":room.runner.orders.duplicate(true),
		"batch":room.runner.batch.duplicate(true), "pending_run":room.runner.pending_run.duplicate(true),
		"money":room.runner.money, "reputation":room.runner.reputation}


func extension_intro() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var background := ColorRect.new()
	background.color = Color("#101720")
	background.size = Vector2(1280, 720)
	layer.add_child(background)
	var text := Label.new()
	text.position = Vector2(55, 55)
	text.size = Vector2(1170, 620)
	text.add_theme_font_size_override("font_size", 25)
	text.text = "ВЫСШИЙ УРОВЕНЬ · РАСШИРЕНИЕ ЧЕРЕЗ JSON\n\nДо: 6 продуктов, 7 рецептов, 1 заказ в первой смене.\nПосле: %d продуктов, %d рецептов, %d заказа.\n\nНовый продукт: Буфер-7 · микрореактор · качество от 60%%\nРецепт: 50 мл Нейтрозина · режим: 45–70 °C\nЗаказ: АНО «Наука Впрок» · оплата: 180 ₽\n\nИзменены только: products.json, recipes.json, orders_day1.json.\nИгровые src/ и scenes/ совпадают с исходниками по SHA-256.\nДанные до/после, diff, инструкция и хеши приложены к ролику.\n\nДалее — новый заказ в настоящем интерфейсе игры." % [DB.products.size(), DB.recipes.size(), DB.day_data(1)["orders"].size()]
	background.add_child(text)
	await snap("00-extension-proof")
	await pause(10.0)
	layer.queue_free()
	await get_tree().process_frame
