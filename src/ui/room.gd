## Room — единственная комната игры (§5): мебель-плейсхолдеры (программные
## полигоны §7.1), интерактивные зоны, HUD, диалоги и оверлеи-«окна приборов».
class_name Room
extends Node2D

const FLOOR_Y := 500.0
const WALL := UITheme.ROOM_BG
const FLOOR := Color("#070b10")
const SKY_DAY := Color("#22406b")
const SKY_EVENING := Color("#101a30")

var runner: DayRunner = null
var ui: Control
var hud: HUD
var dialogue: DialogueBox
var book: BookOverlay
var terminal: TerminalOverlay
var mixing: MixingOverlay
var reactor: ReactorOverlay
var zones: Dictionary = {}  # zone_id -> ZoneButton
var book_tex: Texture2D

const ZONE_TIPS := {
	"book": "Справочник Марка Семёновича: рецепты и карта спектра (чтение −5 мин)",
	"terminal": "Терминал заказов: принять или посмотреть заявки",
	"door": "Дверь: записки и события дня",
	"window": "Окно во двор: созерцание бесплатно, время — нет",
	"table": "Рабочий стол: смешивание реагентов в колбе",
	"microreactor": "Микрореактор: прогон смеси (−60 мин)",
	"autoclave": "Автоклав: прогон под давлением (−90 мин)",
	"pneumo": "Пневмопочта: отправка готовой партии (−5 мин)",
}
const DEFAULT_HINT := "Управление мышью: кликайте по объектам комнаты."


func _ready() -> void:
	book_tex = load("res://assets/img/book_button.png") as Texture2D
	ui = Control.new()
	ui.name = "UI"
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = UITheme.build()
	add_child(ui)
	_build_zones()
	_build_overlays()
	runner = GameState.build_runner()
	terminal.set_runner(runner)
	mixing.set_runner(runner)
	reactor.set_runner(runner)
	_refresh_all()
	_greet()


func _build_overlays() -> void:
	hud = HUD.new()
	hud.name = "HUD"
	ui.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.show_hint(DEFAULT_HINT)
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	dialogue.anchor_left = 0.5
	dialogue.anchor_right = 0.5
	dialogue.anchor_top = 1.0
	dialogue.anchor_bottom = 1.0
	dialogue.offset_left = -290
	dialogue.offset_right = 290
	dialogue.offset_top = -230
	dialogue.offset_bottom = -90
	ui.add_child(dialogue)
	book = (load("res://scenes/book.tscn") as PackedScene).instantiate() as BookOverlay
	ui.add_child(book)
	terminal = (load("res://scenes/terminal.tscn") as PackedScene).instantiate() as TerminalOverlay
	ui.add_child(terminal)
	mixing = (load("res://scenes/mixing.tscn") as PackedScene).instantiate() as MixingOverlay
	ui.add_child(mixing)
	reactor = (load("res://scenes/reactor.tscn") as PackedScene).instantiate() as ReactorOverlay
	ui.add_child(reactor)
	EventBus.mixture_changed.connect(func() -> void: queue_redraw())


func _greet() -> void:
	EventBus.day_started.emit(runner.day)
	dialogue.show_lines([
		"%s, смена %d." % [GameState.worker_name(), runner.day],
		DB.phrase("day_start"),
	])
	hud.refresh(runner)


# --- Зоны ---
func _build_zones() -> void:
	_add_zone("book", "СПРАВОЧНИК", _rect_points(Vector2(70, 90), Vector2(310, 270)))
	_add_zone("window", "ОКНО", _rect_points(Vector2(640, 100), Vector2(880, 290)))
	_add_zone("door", "ДВЕРЬ", _rect_points(Vector2(1130, 110), Vector2(1270, 440)))
	_add_zone("terminal", "ТЕРМИНАЛ ЗАКАЗОВ", _rect_points(Vector2(390, 140), Vector2(580, 310)))
	_add_zone("microreactor", "МИКРОРЕАКТОР", _rect_points(Vector2(120, 290), Vector2(330, 500)))
	_add_zone("pneumo", "ПНЕВМОПОЧТА", _rect_points(Vector2(820, 150), Vector2(910, 320)))
	_add_zone("autoclave", "АВТОКЛАВ", _rect_points(Vector2(930, 300), Vector2(1120, 500)))
	_add_zone("table", "РАБОЧИЙ СТОЛ", _rect_points(Vector2(360, 500), Vector2(920, 670)))
	for zone: ZoneButton in zones.values():
		zone.zone_clicked.connect(_on_zone_clicked)
		zone.zone_hover.connect(_on_zone_hover)


func _rect_points(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


func _add_zone(id: String, name: String, points: PackedVector2Array, fill: Color = Color(0, 0, 0, 0)) -> void:
	var zone := ZoneButton.new()
	zone.name = "Zone_" + id
	ui.add_child(zone)
	zone.setup(id, name, points, fill)
	zones[id] = zone


func _on_zone_hover(id: String, hovered: bool) -> void:
	if hovered:
		hud.show_hint(String(ZONE_TIPS.get(id, DEFAULT_HINT)))
	else:
		hud.show_hint(DEFAULT_HINT)


func _on_zone_clicked(id: String) -> void:
	AudioBus.play("click")
	match id:
		"book":
			_open_book()
		"terminal":
			terminal.open()
		"door":
			_door_notes()
		"window":
			dialogue.show_line("За окном обычный двор: три голубя, парковка и реклама «Скидки на трубы». Жизнь продолжается.")
		"table":
			_open_table()
		"microreactor":
			_open_device("microreactor")
		"autoclave":
			_open_device("autoclave")
		"pneumo":
			_pneumo()


# --- Действия зон ---
func _open_book() -> void:
	if runner.is_day_over():
		dialogue.show_line("Смена окончена, терминал отключён. Чтение подождёт до утра.")
		return
	runner.read_book()
	EventBus.time_spent.emit(runner.minute)
	book.open()
	_refresh_all()


func _door_notes() -> void:
	var lines: Array = []
	for ev: Dictionary in DB.events_for(runner.day):
		lines.append(String(ev.get("text", "")))
	if lines.is_empty():
		lines.append("На двери записка: «Работаем. С уважением, администрация».")
	dialogue.show_lines(lines)


func _open_table() -> void:
	if runner.is_day_over():
		dialogue.show_line("Смена окончена. Стол молчит и осуждает.")
		return
	mixing.set_runner(runner)
	mixing.open()


func _open_device(vessel: String) -> void:
	if vessel == "microreactor" and runner.reactor_locked():
		dialogue.show_line("Микрореактор на профилактике. Работаем на автоклаве. — М.С.")
		return
	if runner.is_day_over():
		dialogue.show_line("Смена окончена. Приборы остывают.")
		return
	if runner.flask.is_empty() and runner.pending_run.is_empty() and runner.batch.is_empty():
		dialogue.show_line("Прибор пуст: сначала подготовьте смесь на столе.")
		return
	reactor.set_runner(runner)
	reactor.open_for(vessel)


func _pneumo() -> void:
	if runner.batch.is_empty():
		dialogue.show_line("Пневмопочта свистит вхолостую: готовой партии нет.")
	else:
		dialogue.show_line("Капсула с партией готова к отправке — фаза P4 завершит цикл.")


# --- Обновление ---
func _refresh_all() -> void:
	if runner == null:
		return
	hud.refresh(runner)
	var locked := runner.reactor_locked()
	zones["microreactor"].set_disabled(locked, "МИКРОРЕАКТОР (НА ПРОФИЛАКТИКЕ)")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Fallback: клики по чистому пространству закрывают подсказку по умолчанию
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		hud.show_hint(DEFAULT_HINT)


# --- Отрисовка мебели (§7.1 программные плейсхолдеры) ---
func _draw() -> void:
	_draw_room_shell()
	_draw_lamp()
	_draw_shelf()
	_draw_window()
	_draw_door()
	_draw_terminal()
	_draw_microreactor()
	_draw_pneumo()
	_draw_autoclave()
	_draw_table()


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
	_panel_rect(Vector2(70, 90), Vector2(310, 270), Color("#0d1420"), UITheme.PANEL_LIGHT)
	draw_line(Vector2(70, 150), Vector2(310, 150), Color(0.25, 0.3, 0.36), 2.0)
	draw_line(Vector2(70, 210), Vector2(310, 210), Color(0.25, 0.3, 0.36), 2.0)
	# Пузырьки-склянки на полках
	draw_rect(Rect2(84, 120, 18, 28), UITheme.LIQ_PURPLE, true)
	draw_rect(Rect2(108, 126, 14, 22), UITheme.LIQ_CYAN, true)
	draw_rect(Rect2(250, 180, 16, 28), UITheme.LIQ_PINK, true)
	if book_tex != null:
		draw_texture_rect(book_tex, Rect2(Vector2(150, 148), Vector2(72, 83)), false)


func _draw_window() -> void:
	_panel_rect(Vector2(640, 100), Vector2(880, 290), SKY_EVENING, Color(0.5, 0.55, 0.6), 3.0)
	draw_line(Vector2(760, 100), Vector2(760, 290), Color(0.5, 0.55, 0.6), 2.0)
	draw_line(Vector2(640, 195), Vector2(880, 195), Color(0.5, 0.55, 0.6), 2.0)
	draw_circle(Vector2(700, 150), 4.0, Color(0.8, 0.85, 0.9, 0.8))
	draw_circle(Vector2(830, 130), 3.0, Color(0.8, 0.85, 0.9, 0.6))


func _draw_door() -> void:
	_panel_rect(Vector2(1130, 110), Vector2(1270, 440), Color("#0e1622"), Color(0.35, 0.42, 0.5), 3.0)
	draw_circle(Vector2(1246, 280), 5.0, UITheme.ACCENT)
	draw_rect(Rect2(1150, 140, 40, 56), Color(0.85, 0.85, 0.78), true)


func _draw_terminal() -> void:
	_panel_rect(Vector2(390, 140), Vector2(580, 310), Color("#0b1410"), Color(0.35, 0.42, 0.5), 3.0)
	draw_rect(Rect2(404, 158, 162, 110), Color(0.03, 0.09, 0.05), true)
	var font := ThemeDB.fallback_font
	for i: int in 4:
		draw_line(Vector2(412, 172 + i * 22), Vector2(412 + 40 + (i * 29) % 100, 172 + i * 22), Color(UITheme.TERMINAL_GREEN, 0.7), 2.0)
	draw_string(font, Vector2(404, 296), "ЗАКАЗЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UITheme.TERMINAL_GREEN, 0.9))


func _draw_microreactor() -> void:
	# тумба
	_panel_rect(Vector2(140, 420), Vector2(310, 500), Color("#111a26"), Color(0.3, 0.36, 0.44))
	# прибор
	_panel_rect(Vector2(150, 300), Vector2(300, 420), Color("#131f2e"), Color(0.4, 0.48, 0.56), 3.0)
	draw_circle(Vector2(225, 360), 26.0, Color("#0a121c"))
	draw_arc(Vector2(225, 360), 26.0, 0, TAU, 24, Color(0.4, 0.5, 0.6), 2.0, true)
	draw_line(Vector2(225, 360), Vector2(240, 344), UITheme.ACCENT, 3.0)
	if runner != null and runner.reactor_locked():
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(150, 300, 150, 30), Color(UITheme.DANGER, 0.15), true)
		draw_string(font, Vector2(158, 322), "НА ПРОФИЛАКТИКЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.DANGER)


func _draw_pneumo() -> void:
	# труба от потолка к куполу
	draw_rect(Rect2(846, 150, 24, 130), Color("#16222e"), true)
	draw_arc(Vector2(858, 288), 34.0, PI, TAU, 20, Color(0.4, 0.48, 0.56), 3.0, true)
	draw_rect(Rect2(824, 288, 68, 40), Color("#101a26"), true)
	draw_circle(Vector2(858, 262), 9.0, Color("#0a121c"))


func _draw_autoclave() -> void:
	_panel_rect(Vector2(950, 320), Vector2(1110, 500), Color("#131f2e"), Color(0.4, 0.48, 0.56), 3.0)
	draw_circle(Vector2(1030, 410), 40.0, Color("#0a121c"))
	draw_arc(Vector2(1030, 410), 40.0, 0, TAU, 32, Color(0.4, 0.5, 0.6), 2.0, true)
	# болты
	for dx: int in [-32, 0, 32]:
		draw_circle(Vector2(1030 + dx, 340), 3.0, Color(0.5, 0.55, 0.6))
	# манометр
	draw_circle(Vector2(975, 360), 14.0, Color("#0a121c"))
	draw_line(Vector2(975, 360), Vector2(983, 350), UITheme.DANGER, 2.0)


func _draw_table() -> void:
	_panel_rect(Vector2(360, 540), Vector2(920, 620), Color("#121a26"), Color(0.32, 0.38, 0.46), 3.0)
	draw_rect(Rect2(380, 620, 24, 50), Color("#0d1420"), true)
	draw_rect(Rect2(876, 620, 24, 50), Color("#0d1420"), true)
	# колба-плейсхолдер с жидкостью из runner
	var flask_top := Vector2(600, 545)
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
		var fill_pts := PackedVector2Array()
		var y_level := 630.0 - 40.0 * level
		for i: int in body_pts.size():
			var p := body_pts[i]
			if p.y >= y_level:
				fill_pts.append(p)
		fill_pts.append(Vector2(610, y_level))
		fill_pts.append(Vector2(630, y_level))
		draw_colored_polygon(fill_pts, liquid)
	draw_line(Vector2(flask_top.x, 545), Vector2(610, 560), Color(0.6, 0.75, 0.8, 0.6), 1.0)
