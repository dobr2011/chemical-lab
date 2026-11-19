## OrderEvaluator — чистые формулы качества (NIGHT_PLAN §4.4, §6.4).
## Связь операций: q1 смеси задаёт ширину окна режима реактора.
class_name OrderEvaluator
extends RefCounted


## q1 из точки смеси: 1.0 — в центре цели, 0.0 — за пределами 2R.
static func q1_for(point: Vector2, target: Vector2, radius: float) -> float:
	var r := maxf(0.1, radius)
	var d := point.distance_to(target)
	if not is_finite(d):
		return 0.0
	return clampf(1.0 - d / (2.0 * r), 0.0, 1.0)


## Радиус допуска с учётом «клиенты строже» после апгрейдов.
static func effective_radius(base_radius: float, shift_count: int, radius_mult: float) -> float:
	return base_radius * pow(radius_mult, float(shift_count))


## Минимальное качество заказа с учётом «клиенты строже».
static func effective_min_quality(order_min: int, shift_count: int, bonus: int) -> int:
	return clampi(order_min + bonus * shift_count, 0, 100)


## Окно режима: центр как у базового, ширина = базовая × (lo_mult + hi_mult × q1).
## Возвращает [lo, hi]; пустой массив, если базовое окно не задано.
static func window_for(q1: float, base_window: Array, lo_mult: float, hi_mult: float) -> Array:
	if base_window.size() != 2:
		return []
	var lo := float(base_window[0])
	var hi := float(base_window[1])
	if not (is_finite(lo) and is_finite(hi)) or hi <= lo:
		return []
	var width := (hi - lo) * (maxf(0.0, lo_mult) + maxf(0.0, hi_mult) * clampf(q1, 0.0, 1.0))
	var center := (lo + hi) * 0.5
	return [center - width * 0.5, center + width * 0.5]


## Итоговое качество: round(100 × (w1·q1 + w2·q2)).
static func run_quality(q1: float, q2: float, w1: float, w2: float) -> int:
	var a := clampf(q1, 0.0, 1.0)
	var b := clampf(q2, 0.0, 1.0)
	var v := 100.0 * (w1 * a + w2 * b)
	if not is_finite(v):
		return 0
	return clampi(roundi(v), 0, 100)


## Прошёл ли заказ по допуску.
static func passes(quality: int, min_quality: int) -> bool:
	return quality >= min_quality


## Цепочка сосудов для продукта: обычный -> один; chain -> список из данных.
static func vessel_chain(product: Dictionary) -> Array:
	if String(product.get("vessel", "")) == "chain":
		var chain: Array = product.get("chain", [])
		return chain.duplicate() if not chain.is_empty() else []
	return [String(product.get("vessel", "microreactor"))]


## Базовое окно для сосуда продукта (temp у микрореактора, pressure у автоклава).
static func base_window_for(product: Dictionary, vessel: String) -> Array:
	if vessel == "autoclave":
		return product.get("pressure_window", []) if product.get("pressure_window", []) is Array else []
	if vessel == "microreactor":
		return product.get("temp_window", []) if product.get("temp_window", []) is Array else []
	return []
