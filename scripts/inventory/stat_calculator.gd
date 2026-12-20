class_name StatCalculator
extends RefCounted

## Centralized character statistic calculator combining ClassCatalog base stats
## (scaled gently by level) with equipped item bonuses.


static func compute_stats(class_id: String, level: int, equipped_items: Dictionary) -> Dictionary:
	var cdef := ClassCatalog.get_class_def(class_id.to_lower())
	var raw_base: Dictionary = cdef.get("base_stats", {})
	var lv := clampi(level, 1, 100)
	var lv_bonus := lv - 1

	var base := {
		"hp": maxi(int(raw_base.get("hp", 100)) + lv_bonus * 12, 1),
		"sp": maxi(int(raw_base.get("sp", 50)) + lv_bonus * 5, 0),
		"attack": maxi(int(raw_base.get("str", 8)) + lv_bonus * 2, 1),
		"defense": maxi(int(raw_base.get("vit", 8)) + lv_bonus * 2, 0),
		"magic_attack": maxi(int(raw_base.get("int", 8)) + lv_bonus * 2, 1),
		"magic_defense": maxi(int(raw_base.get("int", 8)) + int(raw_base.get("vit", 8)) / 2 + lv_bonus, 0),
		"crit_rate": clampi(5 + int(raw_base.get("dex", 8)) / 2, 1, 75),
		"crit_damage": 150,
		"move_speed": 6,
	}

	var bonus := {
		"hp": 0, "sp": 0, "attack": 0, "defense": 0,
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
		total[k] = maxi(int(base[k]) + int(bonus[k]), 0)

	return {"base": base, "bonus": bonus, "total": total}
