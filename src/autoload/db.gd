## DB (autoload): загрузка и валидация контента из data/*.json (NIGHT_PLAN §6.1).
## Ядро и UI берут данные только отсюда. Новый контент добавляется правкой JSON
## или merge-подгрузкой пользовательской папки (см. docs/EXTENDING.md).
extends Node

const DATA_DIR := "res://data/"
const REQUIRED_FILES := ["reagents.json", "products.json", "recipes.json"]
## Дефолты правил: применяются под правила из JSON (битый rules.json не роняет игру).
const DEFAULT_RULES := {
	"shift": {"start_min": 480.0, "end_min": 1080.0},
	"flask_max_ml": 100.0,
	"pour_ml_per_sec": 12.0,
	"base_jitter_ml": 0.8,
	"time_cost": {"pour_min": 10.0, "drain_min": 15.0, "microreactor_min": 60.0, "autoclave_min": 90.0, "book_min": 5.0, "send_min": 5.0},
	"reputation": {"start": 50.0, "pass_order": 5.0, "fail_order": -20.0, "reject_order": -5.0, "warning_below": 40.0, "upgrade_above": 80.0, "fired_after_warnings": 2.0},
	"quality": {"w1": 0.7, "w2": 0.3},
	"window": {"lo_mult": 0.6, "hi_mult": 0.8},
	"upgrade_shift": {"min_quality_bonus": 5.0, "radius_mult": 0.85},
	"run_seconds": 8.0,
	"fail_rep_floor": 0.0,
}

var reagents: Dictionary = {}
var products: Dictionary = {}
var recipes: Array = []
var recipes_by_product: Dictionary = {}
var days: Dictionary = {}
var workers: Array = []
var flask_levels: Dictionary = {}
var autodoser: Dictionary = {}
var phrases: Dictionary = {}
var book_pages: Array = []
var events_by_day: Dictionary = {}
var tutorial: Dictionary = {}
var rules: Dictionary = DEFAULT_RULES.duplicate(true)
var last_errors: Array = []


func _ready() -> void:
	load_dir(DATA_DIR)


## Загрузить папку JSON. mode="reset" — очистить и загрузить; "merge" —
## долить поверх (новые реагенты/продукты/рецепты из мод-папки).
func load_dir(dir: String = DATA_DIR, mode: String = "reset") -> void:
	if mode == "reset":
		_clear_all()
		last_errors = []
	var known := ["reagents.json", "products.json", "recipes.json", "rules.json", "workers.json", "equipment.json", "phrases.json", "book.json", "events.json", "tutorial.json"]
	for fname: String in known:
		_load_file(dir.path_join(fname), fname, fname in REQUIRED_FILES)
	var files := _list_json(dir)
	for f: String in files:
		if f in known:
			continue
		_load_orders_file(dir.path_join(f), f)
	_reindex_recipes()


func _clear_all() -> void:
	reagents = {}
	products = {}
	recipes = []
	recipes_by_product = {}
	days = {}
	workers = []
	flask_levels = {}
	autodoser = {}
	phrases = {}
	book_pages = []
	events_by_day = {}
	tutorial = {}
	rules = DEFAULT_RULES.duplicate(true)


func _list_json(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		last_errors.append("Папка не найдена: %s" % dir)
		return out
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(f)
	return out


func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	if text.is_empty():
		return null
	return JSON.parse_string(text)


func _load_file(path: String, fname: String, required: bool) -> void:
	var data: Variant = _read_json(path)
	if data == null:
		# Нет файла/пустой/битый JSON: обязательный — ошибка, необязательный — только warning
		# (мод-папки редко несут все файлы, это нормальная ситуация).
		if required:
			var msg := "Не удалось прочитать/распарсить: %s" % path
			last_errors.append(msg)
			push_error(msg)
		else:
			push_warning("Файл пропущен (нет/битый): %s" % path)
		return
	match fname:
		"reagents.json":
			reagents.merge(DBValidate.reagents(data, last_errors))
		"products.json":
			products.merge(DBValidate.products(data, last_errors))
		"recipes.json":
			recipes.append_array(DBValidate.recipes(data, products, reagents, last_errors))
		"rules.json":
			_apply_rules(DBValidateMeta.rules(data, last_errors))
		"workers.json":
			workers = DBValidateMeta.workers(data, last_errors)
		"equipment.json":
			var eq := DBValidateMeta.equipment(data, last_errors)
			flask_levels.merge(eq["flask_levels"])
			if not eq["autodoser"].is_empty():
				autodoser = eq["autodoser"]
		"phrases.json":
			phrases.merge(DBValidateMeta.phrases(data, last_errors))
		"book.json":
			_load_book(data)
		"events.json":
			_index_events(DBValidateMeta.events(data, reagents, last_errors))
		"tutorial.json":
			tutorial = DBValidateMeta.tutorial(data, last_errors)
		_:
			_load_orders_file(path, fname)


## Страницы гайда справочника: [{"title": str, "lines": [str]}], битые пропускаем.
func _load_book(data: Variant) -> void:
	if not (data is Dictionary) or not ((data as Dictionary).get("pages", []) is Array):
		last_errors.append("book.json: нет массива pages")
		return
	for i: int in ((data as Dictionary)["pages"] as Array).size():
		var p: Variant = ((data as Dictionary)["pages"] as Array)[i]
		if not (p is Dictionary):
			continue
		var title := String((p as Dictionary).get("title", ""))
		var lines: Array = []
		var raw_lines: Variant = (p as Dictionary).get("lines", [])
		if raw_lines is Array:
			for l: Variant in raw_lines:
				if l is String and not (l as String).is_empty():
					lines.append(l)
		if title.is_empty() or lines.is_empty():
			last_errors.append("book.json: страница %d без заголовка/строк — пропущена" % i)
			continue
		book_pages.append({"title": title, "lines": lines})


func _load_orders_file(path: String, fname: String) -> void:
	var data: Variant = _read_json(path)
	if data == null:
		last_errors.append("Не удалось прочитать/распарсить: %s" % path)
		return
	var day := DBValidate.orders(data, fname, products, reagents, last_errors)
	if day.is_empty():
		return
	days[int(day["day"])] = day


func _apply_rules(cleaned: Dictionary) -> void:
	# Загруженные правила поверх дефолтов: вложенные ключи добираются из DEFAULT_RULES.
	for key: String in cleaned.keys():
		if rules.has(key) and (rules[key] is Dictionary) and (cleaned[key] is Dictionary):
			for inner: String in (cleaned[key] as Dictionary).keys():
				rules[key][inner] = cleaned[key][inner]
		else:
			rules[key] = cleaned[key]


func _index_events(list: Array) -> void:
	for ev: Dictionary in list:
		var d := int(ev["day"])
		if not events_by_day.has(d):
			events_by_day[d] = []
		events_by_day[d].append(ev)


func _reindex_recipes() -> void:
	recipes_by_product = {}
	for r: Dictionary in recipes:
		var pid := String(r["product_id"])
		if not recipes_by_product.has(pid):
			recipes_by_product[pid] = []
		recipes_by_product[pid].append(r)


## --- Доступ (всегда безопасные дефолты) ---
func get_reagent(id: String) -> Dictionary:
	return reagents.get(id, {})


func get_product(id: String) -> Dictionary:
	return products.get(id, {})


func has_reagent(id: String) -> bool:
	return reagents.has(id)


func day_data(day: int) -> Dictionary:
	return days.get(day, {})


func events_for(day: int) -> Array:
	return events_by_day.get(day, [])


func main_recipe(product_id: String) -> Dictionary:
	for r: Dictionary in recipes_by_product.get(product_id, []):
		if String(r["variant"]) == "main":
			return r
	return {}


func all_recipes(product_id: String) -> Array:
	return recipes_by_product.get(product_id, [])


func worker_by_id(id: int) -> Dictionary:
	for w: Dictionary in workers:
		if int(w["id"]) == id:
			return w
	if not workers.is_empty():
		return workers[workers.size() - 1]
	return {"id": 1, "name": "Лаборант №1", "pour_jitter": 1.0}


func max_worker_id() -> int:
	var mx := 1
	for w: Dictionary in workers:
		mx = maxi(mx, int(w["id"]))
	return mx


func flask_jitter_mult(level: int) -> float:
	return float(flask_levels.get(level, {"jitter_mult": 1.0})["jitter_mult"])


func autodoser_charges() -> int:
	return int(autodoser.get("charges_per_day", 0))


func phrase(pool: String) -> String:
	var arr: Array = phrases.get(pool, ["..."])
	return String(arr[randi() % arr.size()])


## Значение правила (вложенные через точку: "time_cost.pour_min").
func rule(path: String, default: float = 0.0) -> float:
	var parts := path.split(".")
	var node: Variant = rules
	for p: String in parts:
		if (node is Dictionary) and (node as Dictionary).has(p):
			node = (node as Dictionary)[p]
		else:
			return default
	return float(node) if (node is float) or (node is int) else default
