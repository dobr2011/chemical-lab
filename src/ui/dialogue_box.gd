## DialogueBox — диалоговое окно в стиле Undertale (§3): печаталка ~30 симв/с,
## звук blip, мигающий ▼, клик — докрутить/дальше. Управление мышью.
class_name DialogueBox
extends Control

signal all_finished
signal line_shown(text: String)

const CHARS_PER_SEC := 30.0
const BLIP_EVERY := 4  # blip раз в N печатных символов (реже = не назойливо)
const BLIP_VOLUME_DB := -14.0

var _panel: PanelContainer
var _label: Label
var _arrow: Label
var _lines: Array = []       # очередь строк
var _shown_chars := 0.0
var _typing := false
var _blink := 0.0
var _blip_count := 0
var speaker_prefix := ""     # например "М.С.: "


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = UITheme.DIALOG_SIZE
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.make_box_style(Color.BLACK, UITheme.TEXT_WARM))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
	_label.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_label)
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_arrow.add_theme_color_override("font_color", UITheme.ACCENT)
	_arrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_arrow.position = Vector2(UITheme.DIALOG_SIZE.x - 40, UITheme.DIALOG_SIZE.y - 34)
	_arrow.visible = false
	add_child(_arrow)


## Показать очередь строк. Указатели-«до-дальше» через клики.
func show_lines(lines: Array) -> void:
	_lines = lines.duplicate()
	if _lines.is_empty():
		return
	visible = true
	_start_line(String(_lines[0]))


func show_line(text: String) -> void:
	show_lines([text])


func _start_line(text: String) -> void:
	_label.text = speaker_prefix + text
	_shown_chars = 0.0
	_typing = true
	_blip_count = 0
	_arrow.visible = false
	_label.visible_characters = 0


func _process(delta: float) -> void:
	if not visible:
		return
	if _typing:
		_shown_chars += CHARS_PER_SEC * delta
		var total := _label.text.length()
		var vis := mini(int(_shown_chars), total)
		if vis > _label.visible_characters:
			var fresh := vis - _label.visible_characters
			_label.visible_characters = vis
			_blip_count += fresh
			if _blip_count >= BLIP_EVERY:
				_blip_count = 0
				var ch := _label.text.substr(clampi(vis - 1, 0, _label.text.length() - 1), 1)
				if ch != " " and ch != "." and ch != ",":
					AudioBus.play("blip", BLIP_VOLUME_DB, randf_range(0.94, 1.06))
		if vis >= total:
			_typing = false
			_arrow.visible = true
			line_shown.emit(_label.text)
		_label.visible_characters = vis
	else:
		# Мигание ▼
		_blink += delta
		_arrow.visible = fmod(_blink, 0.8) < 0.5


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	accept_event()
	AudioBus.play("click")
	if _typing:
		# Докрутить строку сразу
		_label.visible_characters = -1
		_typing = false
		_arrow.visible = true
		line_shown.emit(_label.text)
		return
	# Следующая строка
	if not _lines.is_empty():
		_lines.pop_front()
	if _lines.is_empty():
		visible = false
		all_finished.emit()
	else:
		_start_line(String(_lines[0]))


func is_busy() -> bool:
	return visible
