## BottleButton — бутыль реагента на рабочем столе (§4.3): зажатие ЛКМ = налив.
## Показывает имя, цвет и остаток; «МУТНЫЙ» помечает испорченную партию (день 4).
class_name BottleButton
extends Button

signal hold_started(reagent_id: String)
signal hold_ended(reagent_id: String)

var reagent_id := ""
var _held := false
var _name_txt := ""
var _contaminated := false


func setup(id: String, reagent: Dictionary, stock: float, contaminated: bool) -> void:
	reagent_id = id
	_name_txt = String(reagent.get("name", id))
	_contaminated = contaminated
	# Подсказка: свойства реагента на карте спектра (фидбек: «где написано,
	# сколько кислотности добавляет элемент»)
	tooltip_text = "%s\npH %.1f (кислотность) · реактивность %+.0f\nТочка смеси = среднее по налитым мл." % [
		String(reagent.get("desc", "")), float(reagent.get("ph", 7.0)), float(reagent.get("reactivity", 0.0)),
	]
	var c := Color.html(String(reagent.get("color", "#ffffff"))) if Color.html_is_valid(String(reagent.get("color", ""))) else Color.WHITE
	add_theme_color_override("font_color", UITheme.DANGER if contaminated else c)
	add_theme_color_override("font_hover_color", Color.WHITE)
	focus_mode = Control.FOCUS_NONE
	_apply_text(stock)


## Обновить остаток БЕЗ пересоздания кнопки (иначе теряется захват release —
## звук налива зависал, фидбек плейтеста).
func update_stock(stock: float) -> void:
	_apply_text(stock)


func _apply_text(stock: float) -> void:
	var name_txt := _name_txt
	if _contaminated:
		name_txt += "\nМУТНЫЙ!"
	text = "%s\n%.1f мл" % [name_txt, stock]
	disabled = stock <= 0.001


func _exit_tree() -> void:
	_held = false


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


func _process(_delta: float) -> void:
	if is_hovered():
		queue_redraw()  # пульсация капли-«души» у активной бутыли


## «Душа»-курсор (§3): жёлтая капля у активной бутыли.
func _draw() -> void:
	if not is_hovered() or disabled:
		return
	var bob := sin(Time.get_ticks_msec() / 300.0) * 1.5
	var cx := 14.0
	var cy := size.y * 0.5 + bob
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - 16), Vector2(cx + 5, cy - 7), Vector2(cx - 5, cy - 7)
	]), UITheme.ACCENT)
	draw_circle(Vector2(cx, cy), 6.0, UITheme.ACCENT)
	draw_circle(Vector2(cx - 2, cy - 3), 2.0, Color(1, 1, 0.85, 0.8))
