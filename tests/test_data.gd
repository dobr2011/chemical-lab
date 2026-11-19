## Тест 1: все JSON читаются, схема валидна, ссылки целы, дублей нет (§8.1).
extends TestBase


func _init() -> void:
	suite_name = "test_data"


func run() -> Dictionary:
	var db := make_db()
	check(db.last_errors.is_empty(), "загрузка res://data без ошибок, есть: %s" % str(db.last_errors))
	check(db.reagents.size() == 10, "10 реагентов, есть %d" % db.reagents.size())
	check(db.products.size() == 6, "6 продуктов, есть %d" % db.products.size())
	check(db.recipes.size() == 7, "7 рецептов (6 основных + 1 альт), есть %d" % db.recipes.size())
	for d: int in [1, 2, 3, 4, 5]:
		check(db.days.has(d), "день %d присутствует" % d)
	check(db.workers.size() == 5, "5 лаборантов, есть %d" % db.workers.size())
	check(db.flask_levels.size() == 2, "2 уровня посуды")
	check(not db.autodoser.is_empty(), "автодозатор описан")
	check(not db.phrases.is_empty(), "фразы загружены")
	check(db.events_for(3).size() == 1, "событие дня 3")
	check(db.events_for(4).size() == 1, "событие дня 4")
	check(not db.tutorial.is_empty(), "туториал загружен")

	# Нет дублей id (валидатор отбрасывает, проверяем уникальность на выходе)
	var ids := []
	for r: Dictionary in db.reagents.values():
		ids.append(r["id"])
	check(ids.size() == 10, "все реагенты с уникальными id")

	# Ссылки: рецепт -> реагенты и продукт
	var ok_refs := true
	for rec: Dictionary in db.recipes:
		if not db.products.has(String(rec["product_id"])):
			ok_refs = false
		for st: Dictionary in rec["steps"]:
			if not db.reagents.has(String(st["reagent"])):
				ok_refs = false
	check(ok_refs, "все ссылки рецептов целы")

	# У каждого продукта есть основной рецепт
	var ok_main := true
	for p: String in db.products.keys():
		if db.main_recipe(p).is_empty():
			ok_main = false
	check(ok_main, "у каждого продукта есть основной рецепт")

	# Сосуды: окно для своего сосуда задано
	var ok_windows := true
	for p: Dictionary in db.products.values():
		var chain := OrderEvaluator.vessel_chain(p)
		for v: String in chain:
			if OrderEvaluator.base_window_for(p, v).is_empty():
				ok_windows = false
	check(ok_windows, "у каждого сосуда продуктов задано окно режима")

	# Заказы ссылаются на продукты и в разумных пределах допусков
	var ok_orders := true
	for d: int in [1, 2, 3, 4, 5]:
		for o: Dictionary in db.day_data(d)["orders"]:
			if not db.products.has(String(o["product_id"])):
				ok_orders = false
			if int(o["min_quality"]) < 50 or int(o["min_quality"]) > 95:
				ok_orders = false
	check(ok_orders, "заказы корректны (продукт и допуск 50..95)")

	# День 3 — все заказы на автоклаве (микрореактор на профилактике)
	var ok_d3 := true
	for o: Dictionary in db.day_data(3)["orders"]:
		if String(db.products[String(o["product_id"])]["vessel"]) == "microreactor":
			ok_d3 = false
	check(ok_d3, "день 3: заказы только под автоклав")

	# Правила: ключевые величины
	check(absf(db.rule("time_cost.pour_min", 0) - 10.0) < 0.01, "правило pour_min = 10")
	check(absf(db.rule("quality.w1", 0) - 0.7) < 0.01, "правило w1 = 0.7")
	check(db.rule("shift.end_min", 0) == 1080.0, "конец смены 18:00")
	check((db.rules.get("clients", []) as Array).size() >= 5, "список клиентов для практики")
	check(db.rule("quality.bonus_threshold", 0) == 95.0, "порог премии 95")
	check(int(db.rule("endless.first_day", 0)) == 6, "практика с дня 6")

	# Запрещённые реагенты в заказах валидны и ссылаются на существующие реагенты
	var ok_forbid := true
	for d: int in [1, 2, 3, 4, 5]:
		for o: Dictionary in db.day_data(d)["orders"]:
			var f := String(o.get("forbid_reagent", ""))
			if not f.is_empty() and not db.reagents.has(f):
				ok_forbid = false
	check(ok_forbid, "forbid_reagent ссылается на существующие реагенты")
	check(String(db.day_data(3)["orders"][0]["forbid_reagent"]) == "r_oksitin", "день 3: Катализ-М без Окситина")

	# Генератор практики: детерминирован, заказы валидны
	var clients: Array = db.rules["clients"]
	var gen1 := OrderGen.generate(6, db.products, db.reagents, db.recipes_by_product, clients, db.rules, 0, 5)
	var gen2 := OrderGen.generate(6, db.products, db.reagents, db.recipes_by_product, clients, db.rules, 0, 5)
	check(gen1.size() >= 1 and gen1.size() <= 3, "практика: 1–3 заказа (%d)" % gen1.size())
	var same := gen1.size() == gen2.size()
	if same:
		for i: int in gen1.size():
			if String(gen1[i]["id"]) != String(gen2[i]["id"]):
				same = false
	check(same, "генерация детерминирована по дню")
	var gen_ok := true
	for o: Dictionary in gen1:
		if not db.products.has(String(o["product_id"])):
			gen_ok = false
		if int(o["min_quality"]) < 50 or int(o["min_quality"]) > 95:
			gen_ok = false
		var f := String(o["forbid_reagent"])
		if not f.is_empty():
			if not db.reagents.has(f):
				gen_ok = false
			else:
				# запрет выполним: реагент отсутствует в основных рецептах продукта
				for rec: Dictionary in db.all_recipes(String(o["product_id"])):
					if String(rec["variant"]) == "main":
						for st: Dictionary in rec["steps"]:
							if String(st["reagent"]) == f:
								gen_ok = false
	check(gen_ok, "сгенерированные заказы валидны и выполнимы")

	# Фразы: пулы непустые
	for pool: String in ["ok", "fail", "fired"]:
		check((db.phrases[pool] as Array).size() >= 2, "пул фраз '%s' не пустой" % pool)
	return finish()
