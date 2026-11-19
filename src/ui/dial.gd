## Dial — шкала прибора (§4.4): ось режима, зелёное окно допуска, стрелка.
class_name Dial
extends Control

var axis := Vector2(0.0, 150.0)
var win := Vector2(45.0, 70.0)
var arrow := 57.0
var alert := 0.0  # 0..1 — красная рамка тревоги (вне окна)
var unit_label := "°C"


func _ready() -> void:
	custom_minimum_size = Vector2(640, 90)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_axis(p_axis: Vector2, p_unit: String) -> void:
	axis = p_axis
	unit_label = p_unit
	queue_redraw()


func set_window(p_win: Vector2) -> void:
	win = p_win
	queue_redraw()


func set_arrow(p_arrow: float) -> void:
	arrow = p_arrow
	queue_redraw()


func set_alert(p_alert: float) -> void:
	alert = clampf(p_alert, 0.0, 1.0)
	queue_redraw()


func _to_px(v: float) -> float:
	var t := (v - axis.x) / maxf(0.001, axis.y - axis.x)
	return 30.0 + t * (size.x - 60.0)


func _draw() -> void:
	var mid_y := size.y * 0.55
	# ось
	draw_line(Vector2(30, mid_y), Vector2(size.x - 30, mid_y), Color(0.5, 0.55, 0.6), 2.0)
	# окно (зелёная зона)
	var lx := _to_px(win.x)
	var hx := _to_px(win.y)
	draw_rect(Rect2(lx, mid_y - 18, maxf(4.0, hx - lx), 36), Color(UITheme.TERMINAL_GREEN, 0.28), true)
	draw_line(Vector2(lx, mid_y - 20), Vector2(lx, mid_y + 20), UITheme.TERMINAL_GREEN, 2.0)
	draw_line(Vector2(hx, mid_y - 20), Vector2(hx, mid_y + 20), UITheme.TERMINAL_GREEN, 2.0)
	# стрелка
	var ax := _to_px(arrow)
	var col := UITheme.TERMINAL_GREEN if (arrow >= win.x and arrow <= win.y) else UITheme.DANGER
	var tri := PackedVector2Array([Vector2(ax, mid_y - 30), Vector2(ax - 9, mid_y - 46), Vector2(ax + 9, mid_y - 46)])
	draw_colored_polygon(tri, col)
	draw_line(Vector2(ax, mid_y - 30), Vector2(ax, mid_y + 24), col, 2.0)
	# подписи концов оси
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(30, size.y - 6), "%s %s" % [_fmt(axis.x), unit_label], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.6, 0.65))
	draw_string(font, Vector2(size.x - 110, size.y - 6), "%s %s" % [_fmt(axis.y), unit_label], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.6, 0.65))
	draw_string(font, Vector2((lx + hx) * 0.5 - 40, mid_y + 40), "окно", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UITheme.TERMINAL_GREEN, 0.9))
	# тревога
	if alert > 0.0:
		draw_rect(Rect2(Vector2(20, 8), Vector2(size.x - 40, size.y - 12)), Color(UITheme.DANGER, 0.5 * alert), false, 3.0)


func _fmt(v: float) -> String:
	return str(int(round(v)))
