## Тест 2: каждый рецепт при точном наливе попадает в радиус продукта (§8.2).
extends TestBase


func _init() -> void:
	suite_name = "test_mixture"


func run() -> Dictionary:
	var db := make_db()

	# Формулы округления стабильны
	check(OrderEvaluator.run_quality(0.795, 1.0, 1.0, 0.0) == OrderEvaluator.run_quality(0.795, 1.0, 1.0, 0.0), "округление стабильно")

	for rec: Dictionary in db.recipes:
		var product: Dictionary = db.get_product(String(rec["product_id"]))
		var mix := Mixture.new(100.0)
		var tag := "%s (%s)" % [String(rec["product_id"]), String(rec["variant"])]
		for st: Dictionary in rec["steps"]:
			var added := mix.add(String(st["reagent"]), float(st["ml"]))
			check(added, "%s: шаг %s налился" % [tag, String(st["reagent"])])
		check(absf(mix.total_ml() - float(rec["total_ml"])) < 0.01, "%s: объём %s" % [tag, str(mix.total_ml())])
		var target := Vector2(float(product["target_ph"]), float(product["target_reactivity"]))
		var point := mix.point(db.reagents)
		var dist := point.distance_to(target)
		var radius := float(product["radius"])
		check(dist <= radius * 0.05, "%s: точный налив в цели (dist=%.3f ≤ %.3f)" % [tag, dist, radius * 0.05])
		var q1 := OrderEvaluator.q1_for(point, target, radius)
		check(q1 > 0.98, "%s: q1 почти единица (%.3f)" % [tag, q1])

	# Колба > 100 мл невозможна
	var mix2 := Mixture.new(100.0)
	check(mix2.add("r_osnova0", 60.0), "60 мл налилось")
	check(not mix2.add("r_osnova0", 41.0), "перелив сверх 100 мл отклонён")
	check(mix2.add("r_osnova0", 40.0), "ровно до 100 мл наливается")
	check(absf(mix2.total_ml() - 100.0) < 0.001, "итого ровно 100")
	check(mix2.free_ml() < 0.001, "свободного места нет")

	# Некорректные значения отклоняются
	var mix3 := Mixture.new(100.0)
	check(not mix3.add("r_osnova0", -5.0), "отрицательный объём отклонён")
	check(not mix3.add("", 5.0), "пустой id отклонён")
	check(not mix3.add("r_osnova0", NAN), "NaN отклонён")
	check(not mix3.add("r_osnova0", INF), "INF отклонён")
	check(mix3.is_empty(), "после отказов смесь пуста")

	# Точка пустой смеси — ZERO (NaN-защита)
	check(Mixture.new().point(db.reagents) == Vector2.ZERO, "пустая смесь даёт ZERO")

	# Цвет смеси между цветами компонентов
	var mix4 := Mixture.new()
	mix4.add("r_gydrolit", 50.0)
	mix4.add("r_lumenit", 50.0)
	var c := mix4.color(db.reagents)
	check(c.g > 0.6, "цвет смеси осмысленный (g=%.2f)" % c.g)
	check(mix4.share("r_gydrolit") > 0.499 and mix4.share("r_gydrolit") < 0.501, "доля 50/50")

	# Восстановление из снимка
	var snap := mix4.snapshot()
	var mix5 := Mixture.new()
	mix5.restore(snap)
	check(absf(mix5.total_ml() - 100.0) < 0.001, "restore возвращает объём")
	check(mix5.point(db.reagents).distance_to(mix4.point(db.reagents)) < 0.001, "restore возвращает точку")
	return finish()
