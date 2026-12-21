class_name ItemData
extends Resource

@export var item_id: String = ""
@export var item_name: String = ""
@export var description: String = ""
@export var category: String = "misc" # consumable, weapon, armor, accessory, material, quest, misc
@export var rarity: String = "common" # common, uncommon, rare, epic, legendary, mythic
@export var min_level: int = 1
@export var max_stack: int = 1
@export var equip_slot: String = "" # main_hand, off_hand, head, chest, legs, hands, feet, necklace, ring_1, ring_2
@export var allowed_classes: Array[String] = []
@export var stats: Dictionary = {}
@export var heal_hp: int = 0
@export var heal_sp: int = 0
@export var icon_path: String = ""
@export var visual_meshes: Array[String] = [] # Verified KayKit handslot mesh names if supported


static func from_dict(d: Dictionary) -> ItemData:
	var it := ItemData.new()
	it.item_id = str(d.get("item_id", ""))
	it.item_name = str(d.get("item_name", ""))
	it.description = str(d.get("description", ""))
	it.category = str(d.get("category", "misc"))
	it.rarity = str(d.get("rarity", "common"))
	it.min_level = maxi(int(d.get("min_level", 1)), 1)
	it.max_stack = maxi(int(d.get("max_stack", 1)), 1)
	it.equip_slot = str(d.get("equip_slot", ""))
	for c in d.get("allowed_classes", []):
		it.allowed_classes.append(str(c))
	it.stats = d.get("stats", {}).duplicate()
	it.heal_hp = maxi(int(d.get("heal_hp", 0)), 0)
	it.heal_sp = maxi(int(d.get("heal_sp", 0)), 0)
	it.icon_path = str(d.get("icon_path", ""))
	for vm in d.get("visual_meshes", []):
		it.visual_meshes.append(str(vm))
	return it


func format_stats_summary() -> String:
	var parts: Array[String] = []
	var labels := {
		"hp": "HP", "sp": "MP", "attack": "ATK", "magic_attack": "MATK",
		"defense": "DEF", "magic_defense": "MDEF", "accuracy": "ACC",
		"evasion": "EVA", "crit_rate": "Crit%", "crit_damage": "CritDMG%",
		"attack_speed": "ASPD%", "move_speed": "SPD",
		"str": "STR", "agi": "AGI", "vit": "VIT", "int": "INT", "dex": "DEX", "luk": "LUK",
	}
	for k in stats.keys():
		var val := int(stats[k])
		if val != 0:
			var lbl := str(labels.get(str(k), str(k).to_upper()))
			parts.append("%s +%d" % [lbl, val])
	if heal_hp > 0:
		parts.append("Restores %d HP" % heal_hp)
	if heal_sp > 0:
		parts.append("Restores %d MP" % heal_sp)
	if parts.is_empty():
		return "No combat stat bonuses"
	return ", ".join(parts)
