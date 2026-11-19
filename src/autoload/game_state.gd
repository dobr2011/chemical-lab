## GameState (autoload): день, репутация, лаборант, апгрейды, остатки реагентов
## между днями (NIGHT_PLAN §4.5–4.6). Собирает DayRunner на смену.
extends Node

var day := 1
var reputation := 50
var worker_id := 1
var warnings := 0                # предупреждений подряд
var equipment_level := 0
var autodoser_unlocked := false
var autodoser_charges_left := 0
var difficulty_shift := 0        # «клиенты строже» за каждый взятый апгрейд
var stocks := {}                 # остатки реагентов между днями (id -> мл)
var pending_upgrade := false
var last_summary: Dictionary = {}
var day_start_snapshot := {"rep": 50, "warnings": 0}
var stats := {"money": 0.0, "orders_done": 0, "orders_failed": 0, "fired_count": 0, "runs_done": 0, "days_played": 0}


## Собрать Runner на текущий день из DB + сохранённого состояния.
func build_runner() -> DayRunner:
	day_start_snapshot = {"rep": reputation, "warnings": warnings}
	var runner := DayRunner.new()
	var day_data := DB.day_data(day)
	var orders: Array = []
	if not day_data.is_empty():
		orders = (day_data["orders"] as Array).duplicate(true)
	var charges := 0
	if autodoser_unlocked:
		charges = autodoser_charges_left
	runner.setup({
		"day": day,
		"orders": orders,
		"stocks": stocks_for_day(),
		"reagents": DB.reagents,
		"products": DB.products,
		"worker": DB.worker_by_id(worker_id),
		"rules": DB.rules,
		"events": DB.events_for(day),
		"flask_level": equipment_level,
		"flask_jitter_mult": DB.flask_jitter_mult(equipment_level),
		"autodoser_charges": charges,
		"difficulty_shift": difficulty_shift,
		"reputation": reputation,
		"warnings": warnings,
	})
	return runner


## Поставка на день: базовый объём + перенос остатков (§4.9 день 2).
func stocks_for_day() -> Dictionary:
	var out := {}
	for id: String in DB.reagents.keys():
		var base := float(DB.reagents[id].get("stock_ml", 0.0))
		out[id] = base + float(stocks.get(id, 0.0))
	return out


## Применить сводку дня: репутация, предупреждение/увольнение, день+1, остатки.
func finish_day(summary: Dictionary) -> void:
	last_summary = summary
	stats["days_played"] = int(stats["days_played"]) + 1
	stats["money"] = float(stats["money"]) + float(summary.get("money", 0.0))
	stats["orders_done"] = int(stats["orders_done"]) + int(summary.get("closed_orders", 0))
	stats["orders_failed"] = int(stats["orders_failed"]) + int(summary.get("failed_orders", 0))
	stocks = (summary.get("leftover", {}) as Dictionary).duplicate(true)
	if bool(summary.get("fired", false)):
		worker_id += 1
		reputation = int(DB.rule("reputation.start", 50.0))
		warnings = 0
		stocks = {}  # новому лаборанту — свежая поставка
		stats["fired_count"] = int(stats["fired_count"]) + 1
	else:
		reputation = int(summary.get("rep_end", reputation))
		if bool(summary.get("warning", false)):
			warnings += 1
		else:
			warnings = 0
		pending_upgrade = bool(summary.get("upgrade_ready", false))
	if autodoser_unlocked:
		autodoser_charges_left = DB.autodoser_charges()
	day += 1
	EventBus.worker_changed.emit(worker_id)


## Взять апгрейд (после дня с репутацией ≥80, §4.6).
func take_upgrade(upgrade_id: String) -> void:
	pending_upgrade = false
	difficulty_shift += 1
	if upgrade_id == "flask2":
		equipment_level = 1
	elif upgrade_id == "autodoser":
		autodoser_unlocked = true
		autodoser_charges_left = DB.autodoser_charges()
	EventBus.upgrade_taken.emit(upgrade_id)


## Отказ от апгрейда (выбор не обязан улучшать).
func skip_upgrade() -> void:
	pending_upgrade = false


## Начать текущий день заново: состояние как на утро того же дня.
func restart_day() -> void:
	reputation = int(day_start_snapshot.get("rep", reputation))
	warnings = int(day_start_snapshot.get("warnings", warnings))
	stocks = {}
	pending_upgrade = false


## Полный рестарт демо (из титульного меню).
func reset_all() -> void:
	day = 1
	reputation = int(DB.rule("reputation.start", 50.0))
	worker_id = 1
	warnings = 0
	equipment_level = 0
	autodoser_unlocked = false
	autodoser_charges_left = 0
	difficulty_shift = 0
	stocks = {}
	pending_upgrade = false
	last_summary = {}
	stats = {"money": 0.0, "orders_done": 0, "orders_failed": 0, "fired_count": 0, "runs_done": 0, "days_played": 0}


func worker_name() -> String:
	return String(DB.worker_by_id(worker_id).get("name", "Лаборант"))
