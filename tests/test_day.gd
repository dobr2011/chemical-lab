## Тест 4: DayRunner прогоняет scripted-день без ошибок, сводка корректна (§8.4).
extends TestBase


func _init() -> void:
	suite_name = "test_day"


## Собрать Runner день 1 из DB (имитация GameState.build_runner).
func make_runner(rep: int = 50, warn: int = 0) -> DayRunner:
	var db := make_db()
	var orders: Array = (db.day_data(1)["orders"] as Array).duplicate(true)
	var stocks := {}
	for id: String in db.reagents.keys():
		stocks[id] = float(db.reagents[id]["stock_ml"])
	var runner := DayRunner.new()
	runner.setup({
		"day": 1, "orders": orders, "stocks": stocks,
		"reagents": db.reagents, "products": db.products,
		"recipes": db.recipes_by_product, "worker": db.workers[0], "rules": db.rules, "events": [],
		"flask_level": 0, "flask_jitter_mult": 1.0, "autodoser_charges": 1,
		"difficulty_shift": 0, "reputation": rep, "warnings": warn,
	})
	return runner


## Налить рецепт точно по шагам (без дрожи — ядро точное).
func pour_recipe(runner: DayRunner, rec: Dictionary) -> bool:
	for st: Dictionary in rec["steps"]:
		if not runner.begin_pour(String(st["reagent"]))["ok"]:
			return false
		if runner.pour_ml(String(st["reagent"]), float(st["ml"])) < float(st["ml"]) - 0.001:
			return false
	return true


## Полный успешный цикл: заказ -> налив -> прогон -> пневмопочта.
func run_success_cycle(runner: DayRunner, rec: Dictionary) -> Dictionary:
	check(runner.accept_order("d1_o1"), "заказ d1_o1 принят")
	check(pour_recipe(runner, rec), "рецепт налит точно")
	check(runner.flask.total_ml() > 60.0, "в колбе есть смесь")
	var run_res := runner.start_run("p_luminal3")
	check(bool(run_res["ok"]), "прогон стартовал: %s" % str(run_res))
	check(float(run_res["seconds"]) > 0.0, "длительность мини-игры задана")
	var window: Array = run_res["window"]
	check(window.size() == 2 and float(window[0]) < float(window[1]), "окно режима валидно: %s" % str(window))
	var fin := runner.report_run(1.0)  # всё время в окне -> q2 = 1
	check(bool(fin["done"]), "прогон завершён")
	check(int(fin["batch"]["quality"]) >= 90, "качество при идеальном цикле ≥90 (%d)" % int(fin["batch"]["quality"]))
	var sent := runner.close_batch()
	check(bool(sent["ok"]), "партия отправлена")
	check(bool(sent["passed"]), "заказ зачтён")
	return sent


func run() -> Dictionary:
	var db := make_db()
	var runner := make_runner()

	# Часы и смена
	check(runner.clock_string() == "08:00", "старт 08:00, есть %s" % runner.clock_string())
	check(absf(runner.time_left_min() - 600.0) < 0.01, "смена 10 часов")
	check(runner.spend_minutes(700.0) == false, "нельзя списать больше смены")
	check(runner.can_spend(600.0), "можно списать ровно всю смену")

	var rec: Dictionary = db.main_recipe("p_luminal3")
	var sent := run_success_cycle(runner, rec)
	check(absf(float(sent["quality"]) - float(int(sent["quality"]))) < 0.01, "качество — целое")

	# Репутация выросла на pass_order, деньги начислены (качество ~100 -> премия +25%)
	var summary := runner.end_day()
	check(int(summary["rep_end"]) == 55, "репутация 50+5, есть %d" % int(summary["rep_end"]))
	var expected_money := 120.0 + (30.0 if int(sent["quality"]) >= 95 else 0.0)
	check(absf(float(summary["money"]) - expected_money) < 0.01, "награда %.0f, есть %s" % [expected_money, str(summary["money"])])
	check(summary["lines"].size() >= 1, "сводка содержит строки заказов")
	check(String(summary["result_key"]) == "ok", "ключ фразы 'ok'")
	check(int(summary["closed_orders"]) == 1, "1 закрытый заказ")
	check(bool(summary["upgrade_ready"]) == false, "апгрейд не готов при 55")
	check(not bool(summary["fired"]), "не уволен")
	check(int(summary["day"]) == 1, "день в сводке")

	# Запасы уменьшились на потраченное
	var stocks_left: Dictionary = summary["leftover"]
	check(absf(float(stocks_left["r_gydrolit"]) - 80.0) < 0.01, "Гидролит-А остаток 80")

	# Увольнение: репутация низкая на входе + второй день подряд с предупреждением
	var runner2 := make_runner(35, 1)
	runner2.accept_order("d1_o1")
	var s2 := runner2.end_day()
	check(bool(s2["warning"]), "предупреждение при <40")
	check(bool(s2["fired"]), "второе предупреждение -> увольнение")
	check(String(s2["result_key"]) == "fired", "ключ фразы 'fired'")

	# Непринятый заказ: −5 репутации
	var runner3 := make_runner(50, 0)
	var s3 := runner3.end_day()
	check(int(s3["rep_end"]) == 45, "непринятый заказ −5, есть %d" % int(s3["rep_end"]))
	check(int(s3["unaccepted"]) == 1, "1 непринятый")
	check(String(s3["result_key"]) == "fail", "ключ фразы 'fail' (результат плохой)")

	# Простой дня (ничего не делал) — тоже предупреждение (фидбек: «пропускать дни нельзя»)
	var runner_idle := make_runner(60, 0)
	var s_idle := runner_idle.end_day()
	check(bool(s_idle.get("idle", false)), "пустая смена помечена как простой")
	check(bool(s_idle["warning"]), "простой = предупреждение даже при высокой репутации")
	check(not bool(s_idle["fired"]), "первый простой — только предупреждение")
	var runner_idle2 := make_runner(60, 1)
	var s_idle2 := runner_idle2.end_day()
	check(bool(s_idle2["fired"]), "второй простой подряд = увольнение")

	# Открытый (взятый, не закрытый) заказ: −20
	var runner4 := make_runner(50, 0)
	runner4.accept_order("d1_o1")
	var s4 := runner4.end_day()
	check(int(s4["rep_end"]) == 30, "открытый заказ −20, есть %d" % int(s4["rep_end"]))
	check(bool(s4["warning"]), "30 < 40 -> предупреждение")

	# Слив: реагенты потеряны, время −15
	var runner5 := make_runner()
	runner5.begin_pour("r_osnova0")
	runner5.pour_ml("r_osnova0", 20.0)
	var t0 := runner5.minute
	check(runner5.drain_flask(), "слив работает")
	check(runner5.flask.is_empty(), "колба пуста")
	check(absf(runner5.minute - t0 - 15.0) < 0.01, "слив −15 мин")

	# Запасы конечны: больше, чем в бутыли, не налить
	var runner6 := make_runner()
	runner6.begin_pour("r_lumenit")
	var poured := runner6.pour_ml("r_lumenit", 1000.0)
	check(absf(poured - 60.0) < 0.01, "запас Люменита 60 (есть %s)" % str(poured))

	# Чтение справочника: −5 мин
	var runner7 := make_runner()
	var t7 := runner7.minute
	runner7.read_book()
	check(absf(runner7.minute - t7 - 5.0) < 0.01, "чтение −5 мин")
	check(runner7.book_reads == 1, "чтение посчитано")

	# Автодозатор: заряд списывается
	var runner8 := make_runner()
	check(runner8.use_autodoser(), "заряд автодозатора есть")
	check(not runner8.use_autodoser(), "второго заряда нет")

	# День 3: микрореактор заблокирован, автоклав доступен
	var db3 := make_db()
	var orders3: Array = (db3.day_data(3)["orders"] as Array).duplicate(true)
	var stocks3 := {}
	for id: String in db3.reagents.keys():
		stocks3[id] = float(db3.reagents[id]["stock_ml"])
	var runner9 := DayRunner.new()
	runner9.setup({
		"day": 3, "orders": orders3, "stocks": stocks3,
		"reagents": db3.reagents, "products": db3.products,
		"recipes": db3.recipes_by_product, "worker": db3.workers[0], "rules": db3.rules,
		"events": db3.events_for(3),
		"flask_level": 0, "flask_jitter_mult": 1.0, "autodoser_charges": 0,
		"difficulty_shift": 0, "reputation": 50, "warnings": 0,
	})
	check(runner9.reactor_locked(), "день 3: микрореактор на профилактике")
	runner9.accept_order("d3_o1")
	check(String(runner9.find_order("d3_o1").get("forbid_reagent", "")) == "r_oksitin", "день 3: заказ запрещает Окситин")
	check(pour_recipe(runner9, db.main_recipe("p_kataliz_m")), "основной рецепт Катализ-М налит")
	var blocked := runner9.start_run("p_luminal3")  # продукт микрореактора
	check(not bool(blocked["ok"]), "микрореактор заблокирован в день 3")
	var refused := runner9.start_run("p_kataliz_m")
	check(not bool(refused["ok"]) and String(refused["error"]) == "forbidden", "прогон с запрещённым Окситином отклонён: %s" % str(refused))
	runner9.drain_flask()
	check(pour_recipe(runner9, _alt_recipe(db, "p_kataliz_m")), "альт-ветка без Окситина налита")
	var run3 := runner9.start_run("p_kataliz_m")
	check(bool(run3["ok"]), "автоклав работает после альт-ветки: %s" % str(run3))
	check(String(run3["vessel"]) == "autoclave", "сосуд — автоклав")

	# День 4: мутный Окситин обнуляет q1
	var events4 := [{"day": 4, "type": "contaminated", "reagent": "r_oksitin", "text": "мутно"}]
	var runner10 := make_runner()
	runner10.day_events = events4
	check(runner10.is_contaminated("r_oksitin"), "Окситин помечен мутным")
	runner10.accept_order("d4_o1")
	runner10.begin_pour("r_oksitin")
	runner10.pour_ml("r_oksitin", 20.0)
	var run4 := runner10.start_run("p_kataliz_m")
	check(bool(run4["ok"]), "прогон с мутным стартует")
	check(float(run4["q1"]) == 0.0, "мутная смесь: q1 = 0")

	# Свободный прогон: заказ не найден — репутация не меняется
	var runner11 := make_runner()
	runner11.begin_pour("r_osnova0")
	runner11.pour_ml("r_osnova0", 30.0)
	var run11 := runner11.start_run("p_luminal3")
	check(bool(run11["ok"]), "свободный прогон стартует")
	runner11.report_run(1.0)
	var sent11 := runner11.close_batch()
	check(bool(sent11["free"]), "свободный прогон помечен")
	var s11 := runner11.end_day()
	check(int(s11["rep_end"]) == 45, "свободный прогон не влияет на репутацию (только −5 непринятый)")

	# Цепочка день 5: автоклав -> микрореактор
	var runner12 := make_runner()
	runner12.day = 5
	runner12.day_events = []
	runner12.begin_pour("r_oksitin")
	runner12.pour_ml("r_oksitin", 20.0)
	runner12.begin_pour("r_gydrolit")
	runner12.pour_ml("r_gydrolit", 25.0)
	runner12.begin_pour("r_kriolit")
	runner12.pour_ml("r_kriolit", 10.0)
	runner12.begin_pour("r_lumenit")
	runner12.pour_ml("r_lumenit", 15.0)
	var run12 := runner12.start_run("p_omega")
	check(bool(run12["ok"]), "цепочка стартует: %s" % str(run12))
	check(String(run12["vessel"]) == "autoclave", "первая ступень — автоклав")
	var next12 := runner12.report_run(1.0)
	check(bool(next12["next"]), "есть вторая ступень: %s" % str(next12))
	check(String(next12["vessel"]) == "microreactor", "вторая ступень — микрореактор")
	var fin12 := runner12.report_run(1.0)
	check(bool(fin12["done"]), "цепочка завершена")
	check(int(fin12["batch"]["quality"]) >= 95, "качество цепочки при идеале ≥95 (%d)" % int(fin12["batch"]["quality"]))

	# Отмена прогона = брак, смесь потеряна
	var runner13 := make_runner()
	runner13.begin_pour("r_osnova0")
	runner13.pour_ml("r_osnova0", 30.0)
	runner13.start_run("p_luminal3")
	runner13.cancel_run()
	check(runner13.pending_run.is_empty(), "после брака прогона нет")
	check(runner13.flask.is_empty(), "реактивы сгорели")
	check(runner13.batch.is_empty(), "партии нет")

	# Запрет реагента: ручной заказ с forbid_reagent
	var runner14 := make_runner()
	runner14.orders.append({"id": "t_f", "client": "Тест", "product_id": "p_luminal3", "qty": 1, "min_quality": 60, "reward": 100, "forbid_reagent": "r_osnova0", "status": "taken", "quality": 0})
	runner14.begin_pour("r_osnova0")
	runner14.pour_ml("r_osnova0", 30.0)
	var refused14 := runner14.start_run("p_luminal3")
	check(not bool(refused14["ok"]) and String(refused14["error"]) == "forbidden", "forbid_reagent в ручном заказе блокирует прогон")
	runner14.drain_flask()
	runner14.begin_pour("r_gydrolit")
	runner14.pour_ml("r_gydrolit", 40.0)
	var ok14 := runner14.start_run("p_luminal3")
	check(bool(ok14["ok"]), "прогон проходит без запрещённого реагента")
	var retry := make_runner()
	retry.accept_order("d1_o1")
	for step: Dictionary in rec["steps"]:
		retry.pour_ml(step["reagent"], float(step["ml"]) * 0.02)
	check(retry.mix_quality("p_luminal3") < 0.03, "недолив не проходит по одной пропорции")
	retry.start_run("p_luminal3")
	retry.report_run(1.0)
	check(not retry.close_batch()["passed"] and retry.money == 0, "за брак нет оплаты")
	check(retry.accept_order("d1_o1"), "терминал принимает повтор после брака")
	pour_recipe(retry, rec)
	retry.start_run("p_luminal3")
	retry.report_run(1.0)
	check(retry.close_batch()["passed"] and retry.closed_orders == 1, "исправленная партия закрывает заказ")
	check(not retry.accept_order("d1_o1"), "успешный заказ повторно не оплачивается")
	var late := make_runner()
	pour_recipe(late, db.main_recipe("p_omega"))
	late.minute = late.shift_end() - 100
	check(not late.start_run("p_omega")["ok"] and not late.flask.is_empty(), "обе ступени и отправка должны помещаться в смену")
	for day_no in range(1, 6):
		var shift := make_runner()
		shift.day_events = db.events_for(day_no)
		shift.orders = db.day_data(day_no)["orders"].duplicate(true)
		for order: Dictionary in shift.orders:
			var pid := String(order["product_id"])
			shift.accept_order(order["id"])
			var recipe: Dictionary = db.main_recipe(pid)
			if pid == "p_kataliz_m":
				recipe = _alt_recipe(db, pid)
			check(pour_recipe(shift, recipe), "день %d: запаса хватает на %s" % [day_no, pid])
			check(shift.start_run(pid)["ok"], "день %d: прибор доступен" % day_no)
			for vessel in OrderEvaluator.vessel_chain(db.get_product(pid)):
				check(shift.pending_run.get("vessel") == vessel, "день %d: ступень %s" % [day_no, vessel])
				shift.report_run(1.0)
			check(shift.close_batch().get("passed", false), "день %d: завершён %s" % [day_no, pid])
		check(shift.closed_orders == shift.orders.size(), "все заказы смены %d выполнимы" % day_no)
	return finish()


## Альтернативная ветка рецепта (без запрещённого реагента).
func _alt_recipe(db: Node, pid: String) -> Dictionary:
	for rec: Dictionary in db.all_recipes(pid):
		if String(rec["variant"]) == "alt":
			return rec
	return {}
