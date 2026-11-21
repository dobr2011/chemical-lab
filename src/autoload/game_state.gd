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
var endless := false
var stats := {"money": 0.0, "orders_done": 0, "orders_failed": 0, "fired_count": 0, "runs_done": 0, "days_played": 0}

const SAVE_PATH := "user://save.cfg"


## Собрать Runner на текущий день из DB + сохранённого состояния.
## В «бессрочной практике» (дни после данных) заказы генерирует OrderGen.
func build_runner() -> DayRunner:
	day_start_snapshot = {"rep": reputation, "warnings": warnings}
	var runner := DayRunner.new()
	var day_data := DB.day_data(day)
	var orders: Array = []
	if not day_data.is_empty():
		orders = (day_data["orders"] as Array).duplicate(true)
	elif endless:
		orders = OrderGen.generate(day, DB.products, DB.reagents, DB.recipes_by_product,
			DB.rules.get("clients", []), DB.rules, difficulty_shift,
			int(DB.rule("upgrade_shift.min_quality_bonus", 5.0)))
	var charges := 0
	if autodoser_unlocked:
		charges = autodoser_charges_left
	runner.setup({
		"day": day,
		"orders": orders,
		"stocks": stocks_for_day(),
		"reagents": DB.reagents,
		"products": DB.products,
		"recipes": DB.recipes_by_product,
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
		pending_upgrade = bool(summary.get("upgrade_ready", false)) and (equipment_level == 0 or not autodoser_unlocked)
	if autodoser_unlocked:
		autodoser_charges_left = DB.autodoser_charges()
	day += 1
	EventBus.worker_changed.emit(worker_id)
	save()


func campaign_finished() -> bool:
	return not endless and day >= int(DB.rule("endless.first_day", 6.0))


func start_endless() -> void:
	endless = true
	day = maxi(day, int(DB.rule("endless.first_day", 6.0)))
	pending_upgrade = false
	save()


## Взять апгрейд (после дня с репутацией ≥80, §4.6).
func take_upgrade(upgrade_id: String) -> void:
	if not pending_upgrade:
		return
	if upgrade_id == "flask2" and equipment_level == 0:
		equipment_level = 1
	elif upgrade_id == "autodoser" and not autodoser_unlocked:
		autodoser_unlocked = true
		autodoser_charges_left = DB.autodoser_charges()
	else:
		return
	pending_upgrade = false
	difficulty_shift += 1
	save()
	EventBus.upgrade_taken.emit(upgrade_id)


## Отказ от апгрейда (выбор не обязан улучшать).
func skip_upgrade() -> void:
	pending_upgrade = false
	save()


## Начать текущий день заново: состояние как на утро того же дня.
func restart_day() -> void:
	reputation = int(day_start_snapshot.get("rep", reputation))
	warnings = int(day_start_snapshot.get("warnings", warnings))
	pending_upgrade = false


## Полный рестарт демо (из титульного меню) — удаляет автосейв.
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
	endless = false
	stats = {"money": 0.0, "orders_done": 0, "orders_failed": 0, "fired_count": 0, "runs_done": 0, "days_played": 0}
	delete_save()


# --- Автосейв между днями (user://save.cfg) ---
func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state", "day", day)
	cfg.set_value("state", "reputation", reputation)
	cfg.set_value("state", "worker_id", worker_id)
	cfg.set_value("state", "warnings", warnings)
	cfg.set_value("state", "equipment_level", equipment_level)
	cfg.set_value("state", "autodoser_unlocked", autodoser_unlocked)
	cfg.set_value("state", "autodoser_charges_left", autodoser_charges_left)
	cfg.set_value("state", "difficulty_shift", difficulty_shift)
	cfg.set_value("state", "endless", endless)
	cfg.set_value("state", "pending_upgrade", pending_upgrade)
	cfg.set_value("state", "stocks", stocks)
	cfg.set_value("state", "stats", stats)
	cfg.save(SAVE_PATH)


func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	day = int(cfg.get_value("state", "day", 1))
	reputation = int(cfg.get_value("state", "reputation", 50))
	worker_id = int(cfg.get_value("state", "worker_id", 1))
	warnings = int(cfg.get_value("state", "warnings", 0))
	equipment_level = int(cfg.get_value("state", "equipment_level", 0))
	autodoser_unlocked = bool(cfg.get_value("state", "autodoser_unlocked", false))
	autodoser_charges_left = int(cfg.get_value("state", "autodoser_charges_left", 0))
	difficulty_shift = int(cfg.get_value("state", "difficulty_shift", 0))
	endless = bool(cfg.get_value("state", "endless", false))
	pending_upgrade = bool(cfg.get_value("state", "pending_upgrade", false))
	var loaded_stocks: Variant = cfg.get_value("state", "stocks", {})
	if loaded_stocks is Dictionary:
		stocks = (loaded_stocks as Dictionary).duplicate(true)
	var loaded_stats: Variant = cfg.get_value("state", "stats", {})
	if loaded_stats is Dictionary:
		stats.merge(loaded_stats, true)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


func worker_name() -> String:
	return String(DB.worker_by_id(worker_id).get("name", "Лаборант"))
