## FlaskView — визуал колбы: стекло-полигон + жидкость (уровень по мл,
## цвет = смесь по долям) + счётчик (§4.3, §7.2).
class_name FlaskView
extends Control

var level := 0.0          # 0..1 доля от максимума
var liquid := Color(0, 0, 0, 0)
var counter_text := ""
var _label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(220, 280)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_label.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = -26
	add_child(_label)


func set_liquid(p_level: float, p_color: Color) -> void:
	level = clampf(p_level, 0.0, 1.0)
	liquid = p_color
	_label.text = counter_text
	queue_redraw()


func set_counter(text: String) -> void:
	counter_text = text
	_label.text = text


func _draw() -> void:
	var w := size
	var cx := w.x * 0.5
	var top_y := 20.0
	var bottom_y := w.y - 40.0
	var glass := Color(0.72, 0.86, 0.92, 0.20)
	var glass_edge := Color(0.62, 0.78, 0.85, 0.65)
	# Колба: горло + конус + тело (как в комнате)
	var body := PackedVector2Array([
		Vector2(cx - 22, top_y), Vector2(cx + 22, top_y), Vector2(cx + 22, top_y + 38),
		Vector2(cx + 62, bottom_y - 22), Vector2(cx + 62, bottom_y), Vector2(cx - 62, bottom_y),
		Vector2(cx - 62, bottom_y - 22), Vector2(cx - 22, top_y + 38),
	])
	draw_colored_polygon(body, glass)
	var closed := body.duplicate()
	closed.append(body[0])
	draw_polyline(closed, glass_edge, 2.0, true)
	# Жидкость: обрезка по уровню от дна
	if level > 0.005:
		var y_level := bottom_y - (bottom_y - top_y - 38.0) * level * 0.85
		var fill := PackedVector2Array()
		for i: int in body.size():
			if body[i].y >= y_level:
				fill.append(body[i])
		# боковые точки уровня жидкости
		var left_x := _side_x_at(y_level, cx, false)
		var right_x := _side_x_at(y_level, cx, true)
		fill.append(Vector2(right_x, y_level))
		fill.append(Vector2(left_x, y_level))
		draw_colored_polygon(fill, liquid)
		draw_line(Vector2(left_x, y_level), Vector2(right_x, y_level), Color(1, 1, 1, 0.35), 1.5)
	# Мушка-максимум
	draw_line(Vector2(cx - 70, bottom_y - 22), Vector2(cx + 70, bottom_y - 22), Color(1, 1, 1, 0.25), 1.0)


## X-граница колбы на высоте y (конусная часть).
func _side_x_at(y: float, cx: float, right: bool) -> float:
	var neck_y := 58.0
	var body_top_y := size.y - 62.0
	var half := 22.0 if y < neck_y else 62.0
	if y >= neck_y and y <= body_top_y:
		var t := (y - neck_y) / maxf(1.0, body_top_y - neck_y)
		half = 22.0 + (62.0 - 22.0) * t
	return cx + (half if right else -half)
