## Тест 5 (средний уровень НТО): битые JSON -> ошибки логируются, игра не падает (§8.5).
extends TestBase

const BAD_DIR := "user://test_bad"


func _init() -> void:
	suite_name = "test_robustness"


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func run() -> Dictionary:
	DirAccess.make_dir_recursive_absolute(BAD_DIR)
	# Синтаксически битый файл
	_write(BAD_DIR + "/broken.json", "{not json at all")
	# Реагент без имени (ошибка поля) + корректный реагент рядом
	_write(BAD_DIR + "/reagents.json", """[
		{"id":"r_good","name":"Добрый Реагент","color":"#ffffff","ph":7.0,"reactivity":0,"stock_ml":50,"desc":"ок"},
		{"id":"r_noname","ph":3.0,"reactivity":10,"stock_ml":10}
	]""")
	# Продукт-микрореактор без temp_window -> пропуск; валидный автоклав рядом
	_write(BAD_DIR + "/products.json", """[
		{"id":"p_bad","name":"Плохой","vessel":"microreactor","target_ph":7.0,"target_reactivity":0,"radius":1.0,"min_quality":60},
		{"id":"p_ok","name":"Хороший","vessel":"autoclave","target_ph":7.0,"target_reactivity":0,"radius":1.0,"min_quality":60,"pressure_window":[1,2]}
	]""")
	# Рецепт с неизвестным реагентом -> пропуск; валидный рядом
	_write(BAD_DIR + "/recipes.json", """[
		{"product_id":"p_ok","steps":[{"reagent":"r_good","ml":50}]},
		{"product_id":"p_ok","steps":[{"reagent":"r_ghost","ml":10}]}
	]""")
	# Заказ на несуществующий продукт
	_write(BAD_DIR + "/orders_day9.json", """{"day":9,"orders":[{"id":"x","client":"Кто-то","product_id":"p_ghost","qty":1,"min_quality":60,"reward":100}]}""")

	var db := make_db(BAD_DIR + "/")
	check(db.last_errors.size() >= 3, "ошибки залогированы (%d)" % db.last_errors.size())

	# Игра не упала и валидные элементы доступны
	check(db.reagents.has("r_good"), "валидный реагент загрузился")
	check(db.products.has("p_ok"), "валидный продукт загрузился")
	check(not db.products.has("p_bad"), "битый продукт пропущен")
	check(db.recipes.size() == 1, "валидный рецепт загрузился, битый пропущен (%d)" % db.recipes.size())
	check(db.day_data(9).is_empty() == false, "день 9 не рухнул")

	# Классическая версия данных по-прежнему чистая
	var db_main := make_db("res://data/")
	check(db_main.last_errors.is_empty(), "основные данные не тронуты битыми")
	check(db_main.reagents.size() == 10, "основные реагенты на месте")

	# Полностью отсутствующая папка — тоже не падение: пустая БД + ошибка в журнале
	var db_missing := make_db("user://no_such_dir_zzz/")
	check(db_missing.reagents.is_empty(), "нет папки — БД пустая, не падение")
	check(db_missing.last_errors.size() >= 1, "ошибка отсутствующей папки записана")
	return finish()
