## Регрессии интерактивных зон, размеров смешивания и смены DayRunner.
## Запуск: tools/playthrough.ps1 -Godot <exe> -InteractionChecks (изолирует сохранения).
extends Node

var checks := 0
var failures := 0
var room: Room


func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("  ok: ", message)
	else:
		failures += 1
		push_error("INTERACTION FAIL: " + message)


func _ready() -> void:
	if not OS.get_user_data_dir().contains("chemical-lab-qa-"):
		push_error("Run tools/playthrough.ps1 -InteractionChecks to isolate save data")
		get_tree().quit(2)
		return
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(2))
	_run()


func settle() -> void:
	for frame: int in 5:
		await get_tree().process_frame


func label_text(node: Node) -> String:
	var result := (node as Label).text + "\n" if node is Label else ""
	for child: Node in node.get_children():
		result += label_text(child)
	return result


func _run() -> void:
	print("=== Interaction regression ===")
	GameState.reset_all()
	room = (load("res://scenes/room.tscn") as PackedScene).instantiate() as Room
	add_child(room)
	await settle()
	room.tutorial.stop()
	room.dialogue.force_hide()
	for child: Node in room.ui.get_children():
		if child is ZoneButton:
			var zone := child as ZoneButton
			check(zone.zone_id not in ["door", "window", "pneumo"] and zone.display_name != "МИКРОСКОП",
				"активная зона соответствует предмету: " + zone.display_name)
	for point: Vector2 in [Vector2(1250, 400), Vector2(1260, 280), Vector2(480, 350),
			Vector2(470, 405), Vector2(458, 420), Vector2(825, 515)]:
		var covered := false
		for child: Node in room.ui.get_children():
			if child is ZoneButton:
				var zone := child as ZoneButton
				covered = covered or zone._has_point(point - zone.position)
		check(not covered, "декоративный предмет не перекрыт активной зоной: %s" % point)
	room._on_zone_clicked("board")
	await settle()
	var board_text := label_text(room.board)
	var has_recipe := false
	for product: Dictionary in DB.products.values():
		has_recipe = has_recipe or board_text.contains(String(product["name"]))
	check(not has_recipe, "доска не содержит составов продуктов")
	var pad := room.board.find_child("ChalkPad", true, false) as Control
	check(pad != null, "на доске есть поверхность для рисования")
	if pad != null:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(40, 40)
		pad._gui_input(press)
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = Vector2(80, 60)
		pad._gui_input(motion)
		press.pressed = false
		pad._gui_input(press)
		check((pad.get("strokes") as Array).size() == 1, "доска принимает рисунок мышью")
		room.board.close_panel()
		room._on_zone_clicked("board")
		check((pad.get("strokes") as Array).size() == 1, "рисунок сохраняется при закрытии доски")
		pad.call("erase")
		check((pad.get("strokes") as Array).is_empty(), "рисунок можно стереть")
	room.board.close_panel()
	var compositions := room.get("compositions") as OverlayPanel
	check(compositions != null and room.zones.has("compositions"), "таблица составов имеет отдельный интерфейс и зону")
	if compositions != null:
		room._on_zone_clicked("compositions")
		check(compositions.visible and not room.board.visible, "таблица открывается отдельно от доски")
		check(compositions.find_child("ChalkPad", true, false) == null, "таблица составов не содержит рисования")
		var compositions_text := label_text(compositions)
		for product: Dictionary in DB.products.values():
			check(compositions_text.contains(String(product["name"])), "таблица содержит состав: " + String(product["name"]))
		compositions.close_panel()

	for vessel: String in ["microreactor", "autoclave"]:
		room.reactor.close_panel()
		room.dialogue.force_hide()
		room._open_device(vessel)
		check(not room.reactor.visible, vessel + ": пустой прибор не открывает интерфейс")
		check(room.dialogue.visible, vessel + ": пустая колба объяснена подсказкой")
	room.reactor.close_panel()
	room.dialogue.force_hide()

	room.terminal._accept("d1_o1")
	room._open_table()
	await settle()
	var initial_size := room.mixing.panel.size
	var initial_position := room.mixing.panel.position
	check(initial_size.is_equal_approx(room.mixing.panel_size), "смешивание помещается в заданную панель (%s)" % initial_size)
	room.mixing._open_pour_dialog("r_gydrolit")
	room.mixing._set_ml(45.0)
	room.mixing.jitter_override = 0.5
	room.mixing._confirm_pour()
	await settle()
	check(room.mixing.status.text.contains("Перелив"), "реальный перелив выводит длинный статус")
	check(room.mixing.panel.size.is_equal_approx(initial_size), "перелив не меняет размер панели (%s → %s)" % [initial_size, room.mixing.panel.size])
	check(room.mixing.panel.position.is_equal_approx(initial_position), "перелив не сдвигает панель")
	room.mixing._drain()
	await settle()
	check(room.mixing.panel.size.is_equal_approx(initial_size), "слив не меняет размер панели")

	# Закрытие рабочей панели должно отменять неподтверждённый налив.
	room.mixing._open_pour_dialog("r_lumenit")
	room.mixing.close_panel()
	room._open_table()
	await settle()
	check(not room.mixing._pour_dim.visible, "повторное открытие стола не возвращает старый диалог налива")
	check(room.mixing._pending_reagent.is_empty(), "закрытие стола отменяет выбранный для налива реагент")
	room.mixing._cancel_pour()

	# Пропущенная смена с незавершённым диалогом, затем налив в новой смене.
	room.mixing._open_pour_dialog("r_lumenit")
	var previous_runner := room.runner
	room._end_shift_early()
	check(room.summary.visible and not room.mixing.visible, "пропуск смены закрывает смешивание и показывает сводку")
	check(not room.mixing._pour_dim.visible, "пропуск смены отменяет диалог налива")
	room._on_summary_continue()
	await settle()
	check(room.runner != previous_runner and room.runner.day == 2, "новая смена использует новый DayRunner")
	check(room.mixing.runner == room.runner, "смешивание связано с новой сменой")
	check(room.runner.flask.is_empty() and room.mixing.trail.is_empty(), "новая смена начинается без старой смеси и следа")
	check(room.mixing._pending_reagent.is_empty() and not room.mixing._pour_dim.visible, "в новой смене нет незавершённого диалога")
	room._open_table()
	await settle()
	var new_day_size := room.mixing.panel.size
	check(new_day_size.is_equal_approx(initial_size), "после новой смены размер смешивания восстановлен")
	room.mixing._open_pour_dialog("r_gydrolit")
	room.mixing._set_ml(12.0)
	room.mixing.jitter_override = 0.0
	room.mixing._confirm_pour()
	await settle()
	check(is_equal_approx(room.runner.flask.amount_of("r_gydrolit"), 12.0), "после пропуска смены можно снова наливать")
	check(is_equal_approx(previous_runner.flask.amount_of("r_gydrolit"), 0.0), "новый налив не меняет старую смену")
	check(room.mixing.panel.size.is_equal_approx(new_day_size), "налив в новой смене не увеличивает панель")

	# Налив, который сам заканчивает день через time_spent, не оставляет UI активным.
	room.runner.minute = room.runner.shift_end() - 10.0
	room.mixing._open_pour_dialog("r_neitrozin")
	room.mixing._set_ml(5.0)
	room.mixing.jitter_override = 0.0
	room.mixing._confirm_pour()
	await settle()
	check(room.summary.visible and not room.mixing.visible, "последний налив смены переводит на сводку")
	room._on_summary_restart()
	room._open_table()
	await settle()
	check(room.runner.flask.is_empty(), "повтор смены после последнего налива очищает колбу")
	check(not room.mixing._pour_dim.visible and room.mixing._pending_reagent.is_empty(), "повтор смены не возвращает старый налив")
	check(not room.mixing.map.show_point and room.mixing.trail.is_empty(), "пустая колба не показывает след старой смеси")
	room.mixing._open_pour_dialog("r_gydrolit")
	room.mixing._set_ml(7.0)
	room.mixing.jitter_override = 0.0
	room.mixing._confirm_pour()
	await settle()
	check(is_equal_approx(room.runner.flask.amount_of("r_gydrolit"), 7.0), "после повтора смены налив работает")
	check(room.mixing.panel.size.is_equal_approx(initial_size), "повтор смены сохраняет размер панели")

	# Пропускать несколько незавершённых смен подряд, включая мутный реагент дня 4.
	for day: int in [3, 4, 5]:
		room._end_shift_early()
		room._on_summary_continue()
		await settle()
		check(room.runner.day == day, "пропуск незавершённой смены ведёт в день %d" % day)
		room.terminal._refresh()
		if day == 3:
			check(room.terminal._briefing.visible and "профилактик" in room.terminal._briefing.text, "терминал предупреждает о профилактике")
		if day == 4:
			check(room.terminal._briefing.visible and "мутная" in room.terminal._briefing.text, "терминал предупреждает о мутном реагенте")
		room._open_table()
		await settle()
		check(room.mixing.panel.size.is_equal_approx(initial_size), "день %d: размер смешивания стабилен без заказа" % day)
		for order: Dictionary in room.runner.orders:
			room.terminal._accept(String(order["id"]))
		room.mixing._refresh()
		await settle()
		check(room.mixing.panel.size.is_equal_approx(initial_size), "день %d: список принятых заказов не растягивает окно" % day)
		room.mixing._open_pour_dialog("r_gydrolit")
		room.mixing._set_ml(7.0)
		room.mixing.jitter_override = 0.0
		room.mixing._confirm_pour()
		await settle()
		check(is_equal_approx(room.runner.flask.amount_of("r_gydrolit"), 7.0), "день %d: налив после пропуска работает" % day)
		check(room.mixing.panel.size.is_equal_approx(initial_size), "день %d: налив не меняет размер окна" % day)

	room.mixing.close_panel()
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values():
		player.stop()
	GameState.delete_save()
	room.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	print("=== Interaction regression: %d checks, %d failures ===" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
