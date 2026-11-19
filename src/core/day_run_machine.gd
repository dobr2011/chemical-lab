## DayRunMachine — прогоны смеси в приборах (§4.4): старт, ступени цепочки,
## финал партии, брак. Выделен из DayRunner для компактности ядра.
## Все операции мутируют состояние переданного runner.
class_name DayRunMachine
extends RefCounted


## Запустить прогон смеси по продукту. Проверки: время, партия, колба,
## профилактика, запрещённый реагент. Возвращает окно и длительность.
static func start(runner: DayRunner, product_id: String) -> Dictionary:
	if runner.is_day_over():
		return {"ok": false, "error": "day_over"}
	if not runner.batch.is_empty():
		return {"ok": false, "error": "batch_pending"}
	if not runner.pending_run.is_empty():
		return {"ok": false, "error": "run_in_progress"}
	if runner.flask.is_empty():
		return {"ok": false, "error": "flask_empty"}
	var product: Dictionary = runner.products.get(product_id, {})
	if product.is_empty():
		return {"ok": false, "error": "no_product"}
	var chain := OrderEvaluator.vessel_chain(product)
	var vessel := String(chain[0])
	if vessel == "microreactor" and runner.reactor_locked():
		return {"ok": false, "error": "maintenance"}
	var forbidden := _forbidden_for(runner, product_id)
	if forbidden != "" and runner.flask.has_reagent(forbidden):
		return {"ok": false, "error": "forbidden", "reagent": forbidden}
	var base := OrderEvaluator.base_window_for(product, vessel)
	if base.is_empty():
		return {"ok": false, "error": "no_window"}
	var spend := _spend_for_vessel(runner, vessel)
	if not spend["ok"]:
		return spend
	var radius := OrderEvaluator.effective_radius(float(product.get("radius", 1.0)), runner.difficulty_shift, runner._rule("upgrade_shift.radius_mult", 0.85))
	var target := Vector2(float(product.get("target_ph", 7.0)), float(product.get("target_reactivity", 0.0)))
	var q1 := OrderEvaluator.q1_for(runner.flask.point(runner.reagents), target, radius)
	var contaminated := runner._flask_contaminated()
	if contaminated:
		q1 = 0.0  # мутный реагент портит любую смесь (§4.7)
	runner.pending_run = {
		"product_id": product_id, "q1": q1, "vessel": vessel, "stage": 0,
		"q2s": [], "seconds": runner._rule("run_seconds", 8.0),
		"contaminated": contaminated,
		"window": OrderEvaluator.window_for(q1, base, runner._rule("window.lo_mult", 0.6), runner._rule("window.hi_mult", 0.8)),
	}
	runner.flask.clear()  # смесь выгружена в прибор
	return {"ok": true, "window": runner.pending_run["window"], "seconds": runner.pending_run["seconds"], "q1": q1, "vessel": vessel}


## Доля времени в окне текущей ступени. Цепочка возвращает next с новым окном,
## иначе done с готовой партией (качество из q1 и средней q2).
static func report(runner: DayRunner, q2_stage: float) -> Dictionary:
	if runner.pending_run.is_empty():
		return {"ok": false, "error": "no_run"}
	(runner.pending_run["q2s"] as Array).append(clampf(q2_stage, 0.0, 1.0))
	var product: Dictionary = runner.products.get(String(runner.pending_run["product_id"]), {})
	var chain := OrderEvaluator.vessel_chain(product)
	var next_stage := int(runner.pending_run["stage"]) + 1
	if next_stage < chain.size():
		var vessel := String(chain[next_stage])
		var base := OrderEvaluator.base_window_for(product, vessel)
		if base.is_empty():
			return {"ok": false, "error": "no_window"}
		var spend := _spend_for_vessel(runner, vessel)
		if not spend["ok"]:
			return spend
		var q1 := float(runner.pending_run["q1"])
		runner.pending_run["stage"] = next_stage
		runner.pending_run["vessel"] = vessel
		runner.pending_run["window"] = OrderEvaluator.window_for(q1, base, runner._rule("window.lo_mult", 0.6), runner._rule("window.hi_mult", 0.8))
		return {"ok": true, "next": true, "vessel": vessel, "window": runner.pending_run["window"], "seconds": runner.pending_run["seconds"]}
	# Финал: средняя доля по ступеням -> качество партии
	var avg := 0.0
	for v: float in runner.pending_run["q2s"]:
		avg += v
	avg /= maxf(1.0, float((runner.pending_run["q2s"] as Array).size()))
	var quality := OrderEvaluator.run_quality(float(runner.pending_run["q1"]), avg, runner._rule("quality.w1", 0.7), runner._rule("quality.w2", 0.3))
	runner.batch = {"product_id": String(runner.pending_run["product_id"]), "quality": quality, "q1": float(runner.pending_run["q1"]), "q2": avg}
	runner.pending_run = {}
	return {"ok": true, "done": true, "batch": runner.batch.duplicate()}


## Брак мини-игры (вне окна > 3 с): партия потеряна, реактивы сгорели.
static func cancel(runner: DayRunner) -> void:
	if runner.pending_run.is_empty():
		return
	runner.log.append({"text": "Брак в приборе: партия %s потеряна." % String(runner.pending_run.get("product_id", "?")), "kind": "fail"})
	runner.pending_run = {}


static func _spend_for_vessel(runner: DayRunner, vessel: String) -> Dictionary:
	var key := "time_cost.microreactor_min" if vessel == "microreactor" else "time_cost.autoclave_min"
	var cost := runner._rule(key, 60.0)
	if not runner.can_spend(cost):
		return {"ok": false, "error": "no_time"}
	runner.spend_minutes(cost)
	return {"ok": true}


static func _forbidden_for(runner: DayRunner, product_id: String) -> String:
	for o: Dictionary in runner.orders:
		if String(o["status"]) == "taken" and String(o["product_id"]) == product_id:
			var f := String(o.get("forbid_reagent", ""))
			if not f.is_empty():
				return f
	return ""
