class_name LootTable
extends RefCounted

## Reusable loot drop table with probability, quantity ranges, and rarity weighting.

const TABLE_TRAINING_REWARDS := [
	{"item_id": "potion_health_minor", "chance": 0.85, "min_qty": 1, "max_qty": 2},
	{"item_id": "potion_mana_minor", "chance": 0.65, "min_qty": 1, "max_qty": 2},
	{"item_id": "mat_iron_ore", "chance": 0.50, "min_qty": 1, "max_qty": 3},
	{"item_id": "mat_enhance_stone", "chance": 0.25, "min_qty": 1, "max_qty": 2},
	{"item_id": "acc_frontier_ring", "chance": 0.12, "min_qty": 1, "max_qty": 1},
]

const TABLE_ELITE_BOSS_REWARDS := [
	{"item_id": "mat_enhance_stone", "chance": 0.90, "min_qty": 2, "max_qty": 4},
	{"item_id": "mat_protect_stone", "chance": 0.22, "min_qty": 1, "max_qty": 1},
	{"item_id": "mat_lucky_charm", "chance": 0.18, "min_qty": 1, "max_qty": 1},
	{"item_id": "wpn_excalibur_legendary", "chance": 0.05, "min_qty": 1, "max_qty": 1},
]


static func roll_drops(entries: Array, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var drops: Array[Dictionary] = []
	for e in entries:
		var item_id := str(e.get("item_id", ""))
		if ItemCatalog.get_item(item_id) == null:
			continue
		var chance := clampf(float(e.get("chance", 1.0)), 0.0, 1.0)
		if r.randf() <= chance:
			var min_q := maxi(int(e.get("min_qty", 1)), 1)
			var max_q := maxi(int(e.get("max_qty", min_q)), min_q)
			drops.append({"item_id": item_id, "quantity": r.randi_range(min_q, max_q)})
	return drops
