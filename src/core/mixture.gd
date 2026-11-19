## Mixture — ядро смеси (NIGHT_PLAN §4.3, §6.4). Чистая логика без UI.
## Точка спектра = средневзвешенное по объёму: ph и reactivity реагентов.
class_name Mixture
extends RefCounted

var max_ml: float
var contents: Dictionary = {}  # reagent_id -> мл


func _init(p_max_ml: float = 100.0) -> void:
	max_ml = maxf(1.0, p_max_ml)


## Добавить реагент. false — если лимит колбы или некорректные значения.
func add(reagent_id: String, ml: float) -> bool:
	if reagent_id.is_empty():
		return false
	if not is_finite(ml) or ml <= 0.0:
		return false
	if total_ml() + ml > max_ml + 0.0001:
		return false
	contents[reagent_id] = float(contents.get(reagent_id, 0.0)) + ml
	return true


## Сколько можно долить ещё (для UI).
func free_ml() -> float:
	return maxf(0.0, max_ml - total_ml())


## Порция, которую реально можно принять (мин запроса и остатка).
func clip_ml(requested: float) -> float:
	if not is_finite(requested) or requested <= 0.0:
		return 0.0
	return minf(requested, free_ml())


func total_ml() -> float:
	var t := 0.0
	for v: float in contents.values():
		t += v
	return t


func is_empty() -> bool:
	return contents.is_empty()


func has_reagent(reagent_id: String) -> bool:
	return contents.has(reagent_id) and float(contents[reagent_id]) > 0.0


func amount_of(reagent_id: String) -> float:
	return float(contents.get(reagent_id, 0.0))


func clear() -> void:
	contents = {}


## Точка на карте спектра: (ph, reactivity) как средневзвешенное по объёму.
## reagents — словарь id -> {ph: float, reactivity: float}.
func point(reagents: Dictionary) -> Vector2:
	var total := total_ml()
	if total <= 0.0001:
		return Vector2.ZERO
	var sum_ph := 0.0
	var sum_re := 0.0
	for id: String in contents.keys():
		var reagent: Dictionary = reagents.get(id, {})
		if reagent.is_empty():
			continue
		var ml := float(contents[id])
		sum_ph += float(reagent.get("ph", 7.0)) * ml
		sum_re += float(reagent.get("reactivity", 0.0)) * ml
	var ph := sum_ph / total
	var re := sum_re / total
	if not (is_finite(ph) and is_finite(re)):
		return Vector2.ZERO
	return Vector2(ph, re)


## Цвет смеси = смешение цветов реагентов по долям объёма.
func color(reagents: Dictionary) -> Color:
	var total := total_ml()
	if total <= 0.0001:
		return Color(0, 0, 0, 0)
	var r := 0.0
	var g := 0.0
	var b := 0.0
	for id: String in contents.keys():
		var reagent: Dictionary = reagents.get(id, {})
		if reagent.is_empty():
			continue
		var hex := String(reagent.get("color", "#ffffff"))
		var c := Color.html(hex) if Color.html_is_valid(hex) else Color.WHITE
		var w := float(contents[id]) / total
		r += c.r * w
		g += c.g * w
		b += c.b * w
	return Color(r, g, b, 1.0)


## Доля реагента в объёме (0..1), для UI.
func share(reagent_id: String) -> float:
	var total := total_ml()
	if total <= 0.0:
		return 0.0
	return amount_of(reagent_id) / total


## Копия содержимого (для сохранения остатков/логов).
func snapshot() -> Dictionary:
	var out := {}
	for id: String in contents.keys():
		out[id] = float(contents[id])
	return out


## Восстановить из снимка (соблюдая max_ml).
func restore(snap: Dictionary) -> void:
	clear()
	for id: String in snap.keys():
		add(id, float(snap[id]))
