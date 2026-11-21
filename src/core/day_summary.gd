## DaySummary — сборка сводки дня (§4.10) из состояния DayRunner.
## Непринятые заказы −5 репутации каждый, открытые — провал −20 (§4.2, §4.5).
class_name DaySummary
extends RefCounted


static func build(runner: DayRunner) -> Dictionary:
	var rep_start := runner.morning_rep
	var unaccepted := runner.offered_count()
	if unaccepted > 0:
		runner.reputation += int(runner._rule("reputation.reject_order", -5.0)) * unaccepted
	var open_fail := 0
	for o: Dictionary in runner.orders:
		if String(o["status"]) == "taken":
			o["status"] = "failed"
			open_fail += 1
			runner.failed_orders += 1
			runner.log.append({"text": "%s: заказ %s не закрыт до конца смены." % [String(o["client"]), String(o["id"])], "kind": "fail", "order_id": String(o["id"]), "passed": false, "quality": 0})
	if open_fail > 0:
		runner.reputation += int(runner._rule("reputation.fail_order", -20.0)) * open_fail
	runner.reputation = clampi(runner.reputation, int(runner._rule("fail_rep_floor", 0.0)), 100)
	# Простой — тоже нарушение (фидбек плейтеста): ни заказа, ни капли за смену.
	var idle := runner.closed_orders == 0 and runner.pour_sessions == 0
	var warning := runner.reputation < int(runner._rule("reputation.warning_below", 40.0)) or idle
	var fired := warning and (runner.warnings_in + 1 >= int(runner._rule("reputation.fired_after_warnings", 2.0)))
	var upgrade_ready := runner.reputation >= int(runner._rule("reputation.upgrade_above", 80.0)) and not fired
	var result_key := "fired" if fired else ("fail" if (open_fail > 0 or runner.failed_orders > 0 or warning or unaccepted > 0) else "ok")
	var lines: Array = []
	for entry: Dictionary in runner.log:
		lines.append(entry)
	return {
		"day": runner.day,
		"rep_start": rep_start,
		"rep_end": runner.reputation,
		"rep_delta": runner.reputation - rep_start,
		"warning": warning,
		"idle": idle,
		"fired": fired,
		"upgrade_ready": upgrade_ready,
		"result_key": result_key,
		"lines": lines,
		"money": runner.money,
		"time_spent_min": runner.spent_min(),
		"book_reads": runner.book_reads,
		"unaccepted": unaccepted,
		"closed_orders": runner.closed_orders,
		"failed_orders": runner.failed_orders,
		"leftover": runner.stocks.duplicate(true),
	}
