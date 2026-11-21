## Базовый класс тестов: счётчики проверок и check().
class_name TestBase
extends RefCounted

var suite_name := "test"
var passed := 0
var failed := 0
var fixtures: Array[Node] = []


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL[%s]: %s" % [suite_name, msg])
		print("  FAIL: ", msg)


## Создать свежий DB-инстанс и загрузить папку (без автолоадов — headless-safe).
func make_db(dir: String = "res://data/", mode: String = "reset") -> Node:
	var db: Node = load("res://src/autoload/db.gd").new()
	fixtures.append(db)
	db.load_dir(dir, mode)
	return db


func finish() -> Dictionary:
	for db in fixtures:
		db.free()
	fixtures.clear()
	return {"name": suite_name, "passed": passed, "failed": failed}
