## BottleButton — бутыль реагента на рабочем столе (§4.3): зажатие ЛКМ = налив.
## Показывает имя, цвет и остаток; «МУТНЫЙ» помечает испорченную партию (день 4).
class_name BottleButton
extends Button

signal hold_started(reagent_id: String)
signal hold_ended(reagent_id: String)

var reagent_id := ""
var _held := false


func setup(id: String, reagent: Dictionary, stock: float, contaminated: bool) -> void:
	reagent_id = id
	var name_txt := String(reagent.get("name", id))
	if contaminated:
		name_txt += "\nМУТНЫЙ!"
	text = "%s\n%.1f мл" % [name_txt, stock]
	disabled = stock <= 0.001
	focus_mode = Control.FOCUS_NONE
	tooltip_text = String(reagent.get("desc", ""))
	var c := Color.html(String(reagent.get("color", "#ffffff"))) if Color.html_is_valid(String(reagent.get("color", ""))) else Color.WHITE
	add_theme_color_override("font_color", UITheme.DANGER if contaminated else c)
	add_theme_color_override("font_hover_color", Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and not _held:
		_held = true
		hold_started.emit(reagent_id)
	elif not mb.pressed and _held:
		_held = false
		hold_ended.emit(reagent_id)
