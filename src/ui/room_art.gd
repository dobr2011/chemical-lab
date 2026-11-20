## RoomArt — программная отрисовка мебели комнаты (§7.1): стены, пол, лампа,
## стеллаж, окно, дверь, терминал, микрореактор, пневмопочта, автоклав, стол.
## Художник подменит плейсхолдеры PNG позже; слои разложены по функциям.
class_name RoomArt
extends Node2D

const FLOOR_Y := 500.0
const WALL := UITheme.ROOM_BG
const FLOOR := Color("#070b10")
const SKY := Color("#101a30")

var runner: DayRunner = null


func _draw() -> void:
	_apply_evening_dim()
	_draw_room_shell()
	_draw_lamp()
	_draw_shelf()
	_draw_window()
	_draw_door()
	_draw_terminal()
	_draw_microreactor()
	_draw_pneumo()
	_draw_board()
	_draw_autoclave()
	_draw_table()


## К 18:00 комната темнеет, окно синеет (§5 — дешёвая атмосфера).
func _apply_evening_dim() -> void:
	var t := 0.0
	if runner != null:
		t = clampf((runner.minute - 480.0) / 600.0, 0.0, 1.0)
	modulate = Color(1, 1, 1).lerp(Color(0.62, 0.64, 0.86), t * 0.85)


func _panel_rect(a: Vector2, b: Vector2, fill: Color, border: Color, width := 2.0) -> void:
	draw_rect(Rect2(a, b - a), fill, true)
	var pts := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a])
	draw_polyline(pts, border, width, true)


func _draw_room_shell() -> void:
	draw_rect(Rect2(0, 44, 1280, FLOOR_Y - 44), WALL, true)
	draw_rect(Rect2(0, FLOOR_Y, 1280, 720 - FLOOR_Y), FLOOR, true)
	draw_line(Vector2(0, FLOOR_Y), Vector2(1280, FLOOR_Y), Color(0.25, 0.3, 0.36), 2.0)


func _draw_lamp() -> void:
	draw_line(Vector2(180, 44), Vector2(180, 96), Color(0.4, 0.45, 0.5), 2.0)
	var shade := PackedVector2Array([Vector2(150, 116), Vector2(210, 116), Vector2(190, 96), Vector2(170, 96)])
	draw_colored_polygon(shade, UITheme.ACCENT)
	draw_circle(Vector2(180, 122), 7.0, Color(1, 0.92, 0.75))
	draw_circle(Vector2(180, 130), 46.0, Color(1, 0.85, 0.55, 0.05))


func _draw_shelf() -> void:
	_panel_rect(Vector2(70, 90), Vector2(310, 270), Color("#0d1420"), Color(0.22, 0.27, 0.33))
	draw_line(Vector2(70, 150), Vector2(310, 150), Color(0.25, 0.3, 0.36), 2.0)
	draw_line(Vector2(70, 210), Vector2(310, 210), Color(0.25, 0.3, 0.36), 2.0)
	draw_rect(Rect2(84, 120, 18, 28), UITheme.LIQ_PURPLE, true)
	draw_rect(Rect2(108, 126, 14, 22), UITheme.LIQ_CYAN, true)
	draw_rect(Rect2(250, 180, 16, 28), UITheme.LIQ_PINK, true)
	# Справочник — стопка книг-полигонов (янтарный корешок = «наша» книга)
	draw_rect(Rect2(146, 158, 34, 50), Color("#1c2a3a"), true)
	draw_rect(Rect2(150, 152, 26, 44), Color("#233650"), true)
	draw_rect(Rect2(154, 146, 18, 38), UITheme.ACCENT, true)
	draw_rect(Rect2(157, 150, 12, 30), Color("#8a5a2b"), true)
	draw_line(Vector2(150, 186), Vector2(176, 186), Color(0.1, 0.12, 0.16), 2.0)


func _draw_window() -> void:
	var t := 0.0
	if runner != null:
		t = clampf((runner.minute - 480.0) / 600.0, 0.0, 1.0)
	var sky := SKY.lerp(Color(0.05, 0.07, 0.18), t)
	_panel_rect(Vector2(640, 100), Vector2(880, 290), sky, Color(0.5, 0.55, 0.6), 3.0)
	draw_line(Vector2(760, 100), Vector2(760, 290), Color(0.5, 0.55, 0.6), 2.0)
	draw_line(Vector2(640, 195), Vector2(880, 195), Color(0.5, 0.55, 0.6), 2.0)
	draw_circle(Vector2(700, 150), 4.0, Color(0.8, 0.85, 0.9, 0.8))
	draw_circle(Vector2(830, 130), 3.0, Color(0.8, 0.85, 0.9, 0.6))


func _draw_board() -> void:
	# Доска составов над автоклавом: тёмно-зелёная, меловые каракули
	_panel_rect(Vector2(940, 140), Vector2(1110, 285), Color("#12241a"), Color(0.45, 0.38, 0.28), 4.0)
	var chalk := Color(0.85, 0.92, 0.85, 0.75)
	for i: int in 5:
		var y := 168.0 + i * 22.0
		draw_line(Vector2(956, y), Vector2(956 + 60 + (i * 37) % 80, y + (3 if i % 2 == 0 else -2)), chalk, 2.0)
	draw_line(Vector2(956, 158), Vector2(1094, 158), Color(UITheme.ACCENT, 0.8), 2.5)
	draw_circle(Vector2(1075, 265), 4.0, chalk)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(954, 277), "СОСТАВЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, chalk)


func _draw_door() -> void:
	_panel_rect(Vector2(1130, 110), Vector2(1270, 440), Color("#0e1622"), Color(0.35, 0.42, 0.5), 3.0)
	draw_circle(Vector2(1246, 280), 5.0, UITheme.ACCENT)
	draw_rect(Rect2(1150, 140, 40, 56), Color(0.85, 0.85, 0.78), true)


func _draw_terminal() -> void:
	_panel_rect(Vector2(390, 140), Vector2(580, 310), Color("#0b1410"), Color(0.35, 0.42, 0.5), 3.0)
	draw_rect(Rect2(404, 158, 162, 110), Color(0.03, 0.09, 0.05), true)
	for i: int in 4:
		draw_line(Vector2(412, 172 + i * 22), Vector2(412 + 40 + (i * 29) % 100, 172 + i * 22), Color(UITheme.TERMINAL_GREEN, 0.7), 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(404, 296), "ЗАКАЗЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UITheme.TERMINAL_GREEN, 0.9))


func _draw_microreactor() -> void:
	_panel_rect(Vector2(140, 420), Vector2(310, 500), Color("#111a26"), Color(0.3, 0.36, 0.44))
	_panel_rect(Vector2(150, 300), Vector2(300, 420), Color("#131f2e"), Color(0.4, 0.48, 0.56), 3.0)
	draw_circle(Vector2(225, 360), 26.0, Color("#0a121c"))
	draw_arc(Vector2(225, 360), 26.0, 0, TAU, 24, Color(0.4, 0.5, 0.6), 2.0, true)
	draw_line(Vector2(225, 360), Vector2(240, 344), UITheme.ACCENT, 3.0)
	if runner != null and runner.reactor_locked():
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(150, 300, 150, 30), Color(UITheme.DANGER, 0.15), true)
		draw_string(font, Vector2(158, 322), "НА ПРОФИЛАКТИКЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.DANGER)


func _draw_pneumo() -> void:
	draw_rect(Rect2(846, 150, 24, 130), Color("#16222e"), true)
	draw_arc(Vector2(858, 288), 34.0, PI, TAU, 20, Color(0.4, 0.48, 0.56), 3.0, true)
	draw_rect(Rect2(824, 288, 68, 40), Color("#101a26"), true)
	draw_circle(Vector2(858, 262), 9.0, Color("#0a121c"))


func _draw_autoclave() -> void:
	_panel_rect(Vector2(950, 320), Vector2(1110, 500), Color("#131f2e"), Color(0.4, 0.48, 0.56), 3.0)
	draw_circle(Vector2(1030, 410), 40.0, Color("#0a121c"))
	draw_arc(Vector2(1030, 410), 40.0, 0, TAU, 32, Color(0.4, 0.5, 0.6), 2.0, true)
	for dx: int in [-32, 0, 32]:
		draw_circle(Vector2(1030 + dx, 340), 3.0, Color(0.5, 0.55, 0.6))
	draw_circle(Vector2(975, 360), 14.0, Color("#0a121c"))
	draw_line(Vector2(975, 360), Vector2(983, 350), UITheme.DANGER, 2.0)


func _draw_table() -> void:
	_panel_rect(Vector2(360, 540), Vector2(920, 620), Color("#121a26"), Color(0.32, 0.38, 0.46), 3.0)
	draw_rect(Rect2(380, 620, 24, 50), Color("#0d1420"), true)
	draw_rect(Rect2(876, 620, 24, 50), Color("#0d1420"), true)
	# Колба-плейсхолдер с жидкостью из runner
	var liquid := Color(0, 0, 0, 0)
	var level := 0.0
	if runner != null and not runner.flask.is_empty():
		liquid = runner.flask.color(DB.reagents)
		level = runner.flask.total_ml() / runner.flask.max_ml
	var body_pts := PackedVector2Array([
		Vector2(610, 545), Vector2(630, 545), Vector2(630, 585),
		Vector2(648, 615), Vector2(648, 630), Vector2(592, 630),
		Vector2(592, 615), Vector2(610, 585),
	])
	draw_colored_polygon(body_pts, Color(0.7, 0.85, 0.9, 0.18))
	var closed := body_pts.duplicate()
	closed.append(body_pts[0])
	draw_polyline(closed, Color(0.6, 0.75, 0.8, 0.6), 1.5, true)
	if level > 0.0:
		var y_level := 630.0 - 40.0 * level
		var fill_pts := PackedVector2Array()
		for i: int in body_pts.size():
			if body_pts[i].y >= y_level:
				fill_pts.append(body_pts[i])
		fill_pts.append(Vector2(630, y_level))
		fill_pts.append(Vector2(610, y_level))
		draw_colored_polygon(fill_pts, liquid)
