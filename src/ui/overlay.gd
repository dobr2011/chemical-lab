## OverlayPanel — база полноэкранных «окон приборов» поверх комнаты (§5).
## Тёмная подложка + панель с Undertale-рамкой + кнопка [x]. Закрытие — мышью.
class_name OverlayPanel
extends Control

signal closed

var panel_size := Vector2(1000, 560)
var panel: PanelContainer
var body: Control
var title := ""
var title_label: Label
var dismissible := true
var backdrop := UITheme.DIM


func _ready() -> void:
	add_to_group("overlay")  # туториал прячет указатель, пока открыт любой оверлей
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# Подложка затемнения
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = backdrop
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	# Панель
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", UITheme.make_pixel_panel(18))
	add_child(panel)
	body = VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	panel.custom_minimum_size = panel_size
	_build_body(body)
	_place_panel()


func _place_panel() -> void:
	# Центрирование вручную: anchors после FullRect у родителя
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -panel_size.x / 2.0
	panel.offset_right = panel_size.x / 2.0
	panel.offset_top = -panel_size.y / 2.0
	panel.offset_bottom = panel_size.y / 2.0


## Переопределяется в наследниках: наполнение панели.
func _build_body(_root: VBoxContainer) -> void:
	pass


## Стандартный заголовок + [x] справа. Возвращает строку заголовка.
func add_header(root: VBoxContainer, p_title: String) -> void:
	title = p_title
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var marker := Label.new()
	marker.text = "▼"
	marker.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	marker.add_theme_color_override("font_color", UITheme.ACCENT)
	head.add_child(marker)
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	lbl.add_theme_color_override("font_color", UITheme.ACCENT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl)
	title_label = lbl
	root.add_child(head)
	if not dismissible:
		return
	var close := Button.new()
	close.text = "✕"
	close.tooltip_text = "Закрыть"
	close.custom_minimum_size = Vector2(42, 36)
	close.flat = true
	close.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_BIG)
	close.add_theme_color_override("font_color", UITheme.TEXT_WARM)
	close.add_theme_color_override("font_hover_color", UITheme.DANGER)
	close.focus_mode = Control.FOCUS_ALL
	close.pressed.connect(close_panel)
	head.add_child(close)


func add_button(root: Control, text: String, on_pressed: Callable, accent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text.trim_prefix("[ ").trim_suffix(" ]")
	match btn.text:
		"СЛИТЬ":
			btn.text = "↓  " + btn.text
		"ГОТОВО":
			btn.text = "✓  " + btn.text
		"ОТМЕНА":
			btn.text = "↶  " + btn.text
		"ОТПРАВИТЬ ПНЕВМОПОЧТОЙ":
			btn.text = "→  " + btn.text
	btn.focus_mode = Control.FOCUS_ALL
	var color := UITheme.ACCENT if accent else UITheme.TEXT_WARM
	btn.add_theme_color_override("font_color", color)
	btn.add_theme_color_override("font_hover_color", UITheme.ACCENT if not accent else UITheme.TEXT_WARM)
	btn.add_theme_font_size_override("font_size", UITheme.FONT_SIZE)
	btn.custom_minimum_size.y = 38
	if accent:
		UITheme.tint_action(btn, color)
	btn.pressed.connect(func() -> void:
		AudioBus.play("click")
		on_pressed.call()
	)
	root.add_child(btn)
	return btn


func add_label(root: Control, text: String, size: int = UITheme.FONT_SIZE, color: Color = UITheme.TEXT_WARM) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(lbl)
	return lbl


func open() -> void:
	visible = true
	_refresh()
	queue_redraw()


func close_panel() -> void:
	visible = false
	closed.emit()


## Переопределяется: обновление содержимого при каждом открытии.
func _refresh() -> void:
	pass
