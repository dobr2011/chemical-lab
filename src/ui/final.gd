## FinalOverlay — финальная карточка демо (§2.2): «КОНЕЦ ДЕМОВЕРСИИ» +
## статистика недели. Рестарт или выход — мышью.
class_name FinalOverlay
extends Control

var _stats: Label
var title_label: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_box_style(Color.BLACK, UITheme.ACCENT))
	box.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	inner.custom_minimum_size = Vector2(620, 0)
	panel.add_child(inner)
	var title := Label.new()
	title_label = title
	title.text = "КОНЕЦ ДЕМОВЕРСИИ"
	title.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	title.add_theme_color_override("font_color", UITheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(title)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
	_stats.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(_stats)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	box.add_child(btn_row)
	_add_btn(btn_row, "[ БЕССРОЧНАЯ ПРАКТИКА ]", _on_endless, true)
	_add_btn(btn_row, "[ НАЧАТЬ СМЕНУ ЗАНОВО ]", _on_restart)
	_add_btn(btn_row, "[ ВЫХОД ]", _on_quit)


func _add_btn(root: Control, text: String, handler: Callable, accent := false) -> void:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
	btn.add_theme_color_override("font_color", UITheme.ACCENT if accent else UITheme.TEXT_WARM)
	btn.add_theme_color_override("font_hover_color", UITheme.TEXT_WARM if accent else UITheme.ACCENT)
	btn.pressed.connect(handler)
	root.add_child(btn)


func show_card() -> void:
	AudioBus.play("doomer")
	var s: Dictionary = GameState.stats
	_stats.text = "Лаборант: %s\nДней отработано: %d · Заработано: %d ₽\nЗаказов: %d закрыто / %d провалено · Увольнений: %d\nНачальству на заметку: прогресс ради прогресса — не прогресс." % [
		GameState.worker_name(), int(s["days_played"]), int(float(s["money"])),
		int(s["orders_done"]), int(s["orders_failed"]), int(s["fired_count"]),
	]
	visible = true


func _on_endless() -> void:
	AudioBus.play("success")
	GameState.start_endless()
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_restart() -> void:
	AudioBus.play("click")
	GameState.reset_all()
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_quit() -> void:
	AudioBus.play("click")
	get_tree().quit()
