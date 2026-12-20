class_name ProfessionCatalog
extends RefCounted

## Single source of truth for Chronicles of Etheria's 4 professions, 5 ranks,
## gathering node definitions, and Blacksmithing / Alchemy crafting recipes.

const MAX_RANK_INDEX := 4

const RANKS := [
	{"index": 0, "name": "Novice", "required_xp": 0},
	{"index": 1, "name": "Apprentice", "required_xp": 100},
	{"index": 2, "name": "Journeyman", "required_xp": 300},
	{"index": 3, "name": "Expert", "required_xp": 700},
	{"index": 4, "name": "Master", "required_xp": 1400},
]

const PROFESSIONS := {
	"mining": {
		"id": "mining",
		"name": "Mining",
		"description": "Extract copper, iron, silver, and gold ores from mineral veins across Etheria.",
		"icon_path": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/sword.png",
		"color": Color(0.75, 0.82, 0.92),
	},
	"herbalism": {
		"id": "herbalism",
		"name": "Herbalism",
		"description": "Harvest healing herbs, medicinal plants, and Veilbloom flora for alchemy.",
		"icon_path": "res://assets/ui/skill_icons/cleric/heal.png",
		"color": Color(0.38, 0.88, 0.48),
	},
	"blacksmithing": {
		"id": "blacksmithing",
		"name": "Blacksmithing",
		"description": "Smelt ores and forge weapons, shields, armor, and enhancement stones at an anvil.",
		"icon_path": "res://assets/ui/skill_icons/warrior/power_strike.png",
		"color": Color(0.95, 0.65, 0.25),
	},
	"alchemy": {
		"id": "alchemy",
		"name": "Alchemy",
		"description": "Brew restorative potions and transmute enhancement charms at an alchemy table.",
		"icon_path": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/potion_red.png",
		"color": Color(0.72, 0.42, 0.98),
	},
}

const GATHERING_NODES := [
	{
		"node_id": "node_copper_1", "name": "Copper Vein", "profession_id": "mining",
		"resource_item_id": "mat_copper_ore", "required_rank": 0, "min_yield": 1, "max_yield": 2,
		"xp_reward": 25, "respawn_sec": 15.0, "gather_sec": 1.6, "pos": Vector3(-18.0, 0.0, -18.0),
		"tint": Color(0.78, 0.46, 0.24),
	},
	{
		"node_id": "node_copper_2", "name": "Copper Vein", "profession_id": "mining",
		"resource_item_id": "mat_copper_ore", "required_rank": 0, "min_yield": 1, "max_yield": 2,
		"xp_reward": 25, "respawn_sec": 15.0, "gather_sec": 1.6, "pos": Vector3(20.0, 0.0, -20.0),
		"tint": Color(0.78, 0.46, 0.24),
	},
	{
		"node_id": "node_iron_1", "name": "Highland Iron Vein", "profession_id": "mining",
		"resource_item_id": "mat_iron_ore", "required_rank": 1, "min_yield": 1, "max_yield": 2,
		"xp_reward": 40, "respawn_sec": 20.0, "gather_sec": 2.0, "pos": Vector3(-28.0, 0.0, -28.0),
		"tint": Color(0.55, 0.62, 0.72),
	},
	{
		"node_id": "node_silver_1", "name": "Moonlight Silver Vein", "profession_id": "mining",
		"resource_item_id": "mat_silver_ore", "required_rank": 2, "min_yield": 1, "max_yield": 2,
		"xp_reward": 65, "respawn_sec": 30.0, "gather_sec": 2.2, "pos": Vector3(30.0, 0.0, -32.0),
		"tint": Color(0.82, 0.90, 1.0),
	},
	{
		"node_id": "node_gold_1", "name": "Sunfire Gold Vein", "profession_id": "mining",
		"resource_item_id": "mat_gold_ore", "required_rank": 3, "min_yield": 1, "max_yield": 1,
		"xp_reward": 100, "respawn_sec": 45.0, "gather_sec": 2.5, "pos": Vector3(36.0, 0.0, -48.0),
		"tint": Color(1.0, 0.82, 0.24),
	},
	{
		"node_id": "node_herb_healing_1", "name": "Healing Herb Patch", "profession_id": "herbalism",
		"resource_item_id": "mat_healing_herb", "required_rank": 0, "min_yield": 1, "max_yield": 2,
		"xp_reward": 25, "respawn_sec": 15.0, "gather_sec": 1.4, "pos": Vector3(-14.0, 0.0, 18.0),
		"tint": Color(0.28, 0.86, 0.42),
	},
	{
		"node_id": "node_herb_healing_2", "name": "Healing Herb Patch", "profession_id": "herbalism",
		"resource_item_id": "mat_healing_herb", "required_rank": 0, "min_yield": 1, "max_yield": 2,
		"xp_reward": 25, "respawn_sec": 15.0, "gather_sec": 1.4, "pos": Vector3(16.0, 0.0, 22.0),
		"tint": Color(0.28, 0.86, 0.42),
	},
	{
		"node_id": "node_herb_medicinal_1", "name": "Sunleaf Medicinal Bush", "profession_id": "herbalism",
		"resource_item_id": "mat_medicinal_plant", "required_rank": 1, "min_yield": 1, "max_yield": 2,
		"xp_reward": 40, "respawn_sec": 20.0, "gather_sec": 1.8, "pos": Vector3(-26.0, 0.0, 28.0),
		"tint": Color(0.65, 0.92, 0.32),
	},
	{
		"node_id": "node_herb_magic_1", "name": "Veilbloom Magical Herb", "profession_id": "herbalism",
		"resource_item_id": "mat_magical_herb", "required_rank": 2, "min_yield": 1, "max_yield": 2,
		"xp_reward": 70, "respawn_sec": 30.0, "gather_sec": 2.2, "pos": Vector3(-32.0, 0.0, -48.0),
		"tint": Color(0.45, 0.72, 1.0),
	},
]

const RECIPES := [
	{
		"recipe_id": "rec_copper_ingot", "name": "Smelt Copper Ingot",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 0, "required_level": 1,
		"materials": [{"item_id": "mat_copper_ore", "quantity": 2}],
		"output_item_id": "mat_copper_ingot", "output_quantity": 1,
		"xp_reward": 20, "duration_sec": 1.0,
	},
	{
		"recipe_id": "rec_iron_sword", "name": "Forge Asteria Iron Sword",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 0, "required_level": 1,
		"materials": [{"item_id": "mat_copper_ingot", "quantity": 1}, {"item_id": "mat_iron_ore", "quantity": 2}],
		"output_item_id": "wpn_iron_sword", "output_quantity": 1,
		"xp_reward": 35, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_oak_shield", "name": "Forge Garrison Kite Shield",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 1, "required_level": 1,
		"materials": [{"item_id": "mat_copper_ingot", "quantity": 2}, {"item_id": "mat_iron_ore", "quantity": 2}],
		"output_item_id": "off_oak_shield", "output_quantity": 1,
		"xp_reward": 50, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_iron_helm", "name": "Forge Vanguard Helm",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 1, "required_level": 1,
		"materials": [{"item_id": "mat_copper_ingot", "quantity": 1}, {"item_id": "mat_iron_ore", "quantity": 3}],
		"output_item_id": "arm_iron_helm", "output_quantity": 1,
		"xp_reward": 55, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_iron_boots", "name": "Forge Asteria Greaves",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 1, "required_level": 1,
		"materials": [{"item_id": "mat_copper_ingot", "quantity": 2}, {"item_id": "mat_iron_ore", "quantity": 2}],
		"output_item_id": "arm_iron_boots", "output_quantity": 1,
		"xp_reward": 55, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_frontier_chest", "name": "Forge Frontier Brigandine",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 2, "required_level": 2,
		"materials": [{"item_id": "mat_iron_ore", "quantity": 4}, {"item_id": "mat_silver_ore", "quantity": 2}],
		"output_item_id": "arm_frontier_chest", "output_quantity": 1,
		"xp_reward": 85, "duration_sec": 2.0,
	},
	{
		"recipe_id": "rec_enhance_stone", "name": "Refine Enhancement Stone",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 2, "required_level": 1,
		"materials": [{"item_id": "mat_silver_ore", "quantity": 2}, {"item_id": "mat_magical_herb", "quantity": 1}],
		"output_item_id": "mat_enhance_stone", "output_quantity": 1,
		"xp_reward": 75, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_dawn_greatsword", "name": "Forge Dawnbreaker Greatsword",
		"profession_id": "blacksmithing", "station_id": "blacksmith",
		"required_rank": 3, "required_level": 3,
		"materials": [{"item_id": "mat_silver_ore", "quantity": 4}, {"item_id": "mat_gold_ore", "quantity": 2}, {"item_id": "mat_enhance_stone", "quantity": 1}],
		"output_item_id": "wpn_dawn_greatsword", "output_quantity": 1,
		"xp_reward": 140, "duration_sec": 2.5,
	},
	{
		"recipe_id": "rec_health_potion", "name": "Brew Health Potion",
		"profession_id": "alchemy", "station_id": "alchemy",
		"required_rank": 0, "required_level": 1,
		"materials": [{"item_id": "mat_healing_herb", "quantity": 2}],
		"output_item_id": "potion_health_minor", "output_quantity": 1,
		"xp_reward": 25, "duration_sec": 1.0,
	},
	{
		"recipe_id": "rec_mana_potion", "name": "Brew Mana Potion",
		"profession_id": "alchemy", "station_id": "alchemy",
		"required_rank": 0, "required_level": 1,
		"materials": [{"item_id": "mat_healing_herb", "quantity": 1}, {"item_id": "mat_magical_herb", "quantity": 1}],
		"output_item_id": "potion_mana_minor", "output_quantity": 1,
		"xp_reward": 30, "duration_sec": 1.0,
	},
	{
		"recipe_id": "rec_recovery_potion", "name": "Brew Recovery Potion",
		"profession_id": "alchemy", "station_id": "alchemy",
		"required_rank": 1, "required_level": 1,
		"materials": [{"item_id": "mat_healing_herb", "quantity": 2}, {"item_id": "mat_medicinal_plant", "quantity": 2}],
		"output_item_id": "potion_recovery_basic", "output_quantity": 1,
		"xp_reward": 50, "duration_sec": 1.5,
	},
	{
		"recipe_id": "rec_lucky_charm", "name": "Transmute Lucky Charm",
		"profession_id": "alchemy", "station_id": "alchemy",
		"required_rank": 3, "required_level": 1,
		"materials": [{"item_id": "mat_gold_ore", "quantity": 1}, {"item_id": "mat_magical_herb", "quantity": 3}],
		"output_item_id": "mat_lucky_charm", "output_quantity": 1,
		"xp_reward": 120, "duration_sec": 2.0,
	},
]


static func get_rank_name(rank_index: int) -> String:
	var idx := clampi(rank_index, 0, MAX_RANK_INDEX)
	return str(RANKS[idx]["name"])


static func compute_rank_from_xp(xp: int) -> int:
	var rank := 0
	for r in RANKS:
		if xp >= int(r["required_xp"]):
			rank = int(r["index"])
	return rank


static func get_next_rank_xp(rank_index: int) -> int:
	if rank_index >= MAX_RANK_INDEX:
		return int(RANKS[MAX_RANK_INDEX]["required_xp"])
	return int(RANKS[rank_index + 1]["required_xp"])


static func get_node_def(node_id: String) -> Dictionary:
	for nd in GATHERING_NODES:
		if str(nd["node_id"]) == node_id:
			return nd
	return {}


static func get_recipe(recipe_id: String) -> Dictionary:
	for r in RECIPES:
		if str(r["recipe_id"]) == recipe_id:
			return r
	return {}


static func get_recipes_for_station(station_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RECIPES:
		if str(r["station_id"]) == station_id:
			out.append(r)
	return out


static func get_recipes_for_profession(profession_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RECIPES:
		if str(r["profession_id"]) == profession_id:
			out.append(r)
	return out
