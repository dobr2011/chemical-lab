## ZoneButton — интерактивная зона комнаты: программный полигон-плейсхолдер
## с hover-подсветкой (рамка янтарная) и кликом (§5, §7.1). Управление мышью.
class_name ZoneButton
extends Control

signal zone_clicked(zone_id: String)
signal zone_hover(zone_id: String, hovered: bool)

var zone_id := ""
var display_name := ""
var polygon: PackedVector2Array = PackedVector2Array()
var fill := UITheme.PANEL
var border := UITheme.TEXT_WARM
var hover_border := UITheme.ACCENT
var disabled := false
var highlight := false
var _hover := false
var _label: Label


## Подсветка от туториала/скриптов (мигающая янтарная рамка).
func set_highlight(p_on: bool) -> void:
	highlight = p_on
	queue_redraw()


func _process(_delta: float) -> void:
	if highlight:
		queue_redraw()  # анимация пульсации рамки


## Задать полигон в локальных координатах (0,0 — верхний левый угол зоны).
func setup(p_id: String, p_name: String, points: PackedVector2Array, p_fill: Color = UITheme.PANEL) -> void:
	zone_id = p_id
	display_name = p_name
	polygon = points
	fill = p_fill
	# Прямоугольник хит-бокса по полигону
	if not polygon.is_empty():
		var minv := polygon[0]
		var maxv := polygon[0]
		for p: Vector2 in polygon:
			minv = minv.min(p)
			maxv = maxv.max(p)
		position = minv
		size = maxv - minv
		# Полигон в локальные координаты
		for i: int in polygon.size():
			polygon[i] = polygon[i] - minv
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	_label = Label.new()
	_label.name = "NameLabel"
	_label.text = display_name
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_label.add_theme_color_override("font_color", UITheme.ACCENT)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", UITheme.PANEL)
	_label.visible = false
	add_child(_label)


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, polygon)


func set_disabled(p_disabled: bool, hint: String = "") -> void:
	disabled = p_disabled
	if not hint.is_empty():
		display_name = hint
	if _label != null:
		_label.text = display_name
	tooltip_text = ""


func _on_enter() -> void:
	_hover = true
	_label.visible = true
	_label.position = Vector2(0, -22)
	queue_redraw()
	zone_hover.emit(zone_id, true)
	EventBus.hover_zone.emit(zone_id)


func _on_exit() -> void:
	_hover = false
	_label.visible = false
	queue_redraw()
	zone_hover.emit(zone_id, false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			if disabled:
				return
			zone_clicked.emit(zone_id)


func _draw() -> void:
	if polygon.size() < 2:
		return
	var border_color := hover_border if _hover else border
	if disabled:
		border_color = Color(border_color, 0.4)
	draw_colored_polygon(polygon, fill)
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	if _hover:
		draw_polyline(closed, border_color, 2.0, false)
	if _hover and not disabled:
		# внутренняя янтарная рамка-акцент
		draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.ACCENT, 0.08), true)
		# «душа»-курсор §3: жёлтая капля ~12×16 слева от имени активной зоны
		_draw_droplet()
	if highlight:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.ACCENT, 0.10 + 0.10 * pulse), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.ACCENT, 0.7), false, 2.0)


## Капля-«душа» (Undertale-принцип): острие вверх, круг снизу, лёгкая пульсация.
func _draw_droplet() -> void:
	var bob := sin(Time.get_ticks_msec() / 300.0) * 1.5
	var apex := Vector2(-10, -22 + bob)
	var left := Vector2(-15, -13 + bob)
	var right := Vector2(-5, -13 + bob)
	draw_colored_polygon(PackedVector2Array([apex, right, left]), UITheme.ACCENT)
	draw_circle(Vector2(-10, -6 + bob), 6.0, UITheme.ACCENT)
	draw_circle(Vector2(-12, -9 + bob), 2.0, Color(1, 1, 0.85, 0.8))
