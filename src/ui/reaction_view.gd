## Три читаемые фазы: исходная смесь, нагрев с пузырьками, результат.
class_name ReactionView
extends Control

var liquid := Color.WHITE
var phase := "СМЕСЬ"
var clock := 0.0
var reacting := false
var failed := false
var fill := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(140, 180)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	var tint := liquid
	if failed:
		tint = liquid.lerp(Color("#17141f"), minf(1, clock / 0.8))
	FlaskView.draw_vessel(self, Vector2((size.x - 84) / 2, 12), 2, fill, tint)
	if reacting and fill > 0:
		for i: int in 5:
			var y := 112 - fmod(clock * 30 + i * 17, 47)
			draw_rect(Rect2(Vector2(size.x / 2 - 16 + i * 8, y), Vector2(4, 4)), liquid.lightened(0.5))
	elif phase == "ГОТОВО":
		for i: int in 3:
			var p := Vector2(size.x / 2 + 36 * cos(clock + i * 2.1), 60 + 30 * sin(clock + i * 2.1))
			draw_line(p - Vector2(4, 0), p + Vector2(4, 0), UITheme.ACCENT, 2)
			draw_line(p - Vector2(0, 4), p + Vector2(0, 4), UITheme.ACCENT, 2)
	var font := UITheme.PIXEL_FONT
	draw_string(font, Vector2(8, 159), phase, HORIZONTAL_ALIGNMENT_CENTER, 124, 18, UITheme.DANGER if failed else UITheme.TEXT_WARM)

func show_phase(text: String, color: Color, amount: float, heating := false, bad := false) -> void:
	phase = text
	liquid = color
	fill = clampf(amount, 0, 1)
	reacting = heating
	failed = bad
	clock = 0
	queue_redraw()
