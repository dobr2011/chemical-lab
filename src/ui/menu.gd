## Menu — титульный экран (§3 Undertale-стиль): чёрный фон, янтарный заголовок,
## [ПРОДОЛЖИТЬ] (если есть автосейв), [НОВАЯ СМЕНА], [ВЫХОД], громкость мышью.
class_name MenuScreen
extends Control

var _hint: Label
var _blink := 0.0


func _ready() -> void:
	# Корневой Control сцены не растягивается сам — задаём размер вьюпорта явно
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var title := Label.new()
	title.text = "CHEMICAL LAB"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", UITheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Одна комната. Смена 08:00–18:00. Точность решает."
	subtitle.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
	subtitle.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	_hint = Label.new()
	_hint.text = "▼"
	_hint.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	_hint.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	box.add_child(spacer)
	if GameState.has_save():
		_add_btn(box, "[ ПРОДОЛЖИТЬ СМЕНУ ]", _on_continue, true)
	_add_btn(box, "[ НОВАЯ СМЕНА ]", _on_start)
	_add_btn(box, "[ ВЫХОД ]", _on_quit)
	_add_volume(box)
	var footer := Label.new()
	footer.text = "НТО РКИ 2026–2027 · демо · Godot 4.7.2 · Pixelify Sans (OFL)"
	footer.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	footer.add_theme_color_override("font_color", Color(0.45, 0.5, 0.55))
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -40
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(footer)


func _process(delta: float) -> void:
	_blink += delta
	_hint.visible = fmod(_blink, 1.0) < 0.6


func _add_btn(root: Control, text: String, handler: Callable, accent := false) -> void:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	btn.add_theme_color_override("font_color", UITheme.ACCENT if accent else UITheme.TEXT_WARM)
	btn.add_theme_color_override("font_hover_color", UITheme.TEXT_WARM if accent else UITheme.ACCENT)
	btn.pressed.connect(handler)
	root.add_child(btn)


## Громкость мышью: слайдер + клик-превью.
func _add_volume(root: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = "ГРОМКОСТЬ"
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.master_volume
	slider.custom_minimum_size = Vector2(180, 24)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v: float) -> void:
		Settings.set_volume(v)
		AudioBus.play("blip")
	)
	row.add_child(slider)
	root.add_child(row)


func _on_continue() -> void:
	AudioBus.play("click")
	GameState.load_save()
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_start() -> void:
	AudioBus.play("click")
	GameState.reset_all()
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_quit() -> void:
	AudioBus.play("click")
	get_tree().quit()
