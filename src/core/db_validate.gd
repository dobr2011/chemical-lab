## Валидатор контента (NIGHT_PLAN §6.1, средний уровень НТО).
## Чистые статические функции: парсят entry, пишут ошибки в errors (Array[String]),
## возвращают очищенные данные. Битые элементы пропускаются без падения.
class_name DBValidate
extends RefCounted


static func _fail(errors: Array, msg: String) -> void:
	errors.append(msg)


static func _is_num(v: Variant) -> bool:
	return v is float or v is int


## Числовое поле с типом и диапазоном. Возвращает default, если поле битое.
static func num_field(obj: Dictionary, key: String, lo: float, hi: float, where: String, errors: Array, required: bool = true, default: float = 0.0) -> float:
	if not obj.has(key):
		if required:
			_fail(errors, "%s: нет поля '%s'" % [where, key])
		return default
	var v: Variant = obj[key]
	if not _is_num(v):
		_fail(errors, "%s: поле '%s' не число (%s)" % [where, key, str(v)])
		return default
	var f := float(v)
	if not is_finite(f) or f < lo or f > hi:
		_fail(errors, "%s: поле '%s' вне диапазона [%s..%s]" % [where, key, str(lo), str(hi)])
		return default
	return f


static func str_field(obj: Dictionary, key: String, where: String, errors: Array, required: bool = true) -> String:
	if not obj.has(key) or not (obj[key] is String) or (required and String(obj[key]).is_empty()):
		_fail(errors, "%s: поле '%s' должно быть непустой строкой" % [where, key])
		return ""
	return String(obj[key])


## --- Реагенты: массив -> словарь по id ---
static func reagents(arr: Variant, errors: Array) -> Dictionary:
	var out := {}
	if not (arr is Array):
		_fail(errors, "reagents.json: корень не массив")
		return out
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary):
			_fail(errors, "reagents[%d]: не объект" % i)
			continue
		var where := "reagents[%d]" % i
		var id := str_field(e, "id", where, errors)
		if id.is_empty() or out.has(id):
			if out.has(id):
				_fail(errors, "%s: дубликат id '%s'" % [where, id])
			continue
		var cleaned := {
			"id": id,
			"name": str_field(e, "name", where, errors),
			"color": str_field(e, "color", where, errors),
			"ph": num_field(e, "ph", 0.0, 14.0, where, errors),
			"reactivity": num_field(e, "reactivity", -100.0, 100.0, where, errors),
			"stock_ml": int(num_field(e, "stock_ml", 0.0, 1000.0, where, errors)),
			"desc": str_field(e, "desc", where, errors, false),
		}
		if not cleaned["color"].is_empty() and Color.html_is_valid(cleaned["color"]) == false:
			_fail(errors, "%s: цвет '%s' не распознан" % [where, cleaned["color"]])
			cleaned["color"] = "#ffffff"
		out[id] = cleaned
	return out


## --- Продукты: массив -> словарь по id ---
static func products(arr: Variant, errors: Array) -> Dictionary:
	var out := {}
	if not (arr is Array):
		_fail(errors, "products.json: корень не массив")
		return out
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary):
			_fail(errors, "products[%d]: не объект" % i)
			continue
		var where := "products[%d]" % i
		var id := str_field(e, "id", where, errors)
		if id.is_empty() or out.has(id):
			if out.has(id):
				_fail(errors, "%s: дубликат id '%s'" % [where, id])
			continue
		var vessel := str_field(e, "vessel", where, errors)
		if not ["microreactor", "autoclave", "chain"].has(vessel):
			_fail(errors, "%s: неизвестный сосуд '%s'" % [where, vessel])
			continue
		var chain: Array = []
		if e.has("chain") and (e["chain"] is Array):
			for s: Variant in e["chain"]:
				if (s is String) and ["microreactor", "autoclave"].has(s):
					chain.append(s)
		if vessel == "chain" and chain.is_empty():
			_fail(errors, "%s: vessel=chain без непустого chain" % where)
			continue
		var temp_w := window_field(e, "temp_window", where, errors)
		var press_w := window_field(e, "pressure_window", where, errors)
		if vessel == "microreactor" and temp_w.is_empty():
			_fail(errors, "%s: микрореактор без temp_window" % where)
			continue
		if vessel == "autoclave" and press_w.is_empty():
			_fail(errors, "%s: автоклав без pressure_window" % where)
			continue
		if vessel == "chain" and (temp_w.is_empty() or press_w.is_empty()):
			_fail(errors, "%s: цепочке нужны оба окна" % where)
			continue
		out[id] = {
			"id": id,
			"name": str_field(e, "name", where, errors),
			"vessel": vessel,
			"chain": chain,
			"target_ph": num_field(e, "target_ph", 0.0, 14.0, where, errors),
			"target_reactivity": num_field(e, "target_reactivity", -100.0, 100.0, where, errors),
			"radius": num_field(e, "radius", 0.1, 10.0, where, errors, true, 1.0),
			"min_quality": int(num_field(e, "min_quality", 0.0, 100.0, where, errors, true, 60)),
			"temp_window": temp_w,
			"pressure_window": press_w,
			"client_hint": str_field(e, "client_hint", where, errors, false),
		}
	return out


## Окно [lo, hi] или пустой массив при null/битом.
static func window_field(obj: Dictionary, key: String, where: String, errors: Array) -> Array:
	if not obj.has(key) or obj[key] == null:
		return []
	var v: Variant = obj[key]
	if not (v is Array) or v.size() != 2 or not _is_num(v[0]) or not _is_num(v[1]):
		_fail(errors, "%s: поле '%s' должно быть [lo, hi]" % [where, key])
		return []
	var lo := float(v[0])
	var hi := float(v[1])
	if not is_finite(lo) or not is_finite(hi) or hi <= lo:
		_fail(errors, "%s: окно '%s' пустое или перевёрнуто" % [where, key])
		return []
	return [lo, hi]


## --- Рецепты: массив -> массив очищенных (привязка к продуктам/реагентам) ---
static func recipes(arr: Variant, products: Dictionary, reagents: Dictionary, errors: Array) -> Array:
	var out: Array = []
	if not (arr is Array):
		_fail(errors, "recipes.json: корень не массив")
		return out
	var main_seen := {}
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary):
			_fail(errors, "recipes[%d]: не объект" % i)
			continue
		var where := "recipes[%d]" % i
		var pid := str_field(e, "product_id", where, errors)
		if pid.is_empty() or not products.has(pid):
			_fail(errors, "%s: неизвестный продукт '%s'" % [where, pid])
			continue
		var variant := "main"
		if e.has("variant"):
			if not (e["variant"] is String) or not ["main", "alt"].has(e["variant"]):
				_fail(errors, "%s: variant должен быть 'main' или 'alt'" % where)
				continue
			variant = e["variant"]
		if variant == "main" and main_seen.has(pid):
			_fail(errors, "%s: у продукта '%s' уже есть основной рецепт" % [where, pid])
			continue
		var steps: Array = []
		if not (e.has("steps") and (e["steps"] is Array) and not (e["steps"] as Array).is_empty()):
			_fail(errors, "%s: steps должен быть непустым массивом" % where)
			continue
		var total := 0.0
		var ok := true
		for si: int in (e["steps"] as Array).size():
			var st: Variant = (e["steps"] as Array)[si]
			if not (st is Dictionary):
				_fail(errors, "%s: step[%d] не объект" % [where, si])
				ok = false
				break
			var rid := str_field(st, "reagent", "%s.step[%d]" % [where, si], errors)
			var ml := num_field(st, "ml", 0.1, 100.0, "%s.step[%d]" % [where, si], errors)
			if rid.is_empty() or not reagents.has(rid):
				_fail(errors, "%s.step[%d]: неизвестный реагент '%s'" % [where, si, rid])
				ok = false
				break
			total += ml
			steps.append({"reagent": rid, "ml": ml})
		if not ok:
			continue
		if total > 100.0 + 0.001:
			_fail(errors, "%s: рецепт %.1f мл — не влезает в колбу" % [where, total])
			continue
		main_seen[pid] = true
		out.append({
			"product_id": pid,
			"variant": variant,
			"steps": steps,
			"total_ml": total,
			"mark_note": str_field(e, "mark_note", where, errors, false),
		})
	return out


## --- День заказов: {"day":..,"orders":[..]} -> словарь дня ---
static func orders(obj: Variant, fname: String, products: Dictionary, reagents: Dictionary, errors: Array) -> Dictionary:
	if not (obj is Dictionary):
		_fail(errors, "%s: корень не объект" % fname)
		return {}
	var day := int(num_field(obj, "day", 1.0, 99.0, fname, errors))
	var out := {"day": day, "orders": []}
	if not (obj.has("orders") and (obj["orders"] is Array)):
		_fail(errors, "%s: нет массива orders" % fname)
		return out
	for i: int in (obj["orders"] as Array).size():
		var e: Variant = (obj["orders"] as Array)[i]
		if not (e is Dictionary):
			_fail(errors, "%s.orders[%d]: не объект" % [fname, i])
			continue
		var where := "%s.orders[%d]" % [fname, i]
		var id := str_field(e, "id", where, errors)
		if id.is_empty():
			continue
		var pid := str_field(e, "product_id", where, errors)
		if not products.has(pid):
			_fail(errors, "%s: неизвестный продукт '%s'" % [where, pid])
			continue
		var forbid := ""
		if e.has("forbid_reagent"):
			forbid = str_field(e, "forbid_reagent", where, errors)
			if not forbid.is_empty() and not reagents.has(forbid):
				_fail(errors, "%s: forbid_reagent '%s' неизвестен" % [where, forbid])
				forbid = ""
		out["orders"].append({
			"id": id,
			"client": str_field(e, "client", where, errors),
			"product_id": pid,
			"qty": int(num_field(e, "qty", 1.0, 99.0, where, errors, true, 1.0)),
			"min_quality": int(num_field(e, "min_quality", 0.0, 100.0, where, errors, true, 60.0)),
			"reward": num_field(e, "reward", 0.0, 100000.0, where, errors, true, 100.0),
			"forbid_reagent": forbid,
			"status": "offered",
			"quality": 0,
		})
	return out


static func workers(arr: Variant, errors: Array) -> Array:
	var out: Array = []
	if not (arr is Array):
		_fail(errors, "workers.json: корень не массив")
		return out
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary):
			continue
		var where := "workers[%d]" % i
		var id := int(num_field(e, "id", 1.0, 999.0, where, errors))
		var name := str_field(e, "name", where, errors)
		var jitter := num_field(e, "pour_jitter", 0.1, 5.0, where, errors, true, 1.0)
		if name.is_empty():
			continue
		out.append({"id": id, "name": name, "pour_jitter": jitter})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	return out


## --- Оборудование: уровни колбы + автодозатор ---
static func equipment(arr: Variant, errors: Array) -> Dictionary:
	var out := {"flask_levels": {}, "autodoser": {}}
	if not (arr is Array):
		_fail(errors, "equipment.json: корень не массив")
		return out
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary) or not e.has("kind"):
			_fail(errors, "equipment[%d]: нет kind" % i)
			continue
		var where := "equipment[%d]" % i
		var kind := String(e["kind"])
		if kind == "flask_level":
			var level := int(num_field(e, "level", 0.0, 9.0, where, errors))
			var name := str_field(e, "name", where, errors)
			if name.is_empty():
				continue
			out["flask_levels"][level] = {
				"level": level,
				"name": name,
				"jitter_mult": num_field(e, "jitter_mult", 0.05, 2.0, where, errors, true, 1.0),
			}
		elif kind == "autodoser":
			var name2 := str_field(e, "name", where, errors)
			if name2.is_empty():
				continue
			out["autodoser"] = {
				"id": "autodoser",
				"name": name2,
				"charges_per_day": int(num_field(e, "charges_per_day", 0.0, 9.0, where, errors, true, 1.0)),
				"desc": str_field(e, "desc", where, errors, false),
			}
		else:
			_fail(errors, "%s: неизвестный kind '%s'" % [where, kind])
	return out


static func phrases(obj: Variant, errors: Array) -> Dictionary:
	var out := {}
	if not (obj is Dictionary):
		_fail(errors, "phrases.json: корень не объект")
		return out
	for key: Variant in ["ok", "fail", "fired"]:
		if not (obj.has(key) and (obj[key] is Array) and not (obj[key] as Array).is_empty()):
			_fail(errors, "phrases.json: нет непустого пула '%s'" % key)
			out[key] = ["..."]
			continue
		var pool: Array = []
		for s: Variant in obj[key]:
			if s is String and not (s as String).is_empty():
				pool.append(s)
		out[key] = pool if not pool.is_empty() else ["..."]
	for key2: Variant in obj.keys():
		if not out.has(key2):
			out[key2] = obj[key2]
	return out


static func events(arr: Variant, reagents: Dictionary, errors: Array) -> Array:
	var out: Array = []
	if not (arr is Array):
		_fail(errors, "events.json: корень не массив")
		return out
	for i: int in arr.size():
		var e: Variant = arr[i]
		if not (e is Dictionary):
			continue
		var where := "events[%d]" % i
		var day := int(num_field(e, "day", 1.0, 99.0, where, errors))
		var type := str_field(e, "type", where, errors)
		if type.is_empty():
			continue
		var ev := {"day": day, "type": type, "text": str_field(e, "text", where, errors, false)}
		if type == "contaminated":
			var rid := str_field(e, "reagent", where, errors)
			if rid.is_empty() or not reagents.has(rid):
				_fail(errors, "%s: contaminated с неизвестным реагентом '%s'" % [where, rid])
				continue
			ev["reagent"] = rid
		out.append(ev)
	return out


static func tutorial(obj: Variant, errors: Array) -> Dictionary:
	if not (obj is Dictionary):
		_fail(errors, "tutorial.json: корень не объект")
		return {}
	var out := {"day": int(num_field(obj, "day", 1.0, 99.0, "tutorial.json", errors, false, 1.0)), "steps": []}
	if not (obj.has("steps") and (obj["steps"] is Array)):
		_fail(errors, "tutorial.json: нет steps")
		return out
	for i: int in (obj["steps"] as Array).size():
		var e: Variant = (obj["steps"] as Array)[i]
		if not (e is Dictionary):
			continue
		var where := "tutorial.step[%d]" % i
		var id := str_field(e, "id", where, errors)
		var text := str_field(e, "text", where, errors)
		if id.is_empty() or text.is_empty():
			continue
		out["steps"].append({
			"id": id,
			"focus": str_field(e, "focus", where, errors, false),
			"until": str_field(e, "until", where, errors, false),
			"text": text,
		})
	return out


## Правила: известные ключи копируем, отсутствующие добьёт DEFAULT_RULES в DB.
static func rules(obj: Variant, errors: Array) -> Dictionary:
	if not (obj is Dictionary):
		_fail(errors, "rules.json: корень не объект")
		return {}
	var out := {}
	for key: Variant in obj.keys():
		var v: Variant = obj[key]
		if v is Dictionary:
			var inner := {}
			for k2: Variant in (v as Dictionary).keys():
				var v2: Variant = (v as Dictionary)[k2]
				if _is_num(v2) or (v2 is String):
					inner[String(k2)] = v2
				else:
					_fail(errors, "rules.%s.%s: не число/строка" % [key, k2])
			out[String(key)] = inner
		elif v is Array:
			# Массивы строк (например, clients) — сохраняем как есть, но проверяем элементы
			var arr: Array = []
			for item: Variant in v:
				if item is String and not (item as String).is_empty():
					arr.append(item)
				else:
					_fail(errors, "rules.%s: элемент массива не строка" % key)
			out[String(key)] = arr
		elif _is_num(v) or (v is String):
			out[String(key)] = v
		else:
			_fail(errors, "rules.%s: не число/строка/объект/массив" % key)
	return out
