## UI smoke-тест: строит комнату в headless, кликает зоны, принимает заказ,
## читает книгу — проверяет обвязку UI без окна.
## Запуск: Godot --headless --path . res://scenes/smoke.tscn
extends Node

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok: ", msg)
	else:
		failures += 1
		push_error("SMOKE FAIL: " + msg)
		print("  FAIL: ", msg)


func _ready() -> void:
	_arm_watchdog()
	_run()


func _arm_watchdog() -> void:
	var t := get_tree().create_timer(20.0)
	t.timeout.connect(func() -> void:
		print("WATCHDOG: smoke-тест завис")
		get_tree().quit(2)
	)


func _run() -> void:
	print("=== UI smoke ===")
	var room: Room = (load("res://scenes/room.tscn") as PackedScene).instantiate() as Room
	add_child(room)
	await get_tree().process_frame
	await get_tree().process_frame

	check(room.runner != null, "runner создан (автолоады работают)")
	check(room.zones.size() == 8, "8 зон комнаты (%d)" % room.zones.size())
	check(room.hud != null and room.dialogue != null, "HUD и диалог построены")
	check(room.dialogue.visible, "приветствие дня показано")

	# Терминал: открыть, принять заказ, закрыть
	room._on_zone_clicked("terminal")
	check(room.terminal.visible, "терминал открылся кликом")
	var offered_before := room.runner.offered_count()
	check(offered_before == 1, "день 1: один заказ предложен")
	room.terminal._accept("d1_o1")
	check(room.runner.offered_count() == 0 and room.runner.taken_open().size() == 1, "заказ принят мышью")
	room.terminal.close_panel()
	check(not room.terminal.visible, "терминал закрылся кнопкой [x]")

	# Книга: чтение стоит 5 минут
	var t0 := room.runner.minute
	room._on_zone_clicked("book")
	check(room.book.visible, "книга открылась")
	check(absf(room.runner.minute - t0 - 5.0) < 0.01, "чтение −5 мин (%s)" % str(room.runner.minute - t0))
	room.book._flip(1)
	check(room.book._page == 1, "листание книги вперёд")
	room.book._flip(-1)
	room.book.close_panel()
	check(not room.book.visible, "книга закрылась")

	# Дверь и окно — диалоги
	room._on_zone_clicked("door")
	check(room.dialogue.visible, "записка у двери показана")
	room.dialogue.visible = false
	room._on_zone_clicked("window")
	check(room.dialogue.visible, "реплика у окна показана")
	room.dialogue.visible = false

	# Приборы без смеси — отказ с репликой
	room._on_zone_clicked("microreactor")
	check(room.dialogue.visible, "микрореактор без смеси даёт подсказку")
	room.dialogue.visible = false
	room._on_zone_clicked("pneumo")
	check(room.dialogue.visible, "пневмопочта без партии даёт подсказку")
	room.dialogue.visible = false

	# HUD показывает заказ
	room.hud.refresh(room.runner)
	check(room.hud._day_time.text.begins_with("ДЕНЬ 1"), "HUD: день и часы (%s)" % room.hud._day_time.text)
	check("Люминал-3" in room.hud._order.text, "HUD: заказ виден (%s)" % room.hud._order.text)

	# Hover-подсказка
	room._on_zone_hover("table", true)
	check(room.hud._hint_label.text.contains("стол") or room.hud._hint_label.text.contains("Стол"), "hover: подсказка зоны")
	room._on_zone_hover("table", false)
	check(room.hud._hint_label.text == room.DEFAULT_HINT, "hover снят: дефолтная подсказка")

	# Смена окончена: чтение запрещено
	room.runner.minute = room.runner.shift_end()
	room._on_zone_clicked("book")
	check(not room.book.visible, "18:00: книга не открывается")

	print("=== UI smoke: %d проверок, %d ошибок ===" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
