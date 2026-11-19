## Тест 3: пустая смесь, перелив, границы допуска, NaN-защита (§8.3).
extends TestBase


func _init() -> void:
	suite_name = "test_evaluator"


func run() -> Dictionary:
	var target := Vector2(7.0, 0.0)

	# q1: в центре = 1, за 2R = 0
	check(OrderEvaluator.q1_for(target, target, 1.0) == 1.0, "q1 в центре цели = 1")
	check(OrderEvaluator.q1_for(Vector2(9.0, 0.0), target, 1.0) == 0.0, "q1 за 2R = 0")
	check(OrderEvaluator.q1_for(Vector2(8.0, 0.0), target, 1.0) == 0.5, "q1 на границе R = 0.5")
	check(OrderEvaluator.q1_for(Vector2(INF, 0.0), target, 1.0) == 0.0, "NaN/INF-защита q1")
	check(OrderEvaluator.q1_for(Vector2(NAN, 0.0), target, 1.0) == 0.0, "NaN-защита q1")

	# Радиус ≤ 0 не даёт деления на ноль
	check(OrderEvaluator.q1_for(target, target, 0.0) == 1.0, "radius=0 не роняет (мин 0.1)")

	# Окно: узкое при грязной смеси, широкое при точной (§4.4)
	var base := [45.0, 70.0]
	var w0: Array = OrderEvaluator.window_for(0.0, base, 0.6, 0.8)
	var w1: Array = OrderEvaluator.window_for(1.0, base, 0.6, 0.8)
	var wm: Array = OrderEvaluator.window_for(0.5, base, 0.6, 0.8)
	check(absf(float(w0[1]) - float(w0[0]) - 15.0) < 0.01, "q1=0: ширина 0.6 базы (15)")
	check(absf(float(w1[1]) - float(w1[0]) - 35.0) < 0.01, "q1=1: ширина 1.4 базы (35)")
	check(absf(float(wm[1]) - float(wm[0]) - 25.0) < 0.01, "q1=0.5: ширина базы (25)")
	var c0 := (float(w0[0]) + float(w0[1])) * 0.5
	check(absf(c0 - 57.5) < 0.01, "центр окна сохраняется")
	check(OrderEvaluator.window_for(0.5, [], 0.6, 0.8).is_empty(), "нет окна — пустой результат")
	check(OrderEvaluator.window_for(0.5, [70.0, 45.0], 0.6, 0.8).is_empty(), "перевёрнутое окно отброшено")

	# Качество: границы допуска 79.5 vs 80 (§8.3)
	check(OrderEvaluator.run_quality(0.495, 1.0, 1.0, 0.0) == 50, "качество 49.5 -> 50")
	check(OrderEvaluator.run_quality(0.795, 0.0, 1.0, 0.0) == 80, "качество 79.5 -> 80")
	check(OrderEvaluator.passes(80, 80), "80 проходит при допуске 80")
	check(OrderEvaluator.passes(79, 80) == false, "79 не проходит при допуске 80")
	check(OrderEvaluator.run_quality(2.0, -5.0, 0.7, 0.3) <= 100, "кламп сверху")
	check(OrderEvaluator.run_quality(-2.0, -5.0, 0.7, 0.3) == 0, "кламп снизу")
	check(OrderEvaluator.run_quality(NAN, NAN, 0.7, 0.3) == 0, "NaN-защита качества")

	# Цепочка сосудов
	var chain_product := {"vessel": "chain", "chain": ["autoclave", "microreactor"]}
	check(OrderEvaluator.vessel_chain(chain_product).size() == 2, "цепочка из 2 ступеней")
	check(OrderEvaluator.vessel_chain({"vessel": "autoclave"}).size() == 1, "одиночный сосуд — 1 ступень")
	check(OrderEvaluator.base_window_for({"temp_window": [1.0, 2.0]}, "microreactor").size() == 2, "окно микрореактора")
	check(OrderEvaluator.base_window_for({}, "autoclave").is_empty(), "нет окна автоклава -> пусто")

	# Эффект апгрейдов: радиус ×0.85^n, допуск +5n
	check(absf(OrderEvaluator.effective_radius(2.0, 1, 0.85) - 1.7) < 0.001, "радиус после 1 апгрейда")
	check(OrderEvaluator.effective_min_quality(75, 1, 5) == 80, "допуск после 1 апгрейда")
	check(OrderEvaluator.effective_min_quality(75, 2, 5) == 85, "допуск после 2 апгрейдов")
	return finish()
