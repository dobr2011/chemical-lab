## Палитра и базовая Theme для всей игры (NIGHT_PLAN §3, Undertale-принципы).
## Все цвета — константы; художник позже подменит плейсхолдеры, палитра остаётся.
class_name UITheme
extends RefCounted


# --- Палитра (§3) ---
const ROOM_BG := Color("#0a0e14")          # фон комнаты
const PANEL := Color("#141820")
const PANEL_LIGHT := Color("#222732")
const TEXT_WARM := Color("#e8e4d8")        # тёплый текст
const ACCENT := Color("#ffb454")           # янтарный акцент
const TERMINAL_GREEN := Color("#7ddb5a")   # кислотно-зелёный (терминал)
const DANGER := Color("#ff5a5a")           # опасность
const LIQ_CYAN := Color("#49c5c5")         # жидкости
const LIQ_PURPLE := Color("#b07adf")
const LIQ_YELLOW := Color("#ffd94a")
const LIQ_PINK := Color("#ff8ab0")
const LIQ_WHITE := Color("#f2f7ff")
const WINDOW := Color("#15171d")
const EDGE := Color("#77818b")
const MUTED := Color("#aab6c0")
const DIM := Color("#080b12a8")
const DEVICE_DIM := Color("#06070bea")

const FONT_PATH := "res://assets/fonts/interface-font.tres"
const PIXEL_FONT := preload(FONT_PATH)
const FONT_SIZE := 24                      # базовый кегль пиксельного шрифта
const FONT_SIZE_SMALL := 18
const FONT_SIZE_BIG := 30
const BORDER_W := 2                        # рамка в стиле Undertale 3-4 px
const DIALOG_SIZE := Vector2(620, 84)

const SFX_PATHS := {
	"blip": "res://assets/sfx/recorded/text-click.wav",
	"click": "res://assets/sfx/recorded/mouse-click.wav",
	"pour": "res://assets/sfx/recorded/pour.wav",
	"bubble": "res://assets/sfx/recorded/bubble.wav",
	"success": "res://assets/sfx/recorded/bell.wav",
	"alarm": "res://assets/sfx/recorded/alarm.wav",
	"doomer": "res://assets/sfx/recorded/door.wav",
	"reactor_boil": "res://assets/sfx/recorded/reactor-boil.wav",
	"autoclave_steam": "res://assets/sfx/recorded/autoclave-steam.wav",
	"autoclave_vent": "res://assets/sfx/recorded/autoclave-vent.wav",
	"pneumo": "res://assets/sfx/recorded/pneumo.wav",
}


## Единый Undertale-бокс: чёрный фон, светлая рамка заданной толщины.
static func make_box_style(bg: Color = Color.BLACK, border: Color = TEXT_WARM) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(BORDER_W)
	style.anti_aliasing = false
	style.set_content_margin_all(14)
	return style


## Панель без рамки (для HUD-полос и подложек).
static func make_flat_style(bg: Color = PANEL) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_content_margin_all(8)
	style.anti_aliasing = false
	return style


static var _frame_texture: ImageTexture


## Растягиваемая двойная рамка со ступенчатыми углами.
static func make_pixel_panel(margin: float = 14.0) -> StyleBoxTexture:
	if _frame_texture == null:
		var frame := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
		_draw_frame_layer(frame, 0, Color("#080a0e"))
		_draw_frame_layer(frame, 2, Color("#adb3b8"))
		_draw_frame_layer(frame, 4, Color("#252e37"))
		_draw_frame_layer(frame, 6, Color("#626c76"))
		_draw_frame_layer(frame, 7, WINDOW)
		_frame_texture = ImageTexture.create_from_image(frame)
	var style := StyleBoxTexture.new()
	style.texture = _frame_texture
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 10)
	style.set_content_margin_all(margin)
	return style


static func _draw_frame_layer(frame: Image, inset: int, color: Color) -> void:
	var span := frame.get_width() - inset * 2
	frame.fill_rect(Rect2i(inset + 2, inset, span - 4, span), color)
	frame.fill_rect(Rect2i(inset, inset + 2, span, span - 4), color)
	frame.set_pixel(inset + 1, inset + 1, color)
	frame.set_pixel(inset + span - 2, inset + 1, color)
	frame.set_pixel(inset + 1, inset + span - 2, color)
	frame.set_pixel(inset + span - 2, inset + span - 2, color)


static func tint_action(button: Button, color: Color) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var amount := 0.24 if state == &"hover" else (0.10 if state == &"pressed" else 0.15)
		var box := make_box_style(WINDOW.lerp(color, amount), color.darkened(0.15))
		box.set_content_margin_all(7)
		button.add_theme_stylebox_override(state, box)
		button.add_theme_color_override(StringName("font_color" if state == &"normal" else "font_%s_color" % state), color)
	button.add_theme_color_override("font_focus_color", color)


static func reagent_color(reagent: Dictionary) -> Color:
	return Color.from_string(String(reagent.get("color", "")), Color.WHITE)


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = PIXEL_FONT
	theme.default_font_size = FONT_SIZE
	theme.set_color(&"font_color", &"Label", TEXT_WARM)
	theme.set_color(&"font_color", &"Button", TEXT_WARM)
	theme.set_color(&"font_hover_color", &"Button", TEXT_WARM)
	theme.set_color(&"font_pressed_color", &"Button", TEXT_WARM)
	theme.set_color(&"font_focus_color", &"Button", TEXT_WARM)
	theme.set_color(&"font_disabled_color", &"Button", MUTED)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var color := PANEL_LIGHT
		if state == &"hover":
			color = Color("#353e49")
		elif state == &"pressed":
			color = Color("#293039")
		elif state == &"disabled":
			color = PANEL
		var button := make_flat_style(color)
		button.border_color = Color("#576472") if state != &"disabled" else Color("#36404b")
		button.set_border_width_all(1)
		button.border_width_bottom = 2
		button.content_margin_left = 12.0
		button.content_margin_right = 12.0
		button.content_margin_top = 5.0
		button.content_margin_bottom = 5.0
		theme.set_stylebox(state, &"Button", button)
	theme.set_stylebox(&"focus", &"Button", make_box_style(Color.TRANSPARENT, ACCENT))
	var track := make_box_style(PANEL_LIGHT, EDGE)
	track.set_content_margin_all(6)
	theme.set_stylebox(&"slider", &"HSlider", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = WINDOW.lerp(ACCENT, 0.34)
	theme.set_stylebox(&"grabber_area", &"HSlider", fill)
	var active_fill := fill.duplicate() as StyleBoxFlat
	active_fill.bg_color = ACCENT
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", active_fill)
	theme.set_icon(&"grabber", &"HSlider", _slider_thumb(TEXT_WARM))
	theme.set_icon(&"grabber_highlight", &"HSlider", _slider_thumb(ACCENT))
	theme.set_icon(&"grabber_disabled", &"HSlider", _slider_thumb(EDGE))
	return theme


static func _slider_thumb(color: Color) -> ImageTexture:
	var thumb := Image.create_empty(12, 30, false, Image.FORMAT_RGBA8)
	thumb.fill_rect(Rect2i(1, 1, 10, 28), ROOM_BG)
	thumb.fill_rect(Rect2i(3, 3, 6, 24), color)
	return ImageTexture.create_from_image(thumb)


## Убедиться, что шрифт на месте; вызывать один раз (например, из Room).
static func font_available() -> bool:
	return ResourceLoader.exists(FONT_PATH)
