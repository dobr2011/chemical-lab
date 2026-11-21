## Dial — шкала прибора (§4.4): ось режима, зелёное окно допуска, стрелка.
class_name Dial
extends Control

var axis := Vector2(0.0, 150.0)
var win := Vector2(45.0, 70.0)
var arrow := 57.0
var alert := 0.0  # 0..1 — красная рамка тревоги (вне окна)
var unit_label := "°C"


func _ready() -> void:
	custom_minimum_size = Vector2(640, 116)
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
	var mid_y := floorf(size.y * 0.48)
	var track := Rect2(30, mid_y - 12, size.x - 60, 24)
	draw_rect(track, UITheme.ROOM_BG)
	var outline := UITheme.EDGE
	if alert > 0.0:
		outline = outline.lerp(UITheme.DANGER, alert)
	draw_rect(track, outline, false, 2)
	for step in range(1, 60):
		var x := floorf(track.position.x + track.size.x * step / 60.0)
		var height := 12.0 if step % 6 == 0 else 5.0
		draw_line(Vector2(x, mid_y + 9 - height), Vector2(x, mid_y + 9), UITheme.EDGE)

	var font := UITheme.PIXEL_FONT
	var left_label := "%s %s" % [_fmt(axis.x), unit_label]
	var right_label := "%s %s" % [_fmt(axis.y), unit_label]
	var text_y := mid_y + 41
	draw_string(font, Vector2(12, text_y), left_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UITheme.MUTED)
	draw_string(font, Vector2(size.x - 110, text_y), right_label, HORIZONTAL_ALIGNMENT_RIGHT, 98, 21, UITheme.MUTED)
	if win.y > win.x:
		var lx := _to_px(win.x)
		var hx := _to_px(win.y)
		var tolerance := Rect2(lx, mid_y - 20, maxf(4.0, hx - lx), 40)
		draw_rect(tolerance, Color(UITheme.TERMINAL_GREEN, 0.25))
		draw_rect(tolerance, UITheme.TERMINAL_GREEN, false, 2)
		var center := (lx + hx) * 0.5
		draw_string(font, Vector2(center - 40, text_y), "ОКНО", HORIZONTAL_ALIGNMENT_CENTER, 80, 19, UITheme.TERMINAL_GREEN)
	if arrow >= axis.x and arrow <= axis.y:
		var ax := _to_px(arrow)
		var col := UITheme.TERMINAL_GREEN if arrow >= win.x and arrow <= win.y else UITheme.DANGER
		var tip := Vector2(ax, mid_y - 12)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, -24), tip + Vector2(11, -24)]), col)
		draw_line(tip, Vector2(ax, mid_y + 16), col, 3)


func _fmt(v: float) -> String:
	return str(int(round(v)))
