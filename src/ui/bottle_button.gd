## BottleButton — бутыль реагента на рабочем столе (§4.3): клик открывает
## окошко «сколько налить» (фидбек плейтеста: точный налив руками невозможен).
## Показывает имя, цвет, остаток; «МУТНЫЙ» помечает испорченную партию (день 4).
class_name BottleButton
extends Button

signal pour_requested(reagent_id: String)

var reagent_id := ""
var _name_txt := ""
var _contaminated := false


func setup(id: String, reagent: Dictionary, stock: float, contaminated: bool) -> void:
	reagent_id = id
	_name_txt = String(reagent.get("name", id))
	_contaminated = contaminated
	# Подсказка: свойства реагента на карте спектра («где написано, сколько
	# кислотности добавляет элемент»)
	tooltip_text = "%s\npH %.1f (кислотность) · реактивность %+.0f\nТочка смеси = среднее по налитым мл." % [
		String(reagent.get("desc", "")), float(reagent.get("ph", 7.0)), float(reagent.get("reactivity", 0.0)),
	]
	var c := UITheme.reagent_color(reagent)
	var text_color := c.lightened(0.45) if c.srgb_to_linear().get_luminance() < 0.25 else c
	add_theme_color_override("font_color", text_color)
	add_theme_color_override("font_hover_color", text_color.lightened(0.18))
	add_theme_color_override("font_focus_color", text_color)
	add_theme_color_override("font_pressed_color", text_color)
	focus_mode = Control.FOCUS_ALL
	var img := Image.create(16, 20, false, Image.FORMAT_RGBA8)
	var ink := Color("#202631")
	var glass := Color("#a9c5c2")
	img.fill_rect(Rect2i(5, 1, 6, 3), ink)
	img.fill_rect(Rect2i(6, 1, 4, 2), Color("#b3a68e"))
	img.fill_rect(Rect2i(5, 4, 6, 4), ink)
	img.fill_rect(Rect2i(6, 4, 4, 5), glass)
	img.fill_rect(Rect2i(4, 7, 8, 12), ink)
	img.fill_rect(Rect2i(3, 9, 10, 8), ink)
	img.fill_rect(Rect2i(5, 8, 6, 10), glass)
	img.fill_rect(Rect2i(4, 9, 8, 8), glass)
	img.fill_rect(Rect2i(5, 11, 6, 6), c.darkened(0.28))
	img.fill_rect(Rect2i(5, 11, 6, 1), c.lightened(0.42))
	img.fill_rect(Rect2i(4, 9, 1, 7), Color("#e2ead8"))
	img.fill_rect(Rect2i(6, 13, 4, 3), Color("#e2d7b9"))
	img.set_pixel(7, 14, Color("#827969"))
	img.resize(32, 40, Image.INTERPOLATE_NEAREST)
	icon = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_constant_override("icon_max_width", 32)
	_apply_text(stock)


## Обновить остаток БЕЗ пересоздания кнопки.
func update_stock(stock: float) -> void:
	_apply_text(stock)


func _apply_text(stock: float) -> void:
	var name_txt := _name_txt
	if _contaminated:
		name_txt += "\nМУТНЫЙ!"
	text = "%s\n%.1f мл" % [name_txt, stock]
	disabled = stock <= 0.001
