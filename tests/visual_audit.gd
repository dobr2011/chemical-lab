## Полное визуальное прохождение: только события мыши, без подмены результата.
extends "res://tools/block03_capture.gd"

var step_index := 0
var order_index := 0
var bounds_issues: Array[String] = []

func click(ctrl: Control, ratio := Vector2(0.5, 0.5)) -> void:
	var label: String = ctrl.text if ctrl is Button else String(ctrl.name)
	await super.click(ctrl, ratio)
	for i: int in 3: await get_tree().process_frame
	step_index += 1
	await snap("step-%03d-%s" % [step_index, label.replace("\n", " ").replace("\r", " ").validate_filename().left(30)])

func snap(id: String) -> void:
	if not rendered or out.is_empty(): return
	await RenderingServer.frame_post_draw
	var day := room.runner.day if is_instance_valid(room) and room.runner != null else 0
	var name := "d%d-o%d-%s" % [day, order_index, id]
	if saved.has(name): return
	saved[name] = true
	var path := out.path_join(name + ".png")
	await require(get_viewport().get_texture().get_image().save_png(path) == OK, name)
	var viewport := get_viewport().get_visible_rect()
	for overlay: Node in get_tree().get_nodes_in_group("overlay"):
		if overlay is OverlayPanel and overlay.visible:
			var rect := (overlay as OverlayPanel).panel.get_global_rect()
			if not viewport.grow(2).encloses(rect):
				var issue := "%s: %s panel %s outside %s" % [name, overlay.name, rect, viewport]
				bounds_issues.append(issue)
				print("VISUAL_BOUNDS ", issue)

func _run() -> void:
	if not "chemical-lab-qa-" in OS.get_user_data_dir().to_lower():
		get_tree().quit(2)
		return
	seed(3103)
	out = OS.get_environment("CHEM_LAB_MEDIA")
	rendered = DisplayServer.get_name() != "headless"
	movie = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	pointer = Polygon2D.new()
	pointer.polygon = PackedVector2Array([Vector2.ZERO,Vector2(2,19),Vector2(6,13),Vector2(13,11)])
	pointer.color = Color("#fff2ad")
	layer.add_child(pointer)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await get_tree().scene_changed
	await snap("menu")
	await button(get_tree().current_scene, "Продолжить" if OS.get_environment("CHEM_AUDIT_RESUME") == "1" else "НОВАЯ СМЕНА")
	room = get_tree().current_scene as Room
	await require(room != null, "Комната построена")
	if room.upgrade.visible: await button(room.upgrade, "ОТКАЗ")
	await snap("tutorial-welcome")
	if room.tutorial.active: await button(room.tutorial.card, "Пропустить")
	await click(room.zones["book"])
	await button(room.book, "›")
	await button(room.book, "✕")
	await click(room.zones["board"])
	await draw_chalk()
	await snap("drawing")
	await button(room.board, "Стереть рисунок")
	await button(room.board, "✕")
	for day: int in range(room.runner.day,6):
		await require(room.runner.day == day, "Начало дня %d" % day)
		order_index = 0
		await snap("room-start")
		await click(room.zones["compositions"])
		var scroll := room.compositions._content.get_parent() as ScrollContainer
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await pause(0.1)
		await snap("recipes-bottom")
		await button(room.compositions, "✕")
		var products: Array = room.runner.orders.map(func(o: Dictionary): return o["product_id"])
		for pid: String in products:
			order_index += 1
			var attempts := 0
			while room.runner.closed_orders < order_index and attempts < 3:
				attempts += 1
				await accept_order()
				await mix_product(pid, false, pid == "p_kataliz_m")
				await heat(pid)
				await send_batch(order_index)
			await require(room.runner.closed_orders == order_index, "Заказ закрыт после попыток: %d" % attempts)
			await snap("room-after-order")
		await click(room.hud.end_shift_btn)
		await require(room.summary.visible, "Сводка дня %d" % day)
		await snap("summary")
		await button(room.summary, "ПРОДОЛЖИТЬ")
		if room.upgrade.visible:
			await snap("upgrade")
			await button(room.upgrade, "ОТКАЗ")
	await require(room.final_card.visible, "Финал пяти смен достигнут")
	await snap("campaign-final")
	await button(room.final_card, "БЕССРОЧНАЯ")
	room = get_tree().current_scene as Room
	await require(room.runner.day == 6, "Бессрочная практика открылась")
	await snap("endless")
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values(): player.stop()
	await get_tree().create_timer(0.3).timeout
	print("VISUAL_AUDIT_OK steps=",step_index," bounds_issues=",bounds_issues.size())
	get_tree().quit()

func send_batch(total: int) -> void:
	await button(room.reactor, "ОТПРАВИТЬ")
	await snap("receipt")
	if room.runner.closed_orders < total:
		print("RETRY_REQUIRED day=",room.runner.day," order=",order_index," ",room.reactor.info.text)
	await button(room.reactor, "ЗАКРЫТЬ")

func accept_order() -> void:
	await click(room.zones["terminal"])
	var retry := room.tutorial._button(room.terminal, "ПОВТОРИТЬ")
	if retry != null: await click(retry)
	else: await button(room.terminal, "ПРИНЯТЬ")
	await require(not room.runner.taken_open().is_empty(), "Заказ принят или повторён")
	await snap("terminal")
	await button(room.terminal, "✕")
