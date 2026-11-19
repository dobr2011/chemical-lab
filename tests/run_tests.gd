## Прогон всех тестов (NIGHT_PLAN §8): код выхода 0 = успех.
## Запуск: Godot --headless --path . -s res://tests/run_tests.gd
## Сторожевой таймер гарантирует выход даже при падении сюиты.
extends SceneTree

const SUITES := [
	"res://tests/test_data.gd",
	"res://tests/test_mixture.gd",
	"res://tests/test_evaluator.gd",
	"res://tests/test_day.gd",
	"res://tests/test_robustness.gd",
	"res://tests/test_extension.gd",
]

var _index := 0
var _total_failed := 0
var _total_passed := 0


func _init() -> void:
	_arm_watchdog()
	process_frame.connect(_run_next, CONNECT_ONE_SHOT)


func _arm_watchdog() -> void:
	var watchdog := create_timer(25.0)
	watchdog.timeout.connect(func() -> void:
		print("WATCHDOG: 25 с истекли — принудительный выход (тесты зависли)")
		quit(2)
	)


func _run_next() -> void:
	if _index >= SUITES.size():
		return _finish()
	var path: String = SUITES[_index]
	_index += 1
	var script: Variant = load(path)
	if script == null or not (script is GDScript) or not (script as GDScript).can_instantiate():
		print("[FAIL] сюита не загрузилась: %s" % path)
		_total_failed += 1
		return _next()
	var suite: RefCounted = (script as GDScript).new()
	var res: Dictionary = suite.run()
	var status := "OK" if int(res["failed"]) == 0 else "FAIL"
	print("[%s] %s — проверок %d, ошибок %d" % [status, res["name"], int(res["passed"]), int(res["failed"])])
	_total_failed += int(res["failed"])
	_total_passed += int(res["passed"])
	_next()


func _next() -> void:
	process_frame.connect(_run_next, CONNECT_ONE_SHOT)


func _finish() -> void:
	print("=== Итого: %d проверок, %d ошибок ===" % [_total_passed, _total_failed])
	quit(0 if _total_failed == 0 else 1)
