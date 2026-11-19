## DBValidateMeta — валидация «мета»-контента: лаборанты, оборудование, фразы,
## события, туториал, правила. Чистые статические функции (NIGHT_PLAN §6.1).
class_name DBValidateMeta
extends RefCounted


static func _fail(errors: Array, msg: String) -> void:
	errors.append(msg)


static func _is_num(v: Variant) -> bool:
	return v is float or v is int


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
		var id := int(DBValidate.num_field(e, "id", 1.0, 999.0, where, errors))
		var name := DBValidate.str_field(e, "name", where, errors)
		var jitter := DBValidate.num_field(e, "pour_jitter", 0.1, 5.0, where, errors, true, 1.0)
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
			var level := int(DBValidate.num_field(e, "level", 0.0, 9.0, where, errors))
			var name := DBValidate.str_field(e, "name", where, errors)
			if name.is_empty():
				continue
			out["flask_levels"][level] = {
				"level": level,
				"name": name,
				"jitter_mult": DBValidate.num_field(e, "jitter_mult", 0.05, 2.0, where, errors, true, 1.0),
			}
		elif kind == "autodoser":
			var name2 := DBValidate.str_field(e, "name", where, errors)
			if name2.is_empty():
				continue
			out["autodoser"] = {
				"id": "autodoser",
				"name": name2,
				"charges_per_day": int(DBValidate.num_field(e, "charges_per_day", 0.0, 9.0, where, errors, true, 1.0)),
				"desc": DBValidate.str_field(e, "desc", where, errors, false),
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
		var day := int(DBValidate.num_field(e, "day", 1.0, 99.0, where, errors))
		var type := DBValidate.str_field(e, "type", where, errors)
		if type.is_empty():
			continue
		var ev := {"day": day, "type": type, "text": DBValidate.str_field(e, "text", where, errors, false)}
		if type == "contaminated":
			var rid := DBValidate.str_field(e, "reagent", where, errors)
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
	var out := {"day": int(DBValidate.num_field(obj, "day", 1.0, 99.0, "tutorial.json", errors, false, 1.0)), "steps": []}
	if not (obj.has("steps") and (obj["steps"] is Array)):
		_fail(errors, "tutorial.json: нет steps")
		return out
	for i: int in (obj["steps"] as Array).size():
		var e: Variant = (obj["steps"] as Array)[i]
		if not (e is Dictionary):
			continue
		var where := "tutorial.step[%d]" % i
		var id := DBValidate.str_field(e, "id", where, errors)
		var text := DBValidate.str_field(e, "text", where, errors)
		if id.is_empty() or text.is_empty():
			continue
		out["steps"].append({
			"id": id,
			"focus": DBValidate.str_field(e, "focus", where, errors, false),
			"until": DBValidate.str_field(e, "until", where, errors, false),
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
			# Массивы строк (например, clients) — сохраняем с проверкой элементов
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
