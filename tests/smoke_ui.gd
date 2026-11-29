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
	check(room.zones.size() == 7, "7 зон комнаты, включая отдельные доску и таблицу (%d)" % room.zones.size())
	check(room.hud != null and room.dialogue != null, "HUD и диалог построены")
	check(room.tutorial.active and room.tutorial.card.visible, "обучение первого дня показано")
	# Без заказа подпись «Свободная смесь» не должна растягивать окно по буквам.
	room._open_table()
	await get_tree().process_frame
	await get_tree().process_frame
	check(room.mixing.panel.size.y <= 720, "смешивание без заказа помещается по высоте")
	check(room.mixing.target_row.size.y < 70, "свободная смесь отображается одной строкой")
	check(room.mixing.flask_view.level == 0, "пустая колба не содержит жидкости")
	room.mixing.close_panel()

	# Диалог: клики сквозь окно, продвижение любым кликом
	check(room.dialogue.mouse_filter == Control.MOUSE_FILTER_IGNORE, "диалог не блокирует клики")
	room.dialogue.force_hide()
	check(not room.dialogue.visible, "диалог скрывается принудительно")

	# Терминал: открыть, принять заказ, закрыть
	room._on_zone_clicked("terminal")
	check(room.terminal.visible, "терминал открылся кликом")
	var offered_before := room.runner.offered_count()
	check(offered_before == 1, "день 1: один заказ предложен")
	room.terminal._accept("d1_o1")
	check(room.runner.offered_count() == 0 and room.runner.taken_open().size() == 1, "заказ принят мышью")
	room.terminal.close_panel()
	check(not room.terminal.visible, "терминал закрылся кнопкой [x]")

	# Таблица составов: рецепты продуктов, чтение −3 мин
	var tb := room.runner.minute
	room._on_zone_clicked("compositions")
	check(room.compositions.visible, "таблица составов открылась кликом")
	check(absf(room.runner.minute - tb - 3.0) < 0.01, "чтение таблицы −3 мин (%s)" % str(room.runner.minute - tb))
	room.compositions.close_panel()
	room._on_zone_clicked("board")
	check(room.board.visible, "доска для заметок открылась кликом")
	check(absf(room.runner.minute - tb - 3.0) < 0.01, "рисование не списывает время чтения")
	room.board.close_panel()
	check(not room.board.visible, "доска закрылась")

	# Книга-гайд: чтение −5 минут, страницы из data/book.json
	var t0 := room.runner.minute
	room._on_zone_clicked("book")
	check(room.book.visible, "книга открылась")
	check(absf(room.runner.minute - t0 - 5.0) < 0.01, "чтение −5 мин (%s)" % str(room.runner.minute - t0))
	check(DB.book_pages.size() == 2, "гайд из data/book.json: 2 страницы (%d)" % DB.book_pages.size())
	check(String(DB.book_pages[0]["lines"][0]).contains("Терминал"), "гайд начинается с терминала")
	room.book._flip(1)
	check(room.book._page == 1, "листание книги вперёд")
	room.book._flip(2)
	check(room.book._page == 0, "листание зациклено")
	room.book.close_panel()
	check(not room.book.visible, "книга закрылась")

	# Декоративные предметы не открывают диалоги и другие интерфейсы.
	for id: String in ["door", "window", "pneumo"]:
		room._on_zone_clicked(id)
		check(not room.dialogue.visible, id + ": нет реакции на клик")

	# Приборы без смеси — отказ с репликой
	room._on_zone_clicked("microreactor")
	check(room.dialogue.visible, "микрореактор без смеси даёт подсказку")
	room.dialogue.visible = false
	room._on_zone_clicked("autoclave")
	check(room.dialogue.visible and not room.reactor.visible, "автоклав без смеси даёт подсказку")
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

	# Смешивание: клик по бутыли → диалог «сколько налить»
	room._open_table()
	check(room.mixing.visible, "стол-оверлей открылся кликом")
	room.mixing.jitter_override = 0.0
	room.mixing._open_pour_dialog("r_gydrolit")
	check(room.mixing._pour_dim.visible, "диалог налива открылся кликом по бутыли")
	check(absf(room.mixing._pending_ml - 40.0) < 0.01, "умолчание = не хватает по рецепту (40)")
	room.mixing._adjust_ml(-5.0)
	check(absf(room.mixing._pending_ml - 35.0) < 0.01, "[−5] меняет объём")
	room.mixing._set_ml(40.0)
	room.mixing._confirm_pour()
	check(absf(room.runner.flask.amount_of("r_gydrolit") - 40.0) < 0.05, "налив точный при нулевой дрожи (%s)" % str(room.runner.flask.amount_of("r_gydrolit")))
	check(not room.mixing._pour_dim.visible, "диалог закрылся после налива")
	room.mixing._open_pour_dialog("r_lumenit")
	check(absf(room.mixing._pending_ml - 15.0) < 0.01, "умолчание Люменит 15")
	room.mixing.jitter_override = 0.0
	room.mixing._confirm_pour()
	room.mixing._open_pour_dialog("r_neitrozin")
	room.mixing.jitter_override = 0.0
	room.mixing._confirm_pour()
	check(absf(room.runner.flask.amount_of("r_lumenit") - 15.0) < 0.05, "Люменит 15 мл по рецепту (%s)" % str(room.runner.flask.amount_of("r_lumenit")))
	check(absf(room.runner.flask.amount_of("r_neitrozin") - 10.0) < 0.05, "Нейтрозин 10 мл по рецепту (%s)" % str(room.runner.flask.amount_of("r_neitrozin")))
	check(room.mixing.q1_label.text.contains("100%") and room.mixing.q1_label.text.contains("итог"), "точность и прогноз качества видны (%s)" % room.mixing.q1_label.text)
	check(room.mixing.trail.size() >= 3, "тропинка на карте спектра рисуется (%d)" % room.mixing.trail.size())
	# Отрицательная дрожь: налито меньше запрошенного
	room.mixing._open_pour_dialog("r_neitrozin")
	check(room.mixing._pending_ml >= 1.0, "умолчание ≥1 мл даже когда по рецепту уже хватает")
	room.mixing._set_ml(5.0)
	room.mixing.jitter_override = -0.5
	room.mixing._confirm_pour()
	check(absf(room.runner.flask.amount_of("r_neitrozin") - 14.5) < 0.06, "дрожь −0.5 отняла мл (%s)" % str(room.runner.flask.amount_of("r_neitrozin")))
	# Слив: колба пуста, реагенты потеряны
	room.mixing._drain()
	check(room.runner.flask.is_empty(), "слив очистил колбу")
	room.mixing.close_panel()
	check(not room.mixing.visible, "стол закрылся")

	# Полный core loop: налив рецепта -> реактор -> пневмопочта
	room._open_table()
	room.mixing.jitter_override = 0.0
	var recipe: Dictionary = DB.main_recipe("p_luminal3")
	for st: Dictionary in recipe["steps"]:
		room.mixing._open_pour_dialog(String(st["reagent"]))
		room.mixing.jitter_override = 0.0
		room.mixing._confirm_pour()
	room.mixing.close_panel()
	room._open_device("microreactor")
	check(room.reactor.visible, "реактор открылся кликом")
	check(room.reactor.launch_row.get_child_count() > 0, "кнопка ЗАПУСК показана")
	room.reactor._launch("p_luminal3")
	check(room.reactor.active, "мини-игра запущена")
	check(room.reactor.runner.pending_run.has("product_id"), "pending_run создан")
	var win: Array = room.reactor.runner.pending_run["window"]
	var center := (float(win[0]) + float(win[1])) * 0.5
	room.reactor.power_btn.pressed.emit()
	room.reactor.drift_override = 1.0
	for i: int in 16:
		room.reactor.slider.value = center
		room.reactor.slider_base = center
		room.reactor._tick(0.5)
	check(not room.reactor.active, "прогон завершился за 8 с")
	check(room.runner.batch.has("product_id"), "партия готова у пневмопочты")
	check(int(room.runner.batch["quality"]) >= 90, "качество ≥90 (%d)" % int(room.runner.batch["quality"]))
	room.reactor._send_batch()
	check(room.runner.batch.is_empty(), "партия отправлена")
	check(room.runner.closed_orders == 1, "заказ закрыт (%d)" % room.runner.closed_orders)
	check(room.runner.money >= 120.0, "награда 120 получена (%s)" % str(room.runner.money))
	room.reactor.close_panel()

	# Брак: стрелка вне окна >3 с — партия потеряна
	room._open_table()
	room.mixing.jitter_override = 0.0
	room.mixing._open_pour_dialog("r_osnova0")
	room.mixing._set_ml(25.0)
	room.mixing._confirm_pour()
	room.mixing.close_panel()
	room._open_device("microreactor")
	room.reactor._launch("p_luminal3")
	room.reactor.drift_override = 0.0
	room.reactor.power_btn.pressed.emit()
	room.reactor.slider.value = 10.0
	room.reactor.slider_base = 10.0
	for i: int in 7:
		if room.reactor.active:
			room.reactor._tick(0.5)
	check(room.runner.pending_run.is_empty() and room.runner.batch.is_empty(), "брак: партия и реактивы потеряны")
	check("БРАК" in room.reactor.info.text, "сообщение о браке показано")
	room.reactor.close_panel()

	# Смена окончена: чтение запрещено; сводка появляется сама
	room.runner.minute = room.runner.shift_end()
	room._after_action()
	check(not room.book.visible, "18:00: книга не открывается")
	check(room.summary.visible, "18:00: сводка дня показана автоматически")
	check(room.pending_summary.day == 1, "сводка относится к дню 1")
	check(room.summary._phrase_label.text.length() > 2, "фраза дня в сводке")

	# Рестарт дня: состояние утра того же дня
	room._on_summary_restart()
	check(absf(room.runner.minute - 480.0) < 0.01, "рестарт: снова 08:00")
	check(room.runner.day == 1 and room.runner.reputation == 50, "рестарт: день и репутация восстановлены")
	check(room.hud.end_shift_btn.visible, "[ЗАКОНЧИТЬ СМЕНУ] видна при пустом списке дел")

	# Апгрейд: репутация 85 → после −5 за непринятый заказ остаётся 80 → выбор улучшения
	room.runner.reputation = 85
	room._end_shift_early()
	check(bool(room.pending_summary.upgrade_ready), "апгрейд готов при 80")
	room._on_summary_continue()
	check(GameState.day == 2, "день 2 настал")
	check(GameState.pending_upgrade and room.upgrade.visible, "окно апгрейда показано")
	room.upgrade._pick("flask2")
	check(GameState.equipment_level == 1 and GameState.difficulty_shift == 1, "колба II взята, клиенты строже")
	check(absf(room.runner.flask_jitter_mult - 0.6) < 0.01, "новый день: дрожь ×0.6")

	# Увольнение: второе предупреждение подряд → новый лаборант
	GameState.reputation = 30
	GameState.warnings = 1
	room.start_day()
	room._end_shift_early()
	check(bool(room.pending_summary.fired), "увольнение при <40 и втором предупреждении")
	check(room.summary.title_label.text.contains("УВОЛЕН"), "заголовок увольнения (%s)" % room.summary.title_label.text)
	room._on_summary_continue()
	check(GameState.worker_id == 2, "новый лаборант №2")
	check(GameState.reputation == 50, "репутация сброшена в 50")
	check(room.runner.day == 3, "день 3 настал после увольнения")

	# День 3: микрореактор на профилактике (смена условий)
	check(room.runner.reactor_locked(), "день 3: реактор заблокирован")
	check(room.zones["microreactor"].disabled, "зона микрореактора отключена")
	room._end_shift_early()
	room._on_summary_continue()

	# День 4: мутный Окситин
	check(room.runner.day == 4, "день 4 настал")
	check(room.runner.is_contaminated("r_oksitin"), "день 4: Окситин помечен мутным")

	# Туториал: шаги на месте и первый показан
	room.start_day()  # рестарт до дня 1 для проверки туториала не нужен — проверяем структуру
	var tut_steps: Array = DB.tutorial.get("steps", [])
	check(tut_steps.size() >= 10, "в туториале ≥10 шагов (%d)" % tut_steps.size())
	check(String(tut_steps[0]["until"]) == "begin", "первый шаг ждёт явного начала обучения")
	check(String(tut_steps[2]["until"]) == "order_taken", "третий шаг ждёт принятия заказа")

	# SFX: процедурные звуки загружены и играют без падений
	check(AudioBus.streams.size() == 11, "11 звуковых записей загружено (%d)" % AudioBus.streams.size())
	AudioBus.play("blip")
	AudioBus.play("doomer")

	# День 5 → финальная карточка
	room._end_shift_early()
	room._on_summary_continue()  # день 4 → 5
	check(room.runner.day == 5, "день 5 настал")
	room._end_shift_early()
	room._on_summary_continue()  # день 5 → финал
	check(room.final_card.visible, "финальная карточка показана после дня 5")
	check(room.final_card.title_label.text == "КОНЕЦ ДЕМОВЕРСИИ", "заголовок финала")
	# Полный сброс: день 1, лаборант №1
	GameState.reset_all()
	room.start_day()
	check(room.runner.day == 1 and GameState.worker_id == 1 and room.runner.reputation == 50, "сброс в исходное состояние")

	# Автосейв: запись, восстановление, удаление
	GameState.day = 3
	GameState.reputation = 62
	GameState.equipment_level = 1
	GameState.stocks = {"r_lumenit": 12.0}
	GameState.save()
	check(GameState.has_save(), "автосейв записан в user://")
	GameState.reputation = 50
	GameState.equipment_level = 0
	GameState.load_save()
	check(GameState.reputation == 62 and GameState.day == 3 and GameState.equipment_level == 1, "сейв восстановил день/репутацию/посуду")
	check(absf(float(GameState.stocks.get("r_lumenit", 0.0)) - 12.0) < 0.01, "сейв восстановил остатки бутылей")
	GameState.delete_save()
	check(not GameState.has_save(), "сейв удалён")

	# Бессрочная практика: дни после 5-го генерируются из данных
	GameState.reset_all()
	GameState.endless = true
	GameState.day = 6
	room.start_day()
	check(room.runner.day == 6, "день 6 в практике")
	check(room.runner.orders.size() >= 1 and room.runner.orders.size() <= 3, "сгенерировано 1–3 заказа (%d)" % room.runner.orders.size())
	check(room.hud._money.text.begins_with("₽"), "HUD показывает заработок (%s)" % room.hud._money.text)
	GameState.reset_all()
	room.start_day()

	# Титульный экран строится
	var menu: MenuScreen = (load("res://scenes/menu.tscn") as PackedScene).instantiate() as MenuScreen
	add_child(menu)
	check(menu.get_child_count() >= 3, "меню построено (фон, тексты, кнопки)")
	menu.queue_free()
	room.queue_free()

	print("=== UI smoke: %d проверок, %d ошибок ===" % [checks, failures])
	AudioBus.stop_all_loops()
	for player: AudioStreamPlayer in AudioBus.players.values():
		player.stop()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if failures == 0 else 1)
