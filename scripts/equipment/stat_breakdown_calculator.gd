class_name StatBreakdownCalculator
extends RefCounted
## Authoritative Stat Breakdown Calculator separating:
## Base + Allocated Primary Stats + Equipment + Enhancement + Set Bonuses + Pet/Buffs = Final.
## Prevents double counting and stays aligned with StatCalculator & EnhancementRules.

const EQUIPMENT_SETS := {
	"set_dragon_knight": {
		"name": "Dragon Knight's Bulwark",
		"tiers": [
			{"pieces": 2, "label": "2pc: +120 HP, +18 DEF", "stats": {"hp": 120, "defense": 18}},
			{"pieces": 4, "label": "4pc: +15 STR, +12 VIT", "stats": {"str": 15, "vit": 12}},
			{"pieces": 6, "label": "6pc: +260 HP, +35 ATK", "stats": {"hp": 260, "attack": 35}},
		],
	},
	"set_celestial_mage": {
		"name": "Celestial Arcanist Vestments",
		"tiers": [
			{"pieces": 2, "label": "2pc: +90 SP, +22 MATK", "stats": {"sp": 90, "magic_attack": 22}},
			{"pieces": 4, "label": "4pc: +16 INT, +12 MDEF", "stats": {"int": 16, "magic_defense": 12}},
			{"pieces": 6, "label": "6pc: +180 SP, +40 MATK", "stats": {"sp": 180, "magic_attack": 40}},
		],
	},
	"set_verdant_ranger": {
		"name": "Verdant Ranger's Garb",
		"tiers": [
			{"pieces": 2, "label": "2pc: +14 DEX, +8% Crit", "stats": {"dex": 14, "crit_rate": 8}},
			{"pieces": 4, "label": "4pc: +14 AGI, +20 ATK", "stats": {"agi": 14, "attack": 20}},
			{"pieces": 6, "label": "6pc: +15% Crit DMG, +32 ATK", "stats": {"crit_damage": 15, "attack": 32}},
		],
	},
}

const PRIMARY_KEYS := ["str", "agi", "vit", "int", "dex", "luk"]
const COMBAT_KEYS := ["hp", "sp", "attack", "magic_attack", "defense", "magic_defense", "accuracy", "evasion", "crit_rate", "crit_damage", "attack_speed", "move_speed"]


static func compute_full_breakdown(
	class_id: String,
	base_level: int,
	allocated_primary: Dictionary,
	equipped: Dictionary,
	pet_bonuses: Dictionary = {},
	temp_buffs: Dictionary = {}
) -> Dictionary:
	var cid := class_id.to_lower()
	var cdef := ClassCatalog.get_class_def(cid)
	var raw_base: Dictionary = cdef.get("base_stats", {})

	var base_primary := {}
	var equip_primary := {}
	var enh_primary := {}
	var set_primary := {}
	var buff_primary := {}
	for k in PRIMARY_KEYS:
		base_primary[k] = int(raw_base.get(k, 8)) + int(allocated_primary.get(k, 0))
		equip_primary[k] = 0
		enh_primary[k] = 0
		set_primary[k] = 0
		buff_primary[k] = int(pet_bonuses.get(k, 0)) + int(temp_buffs.get(k, 0))

	var equip_combat := {}
	var enh_combat := {}
	var set_combat := {}
	var buff_combat := {}
	for k in COMBAT_KEYS:
		equip_combat[k] = 0
		enh_combat[k] = 0
		set_combat[k] = 0
		buff_combat[k] = int(pet_bonuses.get(k, 0)) + int(temp_buffs.get(k, 0))

	var set_counts := {}
	for slot_name in equipped.keys():
		var val: Variant = equipped[slot_name]
		var item_id := str(val.get("item_id", "")) if val is Dictionary else str(val)
		var enh_lvl := clampi(int(val.get("enhancement_level", 0)) if val is Dictionary else 0, 0, 10)
		var raw_stats: Dictionary = {}
		var set_id := ""
		var armor_def := EquipmentAppearanceManager.get_armor_def(item_id)
		if not armor_def.is_empty():
			raw_stats = armor_def.get("stats", {})
			set_id = str(armor_def.get("set_id", ""))
		else:
			var it := ItemCatalog.get_item(item_id)
			if it != null:
				raw_stats = it.stats
		if not set_id.is_empty():
			set_counts[set_id] = int(set_counts.get(set_id, 0)) + 1

		var enhanced_stats := EnhancementRules.compute_enhanced_stats(raw_stats, enh_lvl)
		for k in raw_stats.keys():
			var base_v := int(raw_stats[k])
			var enh_v := maxi(0, int(enhanced_stats.get(k, base_v)) - base_v)
			if PRIMARY_KEYS.has(k):
				equip_primary[k] = int(equip_primary[k]) + base_v
				enh_primary[k] = int(enh_primary[k]) + enh_v
			elif COMBAT_KEYS.has(k):
				equip_combat[k] = int(equip_combat[k]) + base_v
				enh_combat[k] = int(enh_combat[k]) + enh_v

	# Active Set Bonuses (ONLY for sets with >= required equipped pieces)
	var active_sets: Array[Dictionary] = []
	for sid in set_counts.keys():
		var cnt := int(set_counts[sid])
		var sdef: Dictionary = EQUIPMENT_SETS.get(sid, {})
		if sdef.is_empty():
			continue
		var unlocked_labels: Array[String] = []
		for tier in sdef["tiers"]:
			if cnt >= int(tier["pieces"]):
				unlocked_labels.append(str(tier["label"]))
				var tstats: Dictionary = tier["stats"]
				for k in tstats.keys():
					if PRIMARY_KEYS.has(k):
						set_primary[k] = int(set_primary[k]) + int(tstats[k])
					elif COMBAT_KEYS.has(k):
						set_combat[k] = int(set_combat[k]) + int(tstats[k])
		active_sets.append({"set_id": sid, "name": sdef["name"], "equipped_count": cnt, "active_bonuses": unlocked_labels})

	var total_primary := {}
	for k in PRIMARY_KEYS:
		total_primary[k] = int(base_primary[k]) + int(equip_primary[k]) + int(enh_primary[k]) + int(set_primary[k]) + int(buff_primary[k])

	# Derive base combat stats using the EXACT SAME authoritative class growth curve as StatCalculator
	# so Character Profile and Gameplay HUD are 100% synchronized at every level (Lv1 through Lv100).
	var lv := clampi(base_level, 1, 100)
	var lv_bonus := lv - 1
	var growth: Dictionary = StatCalculator.CLASS_GROWTH.get(cid, StatCalculator.CLASS_GROWTH["warrior"])
	var alloc_str := int(allocated_primary.get("str", 0))
	var alloc_agi := int(allocated_primary.get("agi", 0))
	var alloc_vit := int(allocated_primary.get("vit", 0))
	var alloc_int := int(allocated_primary.get("int", 0))
	var alloc_dex := int(allocated_primary.get("dex", 0))
	var alloc_luk := int(allocated_primary.get("luk", 0))

	var base_combat := {
		"hp": maxi(int(raw_base.get("hp", 100)) + lv_bonus * int(growth["hp_per_lv"]) + alloc_vit * 18 + alloc_str * 2, 1),
		"sp": maxi(int(raw_base.get("sp", 50)) + lv_bonus * int(growth["sp_per_lv"]) + alloc_int * 14 + alloc_dex * 2, 10),
		"attack": maxi(int(raw_base.get("str", 8)) + lv_bonus * int(growth.get("atk_per_lv", 3)) + alloc_str * 3 + alloc_dex, 1),
		"magic_attack": maxi(int(raw_base.get("int", 8)) + lv_bonus * int(growth.get("matk_per_lv", 3)) + alloc_int * 3 + alloc_dex, 1),
		"defense": maxi(int(raw_base.get("vit", 8)) + lv_bonus * int(growth.get("def_per_lv", 2)) + alloc_vit * 2 + int(floor(float(alloc_agi) / 2.0)), 0),
		"magic_defense": maxi(int(raw_base.get("int", 8)) + int(floor(float(raw_base.get("vit", 8)) / 2.0)) + lv_bonus * int(growth.get("mdef_per_lv", 2)) + alloc_int + alloc_vit, 0),
		"accuracy": 85 + lv + int(total_primary["dex"]) * 2 + int(floor(float(total_primary["luk"]) / 2.0)),
		"evasion": 10 + int(total_primary["agi"]) * 2,
		"crit_rate": clampi(5 + int(floor(float(total_primary["dex"]) / 2.0)) + int(floor(float(total_primary["luk"]) / 2.0)), 1, 80),
		"crit_damage": 150,
		"attack_speed": clampi(100 + int(total_primary["agi"]) * 2 + int(floor(float(total_primary["dex"]) / 2.0)), 100, 195),
		"move_speed": 6,
	}

	var total_combat := {}
	for k in COMBAT_KEYS:
		total_combat[k] = int(base_combat[k]) + int(equip_combat[k]) + int(enh_combat[k]) + int(set_combat[k]) + int(buff_combat[k])

	var bp := int(total_combat["hp"]) / 5 + int(total_combat["attack"]) * 4 + int(total_combat["magic_attack"]) * 4 + int(total_combat["defense"]) * 3 + int(total_combat["magic_defense"]) * 3 + int(total_combat["crit_rate"]) * 6
	return {
		"primary": {
			"base": base_primary, "equipment": equip_primary, "enhancement": enh_primary,
			"set": set_primary, "buff": buff_primary, "total": total_primary,
		},
		"combat": {
			"base": base_combat, "equipment": equip_combat, "enhancement": enh_combat,
			"set": set_combat, "buff": buff_combat, "total": total_combat,
		},
		"active_sets": active_sets,
		"battle_power": bp,
	}
