class_name StatCalculator
extends RefCounted

## Centralized character statistic calculator combining ClassCatalog base stats
## (scaled gently by level) with equipped item bonuses.


const CLASS_GROWTH := {
	"warrior": {"hp_per_lv": 68, "sp_per_lv": 9,  "atk_per_lv": 4, "matk_per_lv": 1, "def_per_lv": 4, "mdef_per_lv": 2, "hp_regen": 4.0, "sp_regen": 2.8},
	"mage":    {"hp_per_lv": 36, "sp_per_lv": 28, "atk_per_lv": 1, "matk_per_lv": 5, "def_per_lv": 2, "mdef_per_lv": 4, "hp_regen": 2.0, "sp_regen": 7.0},
	"archer":  {"hp_per_lv": 46, "sp_per_lv": 14, "atk_per_lv": 4, "matk_per_lv": 2, "def_per_lv": 2, "mdef_per_lv": 2, "hp_regen": 2.6, "sp_regen": 4.2},
	"thief":   {"hp_per_lv": 44, "sp_per_lv": 13, "atk_per_lv": 4, "matk_per_lv": 2, "def_per_lv": 2, "mdef_per_lv": 2, "hp_regen": 2.6, "sp_regen": 4.0},
	"cleric":  {"hp_per_lv": 52, "sp_per_lv": 24, "atk_per_lv": 2, "matk_per_lv": 4, "def_per_lv": 3, "mdef_per_lv": 4, "hp_regen": 3.2, "sp_regen": 6.5},
}


static func compute_stats(class_id: String, level: int, equipped_items: Dictionary, allocated_primary: Dictionary = {}) -> Dictionary:
	var cid := class_id.to_lower()
	var cdef := ClassCatalog.get_class_def(cid)
	var raw_base: Dictionary = cdef.get("base_stats", {})
	var growth: Dictionary = CLASS_GROWTH.get(cid, CLASS_GROWTH["warrior"])
	var lv := clampi(level, 1, 100)
	var lv_bonus := lv - 1
	var str_bonus := maxi(0, int(allocated_primary.get("str", 0)))
	var agi_bonus := maxi(0, int(allocated_primary.get("agi", 0)))
	var vit_bonus := maxi(0, int(allocated_primary.get("vit", 0)))
	var int_bonus := maxi(0, int(allocated_primary.get("int", 0)))
	var dex_bonus := maxi(0, int(allocated_primary.get("dex", 0)))
	var luk_bonus := maxi(0, int(allocated_primary.get("luk", 0)))

	var base := {
		"hp": maxi(int(raw_base.get("hp", 100)) + lv_bonus * int(growth["hp_per_lv"]) + vit_bonus * 18 + str_bonus * 2, 1),
		"sp": maxi(int(raw_base.get("sp", 50)) + lv_bonus * int(growth["sp_per_lv"]) + int_bonus * 14 + dex_bonus * 2, 10),
		"hp_regen": float(growth["hp_regen"]) + float(lv_bonus) * 0.05,
		"sp_regen": float(growth["sp_regen"]) + float(lv_bonus) * 0.12,
		"attack": maxi(int(raw_base.get("str", 8)) + lv_bonus * int(growth.get("atk_per_lv", 3)) + str_bonus * 3 + dex_bonus, 1),
		"defense": maxi(int(raw_base.get("vit", 8)) + lv_bonus * int(growth.get("def_per_lv", 2)) + vit_bonus * 2 + int(floor(float(agi_bonus) / 2.0)), 0),
		"magic_attack": maxi(int(raw_base.get("int", 8)) + lv_bonus * int(growth.get("matk_per_lv", 3)) + int_bonus * 3 + dex_bonus, 1),
		"magic_defense": maxi(int(raw_base.get("int", 8)) + int(floor(float(raw_base.get("vit", 8)) / 2.0)) + lv_bonus * int(growth.get("mdef_per_lv", 2)) + int_bonus + int(floor(float(vit_bonus) / 2.0)), 0),
		"crit_rate": clampi(5 + int(floor(float(raw_base.get("dex", 8)) / 2.0)) + luk_bonus / 2 + agi_bonus / 4, 1, 75),
		"crit_damage": 150,
		"move_speed": 6,
	}

	var bonus := {
		"hp": 0, "sp": 0, "hp_regen": 0.0, "sp_regen": 0.0,
		"attack": 0, "defense": 0,
		"magic_attack": 0, "magic_defense": 0, "crit_rate": 0,
		"crit_damage": 0, "move_speed": 0,
	}

	for slot_name in equipped_items.keys():
		var val: Variant = equipped_items[slot_name]
		var item_id := str(val.get("item_id", "")) if val is Dictionary else str(val)
		var enh_lvl := int(val.get("enhancement_level", 0)) if val is Dictionary else 0
		var item := ItemCatalog.get_item(item_id)
		if item == null:
			continue
		var scaled_stats := EnhancementRules.compute_enhanced_stats(item.stats, enh_lvl)
		for k in bonus.keys():
			bonus[k] = int(bonus[k]) + maxi(int(scaled_stats.get(k, 0)), 0)

	var total := {}
	for k in base.keys():
		if k == "hp_regen" or k == "sp_regen":
			total[k] = maxf(float(base[k]) + float(bonus[k]), 0.0)
		else:
			total[k] = maxi(int(base[k]) + int(bonus[k]), 0)

	return {"base": base, "bonus": bonus, "total": total}
