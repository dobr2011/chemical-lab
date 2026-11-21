## Room — единственная комната игры (§5): интерактивные зоны, HUD, диалоги,
## оверлеи-«окна приборов» и жизненный цикл дня (сводка → апгрейд → след. день).
class_name Room
extends Node2D

var runner: DayRunner = null
var art: RoomArt
var ui: Control
var hud: HUD
var dialogue: DialogueBox
var book: BookOverlay
var board: BoardOverlay
var terminal: TerminalOverlay
var mixing: MixingOverlay
var reactor: ReactorOverlay
var summary: SummaryOverlay
var upgrade: UpgradeOverlay
var final_card: FinalOverlay
var tutorial: TutorialDriver
var zones: Dictionary = {}  # zone_id -> ZoneButton

var pending_summary: Dictionary = {}
var summary_shown := false

const ZONE_TIPS := {
	"book": "Справочник Марка Семёновича: как работают приборы (чтение −5 мин)",
	"board": "Доска составов: рецепты всех продуктов (взгляд −3 мин)",
	"terminal": "Терминал заказов: принять или посмотреть заявки",
	"door": "Дверь: записки и события дня",
	"window": "Смотровое окно в двери",
	"table": "Рабочий стол: смешивание реагентов в колбе",
	"microreactor": "Микрореактор: прогон смеси (−60 мин)",
	"autoclave": "Автоклав: прогон под давлением (−90 мин)",
	"pneumo": "Пневмопочта: отправка готовой партии (−5 мин)",
}
const DEFAULT_HINT := ""


func _ready() -> void:
	art = RoomArt.new()
	art.name = "Art"
	add_child(art)
	ui = Control.new()
	ui.name = "UI"
	# Control под Node2D не анкорится к viewport — задаём размер явно
	ui.position = Vector2.ZERO
	ui.size = get_viewport_rect().size
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = UITheme.build()
	add_child(ui)
	_build_zones()
	_build_overlays()
	if GameState.campaign_finished():
		final_card.show_card()
	elif GameState.pending_upgrade:
		upgrade.show_upgrade()
	else:
		start_day()


## Начать день: свежий Runner из GameState, приветствие, туториал.
func start_day() -> void:
	summary.hide()
	upgrade.hide()
	dialogue.force_hide()
	runner = GameState.build_runner()
	terminal.set_runner(runner)
	mixing.set_runner(runner)
	reactor.set_runner(runner)
	summary_shown = false
	pending_summary = {}
	_refresh_all()
	EventBus.day_started.emit(runner.day)
	tutorial.stop()
	if not _maybe_tutorial():
		_greet()


## Туториал на день 1; true — если запущен (приветствие уже в его шагах).
func _maybe_tutorial() -> bool:
	var tut := DB.tutorial
	if tut.is_empty() or runner.day != int(tut.get("day", 1)):
		return false
	var steps: Array = tut.get("steps", [])
	if (steps as Array).is_empty():
		return false
	tutorial.start(steps, zones, dialogue)
	return tutorial.active


func _greet() -> void:
	dialogue.show_lines([
		"%s, смена %d." % [GameState.worker_name(), runner.day],
		DB.phrase("day_start"),
	])
	hud.refresh(runner)


func _build_overlays() -> void:
	hud = HUD.new()
	hud.name = "HUD"
	ui.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.show_hint(DEFAULT_HINT)
	hud.end_shift_requested.connect(_end_shift_early)
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	dialogue.anchor_left = 0.5
	dialogue.anchor_right = 0.5
	dialogue.anchor_top = 1.0
	dialogue.anchor_bottom = 1.0
	dialogue.offset_left = -310
	dialogue.offset_right = 310
	dialogue.offset_top = -100
	dialogue.offset_bottom = -16
	ui.add_child(dialogue)
	dialogue.visibility_changed.connect(func() -> void:
		hud._hint.visible = not dialogue.visible and not hud._hint_label.text.is_empty())
	book = (load("res://scenes/book.tscn") as PackedScene).instantiate() as BookOverlay
	ui.add_child(book)
	book.closed.connect(func() -> void: tutorial.notify("recipe_closed"))
	board = (load("res://scenes/board.tscn") as PackedScene).instantiate() as BoardOverlay
	ui.add_child(board)
	board.closed.connect(func() -> void: tutorial.notify("recipe_closed"))
	terminal = (load("res://scenes/terminal.tscn") as PackedScene).instantiate() as TerminalOverlay
	ui.add_child(terminal)
	mixing = (load("res://scenes/mixing.tscn") as PackedScene).instantiate() as MixingOverlay
	ui.add_child(mixing)
	reactor = (load("res://scenes/reactor.tscn") as PackedScene).instantiate() as ReactorOverlay
	ui.add_child(reactor)
	summary = (load("res://scenes/summary.tscn") as PackedScene).instantiate() as SummaryOverlay
	ui.add_child(summary)
	summary.continue_pressed.connect(_on_summary_continue)
	summary.restart_pressed.connect(_on_summary_restart)
	upgrade = (load("res://scenes/upgrade.tscn") as PackedScene).instantiate() as UpgradeOverlay
	ui.add_child(upgrade)
	upgrade.chosen.connect(func(id: String) -> void:
		GameState.take_upgrade(id)
		start_day()
	)
	upgrade.refused.connect(func() -> void:
		GameState.skip_upgrade()
		start_day()
	)
	final_card = (load("res://scenes/final.tscn") as PackedScene).instantiate() as FinalOverlay
	ui.add_child(final_card)
	tutorial = TutorialDriver.new()
	tutorial.name = "Tutorial"
	ui.add_child(tutorial)
	EventBus.order_accepted.connect(func(_id: String) -> void:
		hud.refresh(runner)
		tutorial.notify("order_taken"))
	EventBus.reagent_poured.connect(func(_id: String, _ml: float) -> void: tutorial.notify("mix_started"))
	EventBus.run_started.connect(func(_pid: String, _vessel: String) -> void: tutorial.notify("run_started"))
	EventBus.time_spent.connect(func(_m: float) -> void: _after_action())
	EventBus.order_closed.connect(func(_id: String, _ok: bool, _q: int) -> void: _after_action())
	EventBus.run_finished.connect(func(_pid: String, _q: int) -> void:
		tutorial.notify("run_finished")
		_after_action())
	EventBus.batch_sent.connect(_on_batch_sent)


## Свист и капсула, убегающая по трубе пневмопочты вверх.
func _on_batch_sent(_order_id: String, _free_run: bool) -> void:
	tutorial.notify("batch_sent")
	AudioBus.play("pneumo", -6.0)
	var capsule := ColorRect.new()
	capsule.size = Vector2(16, 12)
	capsule.color = UITheme.ACCENT
	capsule.position = Vector2(842, 482)
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(capsule)
	var tween := create_tween()
	tween.tween_property(capsule, "position:y", 427.0, 0.7).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(capsule, "modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.tween_callback(capsule.queue_free)


# --- Зоны ---
func _build_zones() -> void:
	_add_zone("table", "РАБОЧИЙ СТОЛ", PackedVector2Array([Vector2(232, 504), Vector2(1069, 504),
		Vector2(1220, 593), Vector2(1220, 623), Vector2(59, 623), Vector2(59, 593)]))
	_add_zone("book", "СПРАВОЧНИК", PackedVector2Array([Vector2(199, 538), Vector2(287, 538),
		Vector2(256, 582), Vector2(143, 582)]))
	_add_zone("door", "ДВЕРЬ", _rect_points(Vector2(1208, 195), Vector2(1280, 623)))
	_add_zone("window", "СМОТРОВОЕ ОКНО", _rect_points(Vector2(1249, 231), Vector2(1280, 345)))
	_add_zone("terminal", "ТЕРМИНАЛ ЗАКАЗОВ", _rect_points(Vector2(932, 279), Vector2(1131, 432)))
	_add_zone("microreactor", "МИКРОРЕАКТОР", _rect_points(Vector2(526, 333), Vector2(675, 434)))
	_add_zone("pneumo", "ПНЕВМОПОЧТА", _rect_points(Vector2(765, 439), Vector2(895, 529)))
	_add_zone("board", "ДОСКА СОСТАВОВ", _rect_points(Vector2(550, 218), Vector2(818, 365)))
	_add_zone("autoclave", "АВТОКЛАВ", _rect_points(Vector2(0, 239), Vector2(190, 447)))
	_add_zone("table", "РЕАГЕНТЫ", _rect_points(Vector2(227, 208), Vector2(523, 312)), false)
	_add_zone("table", "КОЛБЫ С РЕАГЕНТАМИ", _rect_points(Vector2(240, 362), Vector2(428, 430)), false)
	_add_zone("table", "КОЛБА НА ПОДСТАВКЕ", _rect_points(Vector2(452, 374), Vector2(528, 501)), false)
	_add_zone("table", "МЕРНАЯ КОЛБА", _rect_points(Vector2(686, 467), Vector2(734, 540)), false)
	_add_zone("book", "МИКРОСКОП", _rect_points(Vector2(447, 321), Vector2(518, 374)), false)
	_add_zone("board", "ТАБЛИЦА СОСТАВОВ", _rect_points(Vector2(838, 230), Vector2(923, 347)), false)


func _rect_points(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


func _add_zone(id: String, name: String, points: PackedVector2Array, primary := true) -> void:
	var zone := ZoneButton.new()
	if primary:
		zone.name = "Zone_" + id
		zones[id] = zone
	ui.add_child(zone)
	zone.setup(id, name, points, Color.TRANSPARENT)
	zone.zone_clicked.connect(_on_zone_clicked)
	zone.zone_hover.connect(_on_zone_hover)


func _on_zone_hover(id: String, hovered: bool) -> void:
	if hovered:
		hud.show_hint(String(ZONE_TIPS.get(id, DEFAULT_HINT)))
	else:
		hud.show_hint(DEFAULT_HINT)


func _on_zone_clicked(id: String) -> void:
	AudioBus.play("click")
	tutorial.notify("click")
	tutorial.notify("recipe" if id in ["book", "board"] else id)
	match id:
		"book":
			_open_book()
		"board":
			_open_board()
		"terminal":
			dialogue.force_hide()
			terminal.open()
		"door":
			_door_notes()
		"window":
			dialogue.show_line("За смотровым окном тихий коридор. Никого.")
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
	if summary_shown:
		return
	dialogue.force_hide()
	book.open()
	hud.refresh(runner)


func _open_board() -> void:
	if runner.is_day_over():
		dialogue.show_line("Смена окончена. Доска остаётся на завтра.")
		return
	runner.read_board()
	EventBus.time_spent.emit(runner.minute)
	if summary_shown:
		return
	dialogue.force_hide()
	board.open()
	hud.refresh(runner)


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
	dialogue.force_hide()
	mixing.set_runner(runner)
	mixing.open()


func _open_device(vessel: String) -> void:
	if vessel == "microreactor" and runner.reactor_locked():
		dialogue.show_line("Микрореактор на профилактике. Работаем на автоклаве. — М.С.")
		return
	if runner.is_day_over():
		dialogue.show_line("Смена окончена. Приборы остывают.")
		return
	if vessel == "microreactor" and runner.flask.is_empty() and runner.pending_run.is_empty() and runner.batch.is_empty():
		dialogue.show_line("Прибор пуст: сначала подготовьте смесь на столе.")
		return
	dialogue.force_hide()
	reactor.set_runner(runner)
	reactor.open_for(vessel)


func _pneumo() -> void:
	if runner.batch.is_empty():
		dialogue.show_line("Пневмопочта свистит вхолостую: готовой партии нет.")
	else:
		reactor.set_runner(runner)
		reactor.open_for("microreactor")


# --- Жизненный цикл дня ---
func _after_action() -> void:
	hud.refresh(runner)
	if runner.is_day_over() and not summary_shown:
		_show_summary()


func _end_shift_early() -> void:
	if summary_shown:
		return
	runner.minute = runner.shift_end()
	_show_summary()


func _show_summary() -> void:
	if summary_shown:
		return
	summary_shown = true
	tutorial.stop()
	dialogue.force_hide()
	mixing.close_panel()
	reactor.close_panel()
	terminal.close_panel()
	book.close_panel()
	board.close_panel()
	pending_summary = runner.end_day()
	summary.show_summary(pending_summary)


func _on_summary_continue() -> void:
	summary.hide()
	GameState.finish_day(pending_summary)
	if GameState.campaign_finished():
		final_card.show_card()  # демо пройдено: дни 1–5 позади
	elif GameState.pending_upgrade:
		upgrade.show_upgrade()
	else:
		start_day()


func _on_summary_restart() -> void:
	GameState.restart_day()
	start_day()


func _refresh_all() -> void:
	if runner == null:
		return
	hud.refresh(runner)
	var locked := runner.reactor_locked()
	zones["microreactor"].set_disabled(locked, "МИКРОРЕАКТОР (НА ПРОФИЛАКТИКЕ)" if locked else "МИКРОРЕАКТОР")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		hud.show_hint(DEFAULT_HINT)
		# Клик мимо зон: докрутить/закрыть реплику диалога, двинуть туториал
		if dialogue.consume_click():
			tutorial.notify("click")
			get_viewport().set_input_as_handled()
