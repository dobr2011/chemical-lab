## Тест 6 (высший уровень НТО): новый контент ТОЛЬКО через JSON (§8.6, §6.1).
## Мод: реагент «Люменит-Экстра» + продукт + рецепт в user://test_mod/.
extends TestBase

const MOD_DIR := "user://test_mod"


func _init() -> void:
	suite_name = "test_extension"


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func run() -> Dictionary:
	DirAccess.make_dir_recursive_absolute(MOD_DIR)
	_write(MOD_DIR + "/reagents.json", """[
		{"id":"r_lumenit_extra","name":"Люменит-Экстра","color":"#c8ff5a","ph":5.0,"reactivity":20,"stock_ml":40,"desc":"Тестовый реагент: добавлен только через JSON."}
	]""")
	_write(MOD_DIR + "/products.json", """[
		{"id":"p_extra","name":"Экстра-Эссенция","vessel":"microreactor","target_ph":6.0,"target_reactivity":10.0,"radius":1.0,"min_quality":60,"temp_window":[40,60],"pressure_window":null,"client_hint":"Проверка расширяемости."}
	]""")
	_write(MOD_DIR + "/recipes.json", """[
		{"product_id":"p_extra","variant":"main","steps":[{"reagent":"r_lumenit_extra","ml":30},{"reagent":"r_neitrozin","ml":30}],"mark_note":"Точка цели: (6.0, 10.0)."}
	]""")

	var db := make_db("res://data/")
	db.load_dir(MOD_DIR + "/", "merge")
	check(db.last_errors.is_empty(), "мод загрузился без ошибок: %s" % str(db.last_errors))
	check(db.has_reagent("r_lumenit_extra"), "новый реагент виден ядру")
	check(db.products.has("p_extra"), "новый продукт виден ядру")
	check(db.recipes_by_product.has("p_extra"), "новый рецепт виден ядру")
	check(db.reagents.size() == 11, "старые реагенты не потерялись (11)")
	check(db.products.size() == 7, "старые продукты не потерялись (7)")

	# Ядро считает новый контент: точный налив -> цель
	var mix := Mixture.new(100.0)
	mix.add("r_lumenit_extra", 30.0)
	mix.add("r_neitrozin", 30.0)
	var product: Dictionary = db.get_product("p_extra")
	var target := Vector2(float(product["target_ph"]), float(product["target_reactivity"]))
	var q1 := OrderEvaluator.q1_for(mix.point(db.reagents), target, float(product["radius"]))
	check(q1 > 0.98, "мод-рецепт попадает в свою цель (q1=%.3f)" % q1)
	var quality := OrderEvaluator.run_quality(q1, 1.0, 0.7, 0.3)
	check(quality >= 95, "мод-продукт даёт высокое качество (%d)" % quality)

	# Валидатор принял и окно нового продукта
	check(OrderEvaluator.base_window_for(product, "microreactor").size() == 2, "окно мод-продукта валидно")

	# Ссылки на старые данные из мода работают (Нейтрозин — базовый)
	check(String(db.main_recipe("p_extra")["steps"][1]["reagent"]) == "r_neitrozin", "мод ссылается на базовый реагент")
	return finish()
