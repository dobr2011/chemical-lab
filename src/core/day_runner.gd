## DayRunner — ядро игрового дня (NIGHT_PLAN §4.5–4.9). Чистая логика без UI.
## Управляет временем смены, заказами, запасами реагентов, колбой, прогонами,
## репутацией и сводкой. Данные приходят из DB через GameState (или тестов).
class_name DayRunner
extends RefCounted

const EPS := 0.0001

var day := 1
var orders: Array = []            # {id, client, product_id, qty, min_quality, reward, status, quality}
var stocks: Dictionary = {}       # reagent_id -> мл (текущий остаток дня)
var reagents: Dictionary = {}     # id -> данные реагента (только чтение)
var products: Dictionary = {}     # id -> данные продукта (только чтение)
var worker: Dictionary = {}       # {id, name, pour_jitter}
var rules: Dictionary = {}
var day_events: Array = []        # события этого дня
var difficulty_shift := 0         # сколько апгрейдов взято (клиенты строже)

var flask: Mixture
var minute := 480.0               # минуты от полуночи (08:00 = 480)
var reputation := 50
var warnings_in := 0              # предупреждений подряд на входе
var flask_level := 0
var flask_jitter_mult := 1.0
var autodoser_left := 0
var pending_run: Dictionary = {}  # идущий прогон (мини-игра реактора)
var batch: Dictionary = {}        # готовая партия у пневмопочты
var money := 0.0
var closed_orders := 0
var failed_orders := 0
var book_reads := 0
var log: Array = []               # строки для сводки дня
var _pour_rate_cached := -1.0     # кэш rules.pour_ml_per_sec


func setup(cfg: Dictionary) -> void:
	day = int(cfg.get("day", 1))
	var src_orders: Variant = cfg.get("orders", [])
	orders = (src_orders as Array).duplicate(true) if src_orders is Array else []
	var src_stocks: Variant = cfg.get("stocks", {})
	stocks = (src_stocks as Dictionary).duplicate(true) if src_stocks is Dictionary else {}
	reagents = cfg.get("reagents", {})
	products = cfg.get("products", {})
	worker = cfg.get("worker", {})
	rules = cfg.get("rules", {})
	day_events = cfg.get("events", [])
	difficulty_shift = int(cfg.get("difficulty_shift", 0))
	flask_level = int(cfg.get("flask_level", 0))
	flask_jitter_mult = float(cfg.get("flask_jitter_mult", 1.0))
	autodoser_left = int(cfg.get("autodoser_charges", 0))
	reputation = int(cfg.get("reputation", 50))
	warnings_in = int(cfg.get("warnings", 0))
	minute = _rule("shift.start_min", 480.0)
	_pour_rate_cached = -1.0
	flask = Mixture.new(_rule("flask_max_ml", 100.0))


# --- Правила (вложенные через точку) ---
func _rule(path: String, def: float) -> float:
	var node: Variant = rules
	for part: String in path.split("."):
		if (node is Dictionary) and (node as Dictionary).has(part):
			node = (node as Dictionary)[part]
		else:
			return def
	return float(node) if (node is float) or (node is int) else def


# --- Время смены ---
func shift_start() -> float:
	return _rule("shift.start_min", 480.0)


func shift_end() -> float:
	return _rule("shift.end_min", 1080.0)


func time_left_min() -> float:
	return maxf(0.0, shift_end() - minute)


func can_spend(m: float) -> bool:
	return minute + maxf(0.0, m) <= shift_end() + EPS


## Списать время. false — не хватает до конца смены (списание не делается).
func spend_minutes(m: float) -> bool:
	if not can_spend(m):
		return false
	minute += maxf(0.0, m)
	return true


func is_day_over() -> bool:
	return time_left_min() <= EPS


func clock_string() -> String:
	var total := int(minute)
	return "%02d:%02d" % [total / 60, total % 60]


func spent_min() -> float:
	return minute - shift_start()


func pour_jitter() -> float:
	return float(worker.get("pour_jitter", 1.0)) * flask_jitter_mult * _rule("base_jitter_ml", 0.8)


## Кэш скорости налива (горячий путь — вызывается каждый тик налива).
func pour_rate() -> float:
	if _pour_rate_cached >= 0.0:
		return _pour_rate_cached
	_pour_rate_cached = _rule("pour_ml_per_sec", 12.0)
	return _pour_rate_cached


# --- Заказы ---
func find_order(id: String) -> Dictionary:
	for o: Dictionary in orders:
		if String(o["id"]) == id:
			return o
	return {}


func accept_order(id: String) -> bool:
	var o := find_order(id)
	if o.is_empty() or String(o["status"]) != "offered":
		return false
	o["status"] = "taken"
	return true


func offered_count() -> int:
	var n := 0
	for o: Dictionary in orders:
		if String(o["status"]) == "offered":
			n += 1
	return n


func taken_open() -> Array:
	var out: Array = []
	for o: Dictionary in orders:
		if String(o["status"]) == "taken":
			out.append(o)
	return out


# --- События дня ---
func _has_event(type: String) -> bool:
	for ev: Dictionary in day_events:
		if String(ev.get("type", "")) == type:
			return true
	return false


func reactor_locked() -> bool:
	return _has_event("reactor_maintenance")


func contaminated_list() -> Array:
	var out: Array = []
	for ev: Dictionary in day_events:
		if String(ev.get("type", "")) == "contaminated":
			out.append(String(ev.get("reagent", "")))
	return out


func is_contaminated(reagent_id: String) -> bool:
	return contaminated_list().has(reagent_id)


func _flask_contaminated() -> bool:
	for id: String in contaminated_list():
		if flask.has_reagent(id):
			return true
	return false


# --- Налив (сессия: begin -> pour_ml* -> end) ---
## Открыть сессию налива: списывает время, проверяет запасы.
func begin_pour(reagent_id: String) -> Dictionary:
	if is_day_over():
		return {"ok": false, "error": "day_over"}
	if not reagents.has(reagent_id):
		return {"ok": false, "error": "no_reagent"}
	if float(stocks.get(reagent_id, 0.0)) <= EPS:
		return {"ok": false, "error": "no_stock"}
	if not can_spend(_rule("time_cost.pour_min", 10.0)):
		return {"ok": false, "error": "no_time"}
	spend_minutes(_rule("time_cost.pour_min", 10.0))
	return {"ok": true}


## Долить мл в колбу (уже внутри открытой сессии). Возвращает фактически налитое.
func pour_ml(reagent_id: String, ml: float) -> float:
	var avail := float(stocks.get(reagent_id, 0.0))
	var give := minf(maxf(0.0, ml), avail)
	give = flask.clip_ml(give)
	if give <= EPS:
		return 0.0
	stocks[reagent_id] = avail - give
	flask.add(reagent_id, give)
	return give


## Отобрать мл из колбы (дрожь сопла: реагент теряется, запас уже списан).
func remove_ml(reagent_id: String, ml: float) -> float:
	if flask.is_empty():
		return 0.0
	var have := flask.amount_of(reagent_id)
	var take := minf(maxf(0.0, ml), have)
	if take <= EPS:
		return 0.0
	flask.contents[reagent_id] = have - take
	if flask.contents[reagent_id] <= EPS:
		flask.contents.erase(reagent_id)
	return take


## Слить смесь: реагенты потеряны, время −15 мин (§4.3).
func drain_flask() -> bool:
	if flask.is_empty():
		return false
	flask.clear()
	spend_minutes(_rule("time_cost.drain_min", 15.0))
	return true


## Чтение справочника: −5 мин.
func read_book() -> void:
	book_reads += 1
	spend_minutes(_rule("time_cost.book_min", 5.0))


## Заряд автодозатора: UI сам нальёт точно до цели без дрожи.
func use_autodoser() -> bool:
	if autodoser_left <= 0:
		return false
	autodoser_left -= 1
	return true


# --- Прогон (реактор/автоклав) ---
func start_run(product_id: String) -> Dictionary:
	if is_day_over():
		return {"ok": false, "error": "day_over"}
	if not batch.is_empty():
		return {"ok": false, "error": "batch_pending"}
	if not pending_run.is_empty():
		return {"ok": false, "error": "run_in_progress"}
	if flask.is_empty():
		return {"ok": false, "error": "flask_empty"}
	var product: Dictionary = products.get(product_id, {})
	if product.is_empty():
		return {"ok": false, "error": "no_product"}
	var chain := OrderEvaluator.vessel_chain(product)
	var vessel := String(chain[0])
	if vessel == "microreactor" and reactor_locked():
		return {"ok": false, "error": "maintenance"}
	var forbidden := _forbidden_for(product_id)
	if forbidden != "" and flask.has_reagent(forbidden):
		return {"ok": false, "error": "forbidden", "reagent": forbidden}
	var base := OrderEvaluator.base_window_for(product, vessel)
	if base.is_empty():
		return {"ok": false, "error": "no_window"}
	var result := _spend_for_vessel(vessel)
	if not result["ok"]:
		return result
	var radius := OrderEvaluator.effective_radius(float(product.get("radius", 1.0)), difficulty_shift, _rule("upgrade_shift.radius_mult", 0.85))
	var target := Vector2(float(product.get("target_ph", 7.0)), float(product.get("target_reactivity", 0.0)))
	var q1 := OrderEvaluator.q1_for(flask.point(reagents), target, radius)
	var contaminated := _flask_contaminated()
	if contaminated:
		q1 = 0.0  # мутный реагент портит любую смесь (§4.7)
	pending_run = {
		"product_id": product_id, "q1": q1, "vessel": vessel, "stage": 0,
		"q2s": [], "seconds": _rule("run_seconds", 8.0),
		"contaminated": contaminated,
		"window": OrderEvaluator.window_for(q1, base, _rule("window.lo_mult", 0.6), _rule("window.hi_mult", 0.8)),
	}
	flask.clear()  # смесь выгружена в прибор
	return {"ok": true, "window": pending_run["window"], "seconds": pending_run["seconds"], "q1": q1, "vessel": vessel}


## Реагент, запрещённый открытым заказом на этот продукт ("" — без запрета).
func _forbidden_for(product_id: String) -> String:
	for o: Dictionary in orders:
		if String(o["status"]) == "taken" and String(o["product_id"]) == product_id:
			var f := String(o.get("forbid_reagent", ""))
			if not f.is_empty():
				return f
	return ""


## Сообщить долю времени в окне текущей ступени. Цепочка — вернёт next с новым окном.
func report_run(q2_stage: float) -> Dictionary:
	if pending_run.is_empty():
		return {"ok": false, "error": "no_run"}
	(pending_run["q2s"] as Array).append(clampf(q2_stage, 0.0, 1.0))
	var product: Dictionary = products.get(String(pending_run["product_id"]), {})
	var chain := OrderEvaluator.vessel_chain(product)
	var next_stage := int(pending_run["stage"]) + 1
	if next_stage < chain.size():
		var vessel := String(chain[next_stage])
		var base := OrderEvaluator.base_window_for(product, vessel)
		if base.is_empty():
			return {"ok": false, "error": "no_window"}
		var result := _spend_for_vessel(vessel)
		if not result["ok"]:
			return result
		var q1 := float(pending_run["q1"])
		pending_run["stage"] = next_stage
		pending_run["vessel"] = vessel
		pending_run["window"] = OrderEvaluator.window_for(q1, base, _rule("window.lo_mult", 0.6), _rule("window.hi_mult", 0.8))
		return {"ok": true, "next": true, "vessel": vessel, "window": pending_run["window"], "seconds": pending_run["seconds"]}
	# Финал: средняя доля по ступеням -> качество партии
	var avg := 0.0
	for v: float in pending_run["q2s"]:
		avg += v
	avg /= maxf(1.0, float((pending_run["q2s"] as Array).size()))
	var quality := OrderEvaluator.run_quality(float(pending_run["q1"]), avg, _rule("quality.w1", 0.7), _rule("quality.w2", 0.3))
	batch = {"product_id": String(pending_run["product_id"]), "quality": quality, "q1": float(pending_run["q1"]), "q2": avg}
	pending_run = {}
	return {"ok": true, "done": true, "batch": batch.duplicate()}


## Брак мини-игры (вне окна > 3 с): партия потеряна, реактивы сгорели (§4.4).
func cancel_run() -> void:
	if pending_run.is_empty():
		return
	log.append({"text": "Брак в приборе: партия %s потеряна." % String(pending_run.get("product_id", "?")), "kind": "fail"})
	pending_run = {}


func _spend_for_vessel(vessel: String) -> Dictionary:
	var key := "time_cost.microreactor_min" if vessel == "microreactor" else "time_cost.autoclave_min"
	var cost := _rule(key, 60.0)
	if not can_spend(cost):
		return {"ok": false, "error": "no_time"}
	spend_minutes(cost)
	return {"ok": true}


# --- Пневмопочта ---
## Отправить готовую партию. Найдёт открытый заказ с этим продуктом.
func close_batch() -> Dictionary:
	if batch.is_empty():
		return {"ok": false, "error": "no_batch"}
	if not can_spend(_rule("time_cost.send_min", 5.0)):
		return {"ok": false, "error": "no_time"}
	spend_minutes(_rule("time_cost.send_min", 5.0))
	var quality := int(batch["quality"])
	var pid := String(batch["product_id"])
	for o: Dictionary in orders:
		if String(o["status"]) == "taken" and String(o["product_id"]) == pid:
			var minq := OrderEvaluator.effective_min_quality(int(o["min_quality"]), difficulty_shift, int(_rule("upgrade_shift.min_quality_bonus", 5)))
			var passed := OrderEvaluator.passes(quality, minq)
			o["quality"] = quality
			var rep_delta := 0
			if passed:
				o["status"] = "done"
				var pay := float(o["reward"]) * float(o["qty"])
				# Премия за безупречное качество (rules.quality.bonus_threshold)
				var bonus := 0.0
				if quality >= int(_rule("quality.bonus_threshold", 95.0)):
					bonus = pay * float(_rule("quality.bonus_mult", 0.25))
					money += bonus
				money += pay
				closed_orders += 1
				rep_delta = int(_rule("reputation.pass_order", 5))
			else:
				o["status"] = "failed"
				failed_orders += 1
				rep_delta = int(_rule("reputation.fail_order", -20))
			reputation += rep_delta
			log.append({"text": "%s: %s — качество %d%% (нужно ≥%d)" % [String(o["client"]), String(o["id"]), quality, minq], "kind": "ok" if passed else "fail", "order_id": String(o["id"]), "passed": passed, "quality": quality})
			if passed and int(batch.get("quality", 0)) >= int(_rule("quality.bonus_threshold", 95.0)):
				log.append({"text": "Премия за безупречное качество: +%.0f ₽" % (float(o["reward"]) * float(o["qty"]) * float(_rule("quality.bonus_mult", 0.25))), "kind": "bonus"})
			var res := {"ok": true, "order_id": String(o["id"]), "passed": passed, "quality": quality, "rep_delta": rep_delta, "free": false}
			batch = {}
			return res
	log.append({"text": "Свободный прогон (%s, кач. %d%%) — заказ не найден, продукт ушёл в стол." % [pid, quality], "kind": "free", "quality": quality})
	var res2 := {"ok": true, "free": true, "quality": quality}
	batch = {}
	return res2


# --- Конец дня ---
## Сводка: непринятые заказы −5 репутации каждый, открытые — провал −20 (§4.2, §4.5).
func end_day() -> Dictionary:
	var rep_start := reputation
	var unaccepted := offered_count()
	if unaccepted > 0:
		reputation += int(_rule("reputation.reject_order", -5)) * unaccepted
	var open_fail := 0
	for o: Dictionary in orders:
		if String(o["status"]) == "taken":
			o["status"] = "failed"
			open_fail += 1
			failed_orders += 1
			log.append({"text": "%s: заказ %s не закрыт до конца смены." % [String(o["client"]), String(o["id"])], "kind": "fail", "order_id": String(o["id"]), "passed": false, "quality": 0})
	if open_fail > 0:
		reputation += int(_rule("reputation.fail_order", -20)) * open_fail
	reputation = clampi(reputation, int(_rule("fail_rep_floor", 0.0)), 100)
	var warning := reputation < int(_rule("reputation.warning_below", 40.0))
	var fired := warning and (warnings_in + 1 >= int(_rule("reputation.fired_after_warnings", 2.0)))
	var upgrade_ready := reputation >= int(_rule("reputation.upgrade_above", 80.0)) and not fired
	var result_key := "fired" if fired else ("fail" if (open_fail > 0 or failed_orders > 0 or warning or unaccepted > 0) else "ok")
	var lines: Array = []
	for entry: Dictionary in log:
		lines.append(entry)
	return {
		"day": day,
		"rep_start": rep_start,
		"rep_end": reputation,
		"rep_delta": reputation - rep_start,
		"warning": warning,
		"fired": fired,
		"upgrade_ready": upgrade_ready,
		"result_key": result_key,
		"lines": lines,
		"money": money,
		"time_spent_min": spent_min(),
		"book_reads": book_reads,
		"unaccepted": unaccepted,
		"closed_orders": closed_orders,
		"failed_orders": failed_orders,
		"leftover": stocks.duplicate(true),
	}
