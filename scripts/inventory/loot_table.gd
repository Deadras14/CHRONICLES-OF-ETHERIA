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
	{"item_id": "egg_elite_pet", "chance": 0.04, "min_qty": 1, "max_qty": 1},
	{"item_id": "wpn_excalibur_legendary", "chance": 0.05, "min_qty": 1, "max_qty": 1},
]

const TABLE_COMMON_MONSTER := [
	{"item_id": "potion_health_minor", "chance": 0.35, "min_qty": 1, "max_qty": 2},
	{"item_id": "potion_mana_minor", "chance": 0.25, "min_qty": 1, "max_qty": 1},
	{"item_id": "mat_iron_ore", "chance": 0.30, "min_qty": 1, "max_qty": 2},
	{"item_id": "egg_meadow_pet", "chance": 0.004, "min_qty": 1, "max_qty": 1},
]

const TABLE_STRONG_MONSTER := [
	{"item_id": "potion_health_minor", "chance": 0.50, "min_qty": 1, "max_qty": 2},
	{"item_id": "mat_iron_ore", "chance": 0.45, "min_qty": 1, "max_qty": 3},
	{"item_id": "mat_enhance_stone", "chance": 0.22, "min_qty": 1, "max_qty": 2},
	{"item_id": "egg_forest_pet", "chance": 0.012, "min_qty": 1, "max_qty": 1},
]

const TABLE_ELITE_MONSTER := [
	{"item_id": "mat_enhance_stone", "chance": 0.70, "min_qty": 1, "max_qty": 3},
	{"item_id": "mat_protect_stone", "chance": 0.14, "min_qty": 1, "max_qty": 1},
	{"item_id": "acc_frontier_ring", "chance": 0.12, "min_qty": 1, "max_qty": 1},
	{"item_id": "egg_elite_pet", "chance": 0.035, "min_qty": 1, "max_qty": 1},
]

const TABLE_FIELD_MVP_MONSTER := [
	{"item_id": "mat_enhance_stone", "chance": 1.0, "min_qty": 3, "max_qty": 6},
	{"item_id": "mat_protect_stone", "chance": 0.45, "min_qty": 1, "max_qty": 2},
	{"item_id": "mat_lucky_charm", "chance": 0.35, "min_qty": 1, "max_qty": 2},
	{"item_id": "egg_boss_aether_pet", "chance": 0.08, "min_qty": 1, "max_qty": 1},
	{"item_id": "wpn_excalibur_legendary", "chance": 0.04, "min_qty": 1, "max_qty": 1},
]


static func roll_monster_loot(monster_level: int, category: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var cat := category.to_lower().strip_edges()
	var table: Array = TABLE_COMMON_MONSTER
	var zeny_mult := 1.0
	match cat:
		"strong", "rare":
			table = TABLE_STRONG_MONSTER
			zeny_mult = 1.8
		"elite":
			table = TABLE_ELITE_MONSTER
			zeny_mult = 3.2
		"mini_boss", "miniboss":
			table = TABLE_ELITE_BOSS_REWARDS
			zeny_mult = 5.5
		"boss", "field_mvp":
			table = TABLE_FIELD_MVP_MONSTER
			zeny_mult = 12.0
		_:
			table = TABLE_COMMON_MONSTER
			zeny_mult = 1.0
	var base_zeny := int(round(float(8 + maxi(monster_level, 1) * 5) * zeny_mult))
	var zeny := r.randi_range(maxi(1, int(floor(base_zeny * 0.8))), maxi(2, int(ceil(base_zeny * 1.2))))
	return {
		"zeny": zeny,
		"drops": roll_drops(table, r),
	}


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
