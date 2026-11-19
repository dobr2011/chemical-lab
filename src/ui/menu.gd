## Menu — титульный экран (§3 Undertale-стиль): чёрный фон, янтарный заголовок,
## [ НОВАЯ СМЕНА ] и [ ВЫХОД ]. Управление только мышью.
class_name MenuScreen
extends Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	var hint := Label.new()
	hint.text = "▼"
	hint.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	hint.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	box.add_child(spacer)
	_add_btn(box, "[ НОВАЯ СМЕНА ]", _on_start, true)
	_add_btn(box, "[ ВЫХОД ]", _on_quit)
	var footer := Label.new()
	footer.text = "НТО РКИ 2026–2027 · демо · Godot 4.7.2 · Pixelify Sans (OFL)"
	footer.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	footer.add_theme_color_override("font_color", Color(0.45, 0.5, 0.55))
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -40
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(footer)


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


func _on_start() -> void:
	AudioBus.play("click")
	GameState.reset_all()
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_quit() -> void:
	AudioBus.play("click")
	get_tree().quit()
