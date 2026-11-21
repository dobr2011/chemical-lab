## UpgradeOverlay — награда за день с репутацией ≥80 (§4.6): апгрейд на выбор.
## Улучшения меняют возможности, но клиенты становятся строже (+5 кач., радиус ×0.85).
class_name UpgradeOverlay
extends OverlayPanel

signal chosen(upgrade_id: String)
signal refused

var _cards: VBoxContainer


func _init() -> void:
	dismissible = false
	panel_size = Vector2(720, 440)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ПРЕМИЯ: ОБНОВЛЕНИЕ ОБОРУДОВАНИЯ")
	add_label(root, "Начальство довольно (репутация ≥80). Выберите одно улучшение — но клиенты станут строже: качество +5, радиус допуска ×0.85.", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	_cards = VBoxContainer.new()
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 10)
	root.add_child(_cards)


func show_upgrade() -> void:
	for c: Node in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	# Вариант 1: следующий уровень посуды
	var next_level: Dictionary = DB.flask_levels.get(int(GameState.equipment_level) + 1, {})
	if not next_level.is_empty():
		_add_option(String(next_level["name"]), "Дрожь сопла ×%.2f. Точнее налив." % float(next_level["jitter_mult"]), "flask2")
	# Вариант 2: автодозатор
	if not DB.autodoser.is_empty() and not GameState.autodoser_unlocked:
		var ad := DB.autodoser
		_add_option(String(ad.get("name", "Автодозатор")), "%d заряд(а) в день. Доливает точно по рецепту." % int(ad.get("charges_per_day", 1)), "autodoser")
	add_button(_cards, "[ ОТКАЗАТЬСЯ ]", func() -> void: refused.emit())
	open()


func _add_option(option_name: String, description: String, upgrade_id: String) -> void:
	var card := PanelContainer.new()
	var style := UITheme.make_box_style(UITheme.PANEL, UITheme.EDGE)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	_cards.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	add_label(details, option_name)
	add_label(details, description, UITheme.FONT_SIZE_SMALL, UITheme.MUTED)
	var choose := add_button(row, "ВЗЯТЬ " + option_name, func() -> void: _pick(upgrade_id), true)
	choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _pick(id: String) -> void:
	chosen.emit(id)
