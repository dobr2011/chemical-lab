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
var recipes: Dictionary = {}
var worker: Dictionary = {}       # {id, name, pour_jitter}
var rules: Dictionary = {}
var day_events: Array = []        # события этого дня
var difficulty_shift := 0         # сколько апгрейдов взято (клиенты строже)

var flask: Mixture
var minute := 480.0               # минуты от полуночи (08:00 = 480)
var morning_rep := 50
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
var pour_sessions := 0            # наливов за день (простой = предупреждение)
var log: Array = []               # строки для сводки дня


func setup(cfg: Dictionary) -> void:
	day = int(cfg.get("day", 1))
	var src_orders: Variant = cfg.get("orders", [])
	orders = (src_orders as Array).duplicate(true) if src_orders is Array else []
	var src_stocks: Variant = cfg.get("stocks", {})
	stocks = (src_stocks as Dictionary).duplicate(true) if src_stocks is Dictionary else {}
	reagents = cfg.get("reagents", {})
	products = cfg.get("products", {})
	recipes = cfg.get("recipes", {})
	worker = cfg.get("worker", {})
	rules = cfg.get("rules", {})
	day_events = cfg.get("events", [])
	difficulty_shift = int(cfg.get("difficulty_shift", 0))
	flask_level = int(cfg.get("flask_level", 0))
	flask_jitter_mult = float(cfg.get("flask_jitter_mult", 1.0))
	autodoser_left = int(cfg.get("autodoser_charges", 0))
	reputation = int(cfg.get("reputation", 50))
	morning_rep = reputation
	warnings_in = int(cfg.get("warnings", 0))
	minute = _rule("shift.start_min", 480.0)
	pour_sessions = 0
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


# --- Заказы ---
func find_order(id: String) -> Dictionary:
	for o: Dictionary in orders:
		if String(o["id"]) == id:
			return o
	return {}


func accept_order(id: String) -> bool:
	var o := find_order(id)
	if is_day_over() or o.is_empty() or String(o["status"]) not in ["offered", "failed"]:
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


# --- Налив: одна сессия = один клик по бутыли с указанным объёмом ---
## Открыть налив: списывает время, проверяет запасы, считает «активность» дня.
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
	pour_sessions += 1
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


## Отобрать мл из колбы (используется автодозатором при перезаливе).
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


## Взглянуть на доску рецептов: −3 мин.
func read_board() -> void:
	book_reads += 1
	spend_minutes(_rule("time_cost.board_min", 3.0))


## Заряд автодозатора: UI сам нальёт точно до цели без дрожи.
func use_autodoser() -> bool:
	if autodoser_left <= 0:
		return false
	autodoser_left -= 1
	pour_sessions += 1
	return true


func mix_quality(pid: String) -> float:
	var p: Dictionary = products.get(pid, {})
	if p.is_empty() or flask.is_empty() or _flask_contaminated():
		return 0.0
	var radius := OrderEvaluator.effective_radius(float(p["radius"]), difficulty_shift, _rule("upgrade_shift.radius_mult", 0.85))
	var target := Vector2(float(p["target_ph"]), float(p["target_reactivity"]))
	var spectrum := OrderEvaluator.q1_for(flask.point(reagents), target, radius)
	var fit := 0.0
	for rec: Dictionary in recipes.get(pid, []):
		var steps: Array = rec["steps"]
		if flask.contents.size() != steps.size():
			continue
		var match_score := 1.0
		for step: Dictionary in steps:
			var need := float(step["ml"])
			var actual := flask.amount_of(String(step["reagent"]))
			match_score = minf(match_score, clampf(1.0 - absf(actual - need) / need, 0.0, 1.0))
		fit = maxf(fit, match_score)
	return minf(spectrum, fit)


## Прогон: делегация в DayRunMachine (см. day_run_machine.gd).
func start_run(product_id: String) -> Dictionary:
	return DayRunMachine.start(self, product_id)


func report_run(q2_stage: float) -> Dictionary:
	return DayRunMachine.report(self, q2_stage)


func cancel_run() -> void:
	DayRunMachine.cancel(self)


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
			var paid_before := money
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
			log.append({"text": "%s: %s — качество %d%% (нужно ≥%d)" % [String(o["client"]), String(products.get(pid, {}).get("name", pid)), quality, minq], "kind": "ok" if passed else "fail", "order_id": String(o["id"]), "passed": passed, "quality": quality})
			if passed and quality >= int(_rule("quality.bonus_threshold", 95.0)):
				log.append({"text": "Премия за безупречное качество: +%.0f ₽" % (float(o["reward"]) * float(o["qty"]) * float(_rule("quality.bonus_mult", 0.25))), "kind": "bonus"})
			var res := {"ok": true, "order_id": String(o["id"]), "passed": passed, "quality": quality, "rep_delta": rep_delta, "min_quality": minq, "reward": money - paid_before, "free": false}
			batch = {}
			return res
	log.append({"text": "Свободный прогон (%s, кач. %d%%) — заказ не найден, продукт ушёл в стол." % [pid, quality], "kind": "free", "quality": quality})
	var res2 := {"ok": true, "free": true, "quality": quality}
	batch = {}
	return res2


# --- Конец дня ---
## Сводка: непринятые заказы −5 репутации каждый, открытые — провал −20 (§4.2, §4.5).
func end_day() -> Dictionary:
	return DaySummary.build(self)
