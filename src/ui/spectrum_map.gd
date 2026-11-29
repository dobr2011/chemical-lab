## SpectrumMap — карта спектра (§4.3): ось X — pH (0..14), ось Y — реактивность
## (−100..+100). Цель с радиусом допуска, точка смеси и тропинка-след.
class_name SpectrumMap
extends Control

const PH_RANGE := Vector2(0.0, 14.0)
const RE_RANGE := Vector2(-100.0, 100.0)

var target := Vector2(7.0, 0.0)
var radius := 1.5
var point := Vector2(0.0, 0.0)
var trail: PackedVector2Array = PackedVector2Array()
var show_target := true
var show_point := true
var target_ring_pulse := 0.0  # 1.0 — пульс при попадании в допуск
var _reagents: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(260, 220)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false


func set_target(p_target: Vector2, p_radius: float) -> void:
	target = p_target
	radius = maxf(0.05, p_radius)
	queue_redraw()


func set_point(p_point: Vector2) -> void:
	point = p_point
	queue_redraw()


func set_trail(points: Array) -> void:
	trail.clear()
	for p: Variant in points:
		if p is Vector2:
			trail.append(p)
	queue_redraw()


func set_reagents(reagents: Dictionary) -> void:
	_reagents = reagents
	queue_redraw()


func pulse() -> void:
	target_ring_pulse = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if target_ring_pulse > 0.0:
		target_ring_pulse = maxf(0.0, target_ring_pulse - delta * 2.0)
		queue_redraw()


func to_local_coords(p: Vector2) -> Vector2:
	var w := size
	if w.x <= 1.0:
		w = custom_minimum_size
	var x := (p.x - PH_RANGE.x) / (PH_RANGE.y - PH_RANGE.x) * w.x
	var y := (RE_RANGE.y - p.y) / (RE_RANGE.y - RE_RANGE.x) * w.y
	return Vector2(x, y)


func _draw() -> void:
	var w := size
	if w.x <= 1.0:
		w = custom_minimum_size
	# Фон
	draw_rect(Rect2(Vector2.ZERO, w), Color(0.02, 0.03, 0.05))
	# Оси: вертикаль pH=7 (нейтраль), горизонталь reactivity=0
	var mid_x := to_local_coords(Vector2(7.0, 0.0)).x
	var mid_y := to_local_coords(Vector2(7.0, 0.0)).y
	draw_line(Vector2(mid_x, 0), Vector2(mid_x, w.y), Color(0.35, 0.4, 0.45), 1.0)
	draw_line(Vector2(0, mid_y), Vector2(w.x, mid_y), Color(0.35, 0.4, 0.45), 1.0)
	# Подписи осей
	var font := UITheme.PIXEL_FONT
	draw_string(font, Vector2(6, 14), "реактивность +100", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.55, 0.6))
	draw_string(font, Vector2(6, w.y - 6), "−100", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.55, 0.6))
	draw_string(font, Vector2(w.x - 30, mid_y - 6), "pH→", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.55, 0.6))
	for reagent: Dictionary in _reagents.values():
		var coords := to_local_coords(Vector2(float(reagent.get("ph", 7.0)), float(reagent.get("reactivity", 0.0))))
		draw_rect(Rect2(coords.round() - Vector2(2, 2), Vector2(4, 4)), UITheme.reagent_color(reagent))
	# Тропинка точки смеси
	if trail.size() >= 2:
		var pts := PackedVector2Array()
		for p: Vector2 in trail:
			pts.append(to_local_coords(p))
		draw_polyline(pts, Color(UITheme.ACCENT, 0.7), 2.0, true)
	# Цель: эллипс допуска (оси карты в разных масштабах — pH 0..14, реактивность ±100)
	if show_target:
		var center := to_local_coords(target)
		var rx := radius / (PH_RANGE.y - PH_RANGE.x) * w.x
		var ry := radius / (RE_RANGE.y - RE_RANGE.x) * w.y
		var col := UITheme.ACCENT if target_ring_pulse <= 0.0 else Color(UITheme.TERMINAL_GREEN, 0.5 + 0.5 * (1.0 - target_ring_pulse))
		draw_set_transform(center, 0.0, Vector2(1.0, maxf(ry, 2.5) / rx))
		draw_arc(Vector2.ZERO, rx, 0, TAU, 40, col, 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(center, 3.0, col)
	# Точка смеси
	if show_point:
		var pp := to_local_coords(point)
		draw_circle(pp, 5.0, UITheme.TERMINAL_GREEN)
		draw_circle(pp, 2.0, Color.WHITE)
