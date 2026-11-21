## TutorialDriver — обучение дня 1 (§4.9): шаги из tutorial.json — указатель
## на объект, реплика Марка, ожидание триггера (клик/действие). Только мышь.
class_name TutorialDriver
extends Node

var steps: Array = []
var idx := -1
var waiting := ""          # триггер текущего шага
var active := false
var zones: Dictionary = {}
var dialogue: DialogueBox = null

var _pointer: Label
var _bounce := 0.0
var _highlight_zone: ZoneButton = null


func start(p_steps: Array, p_zones: Dictionary, p_dialogue: DialogueBox) -> void:
	steps = p_steps.duplicate(true)
	zones = p_zones
	dialogue = p_dialogue
	active = not steps.is_empty()
	if not active:
		return
	if _pointer == null:
		_pointer = Label.new()
		_pointer.text = "▼"
		_pointer.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
		_pointer.add_theme_color_override("font_color", UITheme.ACCENT)
		_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var parent := dialogue.get_parent()
		if parent != null:
			parent.add_child(_pointer)
	idx = -1
	_advance()


func stop() -> void:
	active = false
	_set_highlight(null)
	if _pointer != null:
		_pointer.visible = false


func notify(event: String) -> void:
	if not active:
		return
	for i: int in range(idx, steps.size()):
		if steps[i]["until"] == event:
			if event == "click" and i != idx:
				return
			idx = i
			_advance()
			return


func _advance() -> void:
	idx += 1
	if idx >= steps.size():
		stop()
		return
	var step: Dictionary = steps[idx]
	waiting = String(step.get("until", "click"))
	var focus := String(step.get("focus", ""))
	_set_highlight(zones.get(focus, null) as ZoneButton)
	if dialogue != null:
		dialogue.show_line(String(step.get("text", "")))
	if waiting == "click" and dialogue != null:
		# клик по диалогу после печати = следующий шаг
		if not dialogue.all_finished.is_connected(_on_dialogue_finished):
			dialogue.all_finished.connect(_on_dialogue_finished)


func _on_dialogue_finished() -> void:
	if active and waiting == "click":
		_advance()


func _set_highlight(zone: ZoneButton) -> void:
	if _highlight_zone != null:
		_highlight_zone.set_highlight(false)
	_highlight_zone = zone
	if _pointer != null:
		_pointer.visible = zone != null
	if zone != null:
		zone.set_highlight(true)


func _process(delta: float) -> void:
	if not active or _highlight_zone == null or _pointer == null:
		return
	# Указатель скрывается, пока открыт любой оверлей (иначе ▼ висит над текстом)
	for o: Node in get_tree().get_nodes_in_group("overlay"):
		if o is Control and (o as Control).visible:
			_pointer.visible = false
			return
	_bounce += delta * 6.0
	var rect := Rect2(_highlight_zone.position, _highlight_zone.size)
	_pointer.position = Vector2(
		rect.position.x + rect.size.x * 0.5 - 12.0,
		rect.position.y - 40.0 + sin(_bounce) * 6.0
	)
	_pointer.visible = true
