## UpgradeOverlay — награда за день с репутацией ≥80 (§4.6): апгрейд на выбор.
## Улучшения меняют возможности, но клиенты становятся строже (+5 кач., радиус ×0.85).
class_name UpgradeOverlay
extends OverlayPanel

signal chosen(upgrade_id: String)
signal refused

var _cards: VBoxContainer


func _init() -> void:
	panel_size = Vector2(720, 440)


func _build_body(root: VBoxContainer) -> void:
	add_header(root, "ПРЕМИЯ: ОБНОВЛЕНИЕ ОБОРУДОВАНИЯ")
	add_label(root, "Начальство довольно (репутация ≥80). Выберите одно улучшение — но клиенты станут строже: качество +5, радиус допуска ×0.85.", UITheme.FONT_SIZE_SMALL, Color(0.7, 0.75, 0.8))
	_cards = VBoxContainer.new()
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_cards)


func show_upgrade() -> void:
	for c: Node in _cards.get_children():
		c.queue_free()
	# Вариант 1: следующий уровень посуды
	var next_level: Dictionary = DB.flask_levels.get(int(GameState.equipment_level) + 1, {})
	if not next_level.is_empty():
		var flask_row := HBoxContainer.new()
		var info := add_label(flask_row, "%s — дрожь сопла ×%s (точнее налив)" % [next_level["name"], "%.2f" % float(next_level["jitter_mult"])], UITheme.FONT_SIZE)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards.add_child(flask_row)
		add_button(_cards, "[ ВЗЯТЬ %s ]" % String(next_level["name"]), func() -> void: _pick("flask2"))
	# Вариант 2: автодозатор
	if not DB.autodoser.is_empty():
		var ad := DB.autodoser
		var ad_row := HBoxContainer.new()
		var ad_info := add_label(ad_row, "%s — %d заряд(а) в день: долить точно до цели по рецепту" % [ad.get("name", "Автодозатор"), int(ad.get("charges_per_day", 1))], UITheme.FONT_SIZE)
		ad_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards.add_child(ad_row)
		add_button(_cards, "[ ВЗЯТЬ %s ]" % String(ad.get("name", "Автодозатор")), func() -> void: _pick("autodoser"))
	add_button(_cards, "[ ОТКАЗАТЬСЯ ]", func() -> void: refused.emit())
	open()


func _pick(id: String) -> void:
	chosen.emit(id)
