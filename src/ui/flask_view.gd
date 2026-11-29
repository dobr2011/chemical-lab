## FlaskView — визуал колбы: стекло-полигон + жидкость (уровень по мл,
## цвет = смесь по долям) + счётчик (§4.3, §7.2).
class_name FlaskView
extends Control

var level := 0.0          # 0..1 доля от максимума
var liquid := Color(0, 0, 0, 0)
var counter_text := ""
var _label: Label
var pour_color := Color.WHITE
var pour_left := 0.0

func animate_pour(color: Color) -> void:
	pour_color = color
	pour_left = 0.65

func _process(delta: float) -> void:
	if pour_left > 0:
		pour_left = maxf(0, pour_left - delta)
		queue_redraw()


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
	var px := minf(4.0, maxf(1.0, (size.y - 28.0) / 58.0))
	var origin := ((size - Vector2(42, 58) * px) * 0.5).floor() - Vector2(0, 6)
	draw_vessel(self, origin, px, level, liquid)
	if pour_left > 0:
		var mouth := origin + Vector2(21, 2) * px
		draw_rect(Rect2(mouth - Vector2(3, 42), Vector2(6, 65)), pour_color)
		for i: int in 3:
			draw_rect(Rect2(mouth + Vector2(-10 + i * 9, 24 + fmod(pour_left * 80 + i * 11, 18)), Vector2(4, 4)), pour_color.lightened(0.2))


## Shared pixel silhouette for the bench and the mixing overlay.
static func draw_vessel(canvas: CanvasItem, origin: Vector2, px: float, fill: float, tint: Color) -> void:
	var ink := Color("#222834")
	var glass := Color(0.65, 0.8, 0.85, 0.08)
	var rim := Color("#a8c9c8")
	var glint := Color("#e2ead8")
	var surface := 55 - ceili(fill * 30.0)
	var has_liquid := fill > 0.0

	_pixel_rect(canvas, origin, px, Rect2i(4, 56, 34, 2), Color("#27303a90"))
	for row in range(4, 56):
		var span := 4
		if row >= 22:
			span = mini(19, 4 + (row - 22) / 2)
		if row >= 52:
			span = 19 - (row - 52)
		var left := 21 - span
		var width := span * 2
		# Стекло — тонкий контур, а не сплошная тёмная подложка.
		_pixel_rect(canvas, origin, px, Rect2i(left - 1, row, 1, 1), ink)
		_pixel_rect(canvas, origin, px, Rect2i(left + width, row, 1, 1), ink)
		if row == 55:
			_pixel_rect(canvas, origin, px, Rect2i(left, row, width, 1), rim)
			continue
		var filled := has_liquid and row >= surface
		var base := tint.darkened(0.33) if filled else glass
		if filled and row == surface:
			base = tint.lightened(0.45)
		elif filled and row >= 51:
			base = base.darkened(0.22)
		_pixel_rect(canvas, origin, px, Rect2i(left, row, width, 1), base)
		_pixel_rect(canvas, origin, px, Rect2i(left, row, 1, 1), rim)
		_pixel_rect(canvas, origin, px, Rect2i(left + width - 1, row, 1, 1), base.darkened(0.34))
		if row >= 24:
			_pixel_rect(canvas, origin, px, Rect2i(left + width - 4, row, 2, 1), base.darkened(0.18))
		if row >= 30 and row <= 40:
			_pixel_rect(canvas, origin, px, Rect2i(left + 2, row, 1, 1), glint)
		if row in [38, 42, 46, 50]:
			_pixel_rect(canvas, origin, px, Rect2i(26 + (row - 38) / 4, row, 4, 1), rim)

	_pixel_rect(canvas, origin, px, Rect2i(14, 0, 14, 6), ink)
	_pixel_rect(canvas, origin, px, Rect2i(15, 1, 12, 4), rim)
	_pixel_rect(canvas, origin, px, Rect2i(17, 2, 8, 2), Color("#3d5365"))
	_pixel_rect(canvas, origin, px, Rect2i(18, 7, 1, 12), glint)
	if has_liquid:
		for bubble: Vector2i in [Vector2i(19, 42), Vector2i(24, 47), Vector2i(15, 50)]:
			if bubble.y > surface:
				_pixel_rect(canvas, origin, px, Rect2i(bubble, Vector2i(1, 1)), tint.lightened(0.54))


static func _pixel_rect(canvas: CanvasItem, origin: Vector2, px: float, rect: Rect2i, color: Color) -> void:
	canvas.draw_rect(Rect2(origin + Vector2(rect.position) * px, Vector2(rect.size) * px), color)
