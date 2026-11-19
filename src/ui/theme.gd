## Палитра и базовая Theme для всей игры (NIGHT_PLAN §3, Undertale-принципы).
## Все цвета — константы; художник позже подменит плейсхолдеры, палитра остаётся.
class_name UITheme
extends RefCounted


# --- Палитра (§3) ---
const ROOM_BG := Color("#0a0e14")          # фон комнаты
const PANEL := Color("#101820")            # панели
const PANEL_LIGHT := Color("#182230")      # чуть светлее (hover)
const TEXT_WARM := Color("#e8e4d8")        # тёплый текст
const ACCENT := Color("#ffb454")           # янтарный акцент
const TERMINAL_GREEN := Color("#7ddb5a")   # кислотно-зелёный (терминал)
const DANGER := Color("#ff5a5a")           # опасность
const LIQ_CYAN := Color("#49c5c5")         # жидкости
const LIQ_PURPLE := Color("#b07adf")
const LIQ_YELLOW := Color("#ffd94a")
const LIQ_PINK := Color("#ff8ab0")
const LIQ_WHITE := Color("#f2f7ff")

const FONT_PATH := "res://assets/fonts/PixelifySans.ttf"
const FONT_SIZE := 24                      # базовый кегль пиксельного шрифта
const FONT_SIZE_SMALL := 18
const FONT_SIZE_BIG := 32
const BORDER_W := 4                        # рамка в стиле Undertale 3-4 px
const DIALOG_SIZE := Vector2(580, 140)     # диалоговое окно

const SFX_PATHS := {
	"blip": "res://assets/sfx/blip.wav",
	"click": "res://assets/sfx/click.wav",
	"pour": "res://assets/sfx/pour.wav",
	"bubble": "res://assets/sfx/bubble.wav",
	"success": "res://assets/sfx/success.wav",
	"alarm": "res://assets/sfx/alarm.wav",
	"doomer": "res://assets/sfx/doomer.wav",
}


## Единый Undertale-бокс: чёрный фон, светлая рамка заданной толщины.
static func make_box_style(bg: Color = Color.BLACK, border: Color = TEXT_WARM) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(BORDER_W)
	style.set_content_margin_all(14)
	return style


## Панель без рамки (для HUD-полос и подложек).
static func make_flat_style(bg: Color = PANEL) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_content_margin_all(8)
	return style


## Базовая тема: пиксельный шрифт (если скачан) + размеры.
## Шрифт может отсутствовать — тогда дефолт Godot (кириллицу поддерживает).
static func build() -> Theme:
	var theme := Theme.new()
	var font: Font = load(FONT_PATH)
	if font is Font:
		theme.default_font = font
	theme.default_font_size = FONT_SIZE
	return theme


## Убедиться, что шрифт на месте; вызывать один раз (например, из Room).
static func font_available() -> bool:
	return ResourceLoader.exists(FONT_PATH)
