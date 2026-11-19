## OrderGen — генератор заказов для «бессрочной практики» (режим после дня 5).
## Детерминирован по номеру дня (seed): один и тот же день — одни и те же заказы.
## Контент только из data: продукты/реагенты/рецепты/клиенты/правила приходят извне.
class_name OrderGen
extends RefCounted


## Сгенерировать заказы дня. Запрещённый реагент (с шансом 25%) всегда берётся
## из реагентов, которых НЕТ в основных рецептах продукта — заказ остаётся выполнимым.
static func generate(day: int, products: Dictionary, reagents: Dictionary, recipes_by_product: Dictionary, clients: Array, rules: Dictionary, shift_count: int, quality_bonus: int) -> Array:
	var cfg: Dictionary = rules.get("endless", {})
	var ids := products.keys()
	if ids.is_empty() or clients.is_empty() or reagents.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(day) * 7919 + 13
	var count := 1 + rng.randi_range(0, 2)
	var base_q := int(cfg.get("min_quality_base", 60.0))
	var step_q := int(cfg.get("min_quality_step", 2.0))
	var cap_q := int(cfg.get("min_quality_cap", 90.0))
	var base_reward := float(cfg.get("reward_base", 150.0))
	var rand_reward := float(cfg.get("reward_rand", 100.0))
	var first_day := int(cfg.get("first_day", 6.0))
	var reagent_ids := reagents.keys()
	var out: Array = []
	for i: int in count:
		var pid := String(ids[rng.randi_range(0, ids.size() - 1)])
		var product: Dictionary = products.get(pid, {})
		var min_quality := clampi(base_q + (day - first_day) * step_q, 50, cap_q)
		min_quality = mini(min_quality + quality_bonus * shift_count, 95)
		var reward := base_reward + rand_reward * rng.randf() + float(product.get("min_quality", 60)) * 2.0
		var forbid := ""
		if rng.randf() < 0.25:
			forbid = _pick_forbid(rng, reagent_ids, pid, recipes_by_product)
		out.append({
			"id": "e%d_o%d" % [day, i + 1],
			"client": String(clients[rng.randi_range(0, clients.size() - 1)]),
			"product_id": pid,
			"qty": 1,
			"min_quality": min_quality,
			"reward": snappedf(reward, 1.0),
			"forbid_reagent": forbid,
			"status": "offered",
			"quality": 0,
		})
	return out


## Реагент, которого нет в основных рецептах продукта (запрет выполним через альтернативы/состав).
static func _pick_forbid(rng: RandomNumberGenerator, reagent_ids: Array, product_id: String, recipes_by_product: Dictionary) -> String:
	var used := {}
	for rec: Dictionary in recipes_by_product.get(product_id, []):
		for st: Dictionary in rec["steps"]:
			used[String(st["reagent"])] = true
	var candidates: Array = []
	for rid: Variant in reagent_ids:
		if not used.has(String(rid)):
			candidates.append(String(rid))
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]
