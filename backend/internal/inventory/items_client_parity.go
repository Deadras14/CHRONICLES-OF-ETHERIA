package inventory

// Code generated from the Godot client ItemCatalog (scripts/inventory/item_catalog.gd).
// Adds server-side definitions for every client item that the backend did not already define,
// so the server can validate equip/use/enhance for all items the game can actually grant.
// Existing backend definitions are never overridden.

func init() {
	for _, d := range clientParityItems {
		if _, exists := ItemCatalog[d.ID]; !exists {
			ItemCatalog[d.ID] = d
		}
	}
	ValidEquipSlots["belt"] = true
	ValidEquipSlots["cape"] = true
}

var clientParityItems = []ItemDef{
	{ID: "potion_health_minor", Name: "Minor HP Potion", Category: "consumable", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 45, HealSP: 0},
	{ID: "item_stat_reset_scroll", Name: "Stat Reset Scroll", Category: "consumable", Rarity: "epic", MinLevel: 1, MaxStack: 20, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "item_skill_reset_scroll", Name: "Skill Reset Scroll", Category: "consumable", Rarity: "epic", MinLevel: 1, MaxStack: 20, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "potion_hp_lesser", Name: "Lesser HP Potion", Category: "consumable", Rarity: "uncommon", MinLevel: 5, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 120, HealSP: 0},
	{ID: "potion_hp_greater", Name: "Greater HP Potion", Category: "consumable", Rarity: "rare", MinLevel: 15, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 260, HealSP: 0},
	{ID: "potion_hp_superior", Name: "Superior HP Potion", Category: "consumable", Rarity: "epic", MinLevel: 35, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 520, HealSP: 0},
	{ID: "potion_hp_legendary", Name: "Legendary HP Potion", Category: "consumable", Rarity: "legendary", MinLevel: 60, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 1000, HealSP: 0},
	{ID: "potion_mana_minor", Name: "Minor MP Potion", Category: "consumable", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 35},
	{ID: "potion_mp_lesser", Name: "Lesser MP Potion", Category: "consumable", Rarity: "uncommon", MinLevel: 5, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 85},
	{ID: "potion_mp_greater", Name: "Greater MP Potion", Category: "consumable", Rarity: "rare", MinLevel: 15, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 180},
	{ID: "potion_mp_superior", Name: "Superior MP Potion", Category: "consumable", Rarity: "epic", MinLevel: 35, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 340},
	{ID: "potion_mp_legendary", Name: "Legendary MP Potion", Category: "consumable", Rarity: "legendary", MinLevel: 60, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 650},
	{ID: "mat_ether_crystal", Name: "Ether Crystal", Category: "material", Rarity: "rare", MinLevel: 1, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_monster_core", Name: "Ancient Monster Core", Category: "material", Rarity: "epic", MinLevel: 5, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_enchanted_wood", Name: "Enchanted Wood", Category: "material", Rarity: "rare", MinLevel: 5, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_weapon_stone", Name: "Weapon Enhancement Stone", Category: "material", Rarity: "epic", MinLevel: 1, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_armor_stone", Name: "Armor Enhancement Stone", Category: "material", Rarity: "epic", MinLevel: 1, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "potion_recovery_basic", Name: "Basic Recovery Potion", Category: "consumable", Rarity: "uncommon", MinLevel: 1, MaxStack: 10, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 40, HealSP: 30},
	{ID: "wpn_iron_sword", Name: "Asteria Iron Sword", Category: "weapon", Rarity: "common", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"}, Stats: map[string]int{"attack": 12, "crit_rate": 2}, HealHP: 0, HealSP: 0},
	{ID: "wpn_dawn_greatsword", Name: "Dawnbreaker Greatsword", Category: "weapon", Rarity: "rare", MinLevel: 3, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"}, Stats: map[string]int{"attack": 26, "crit_damage": 15, "hp": 25}, HealHP: 0, HealSP: 0},
	{ID: "off_oak_shield", Name: "Garrison Kite Shield", Category: "armor", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"warrior", "cleric"}, Stats: map[string]int{"defense": 14, "hp": 20}, HealHP: 0, HealSP: 0},
	{ID: "wpn_apprentice_staff", Name: "Sapphire Apprentice Staff", Category: "weapon", Rarity: "common", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"mage"}, Stats: map[string]int{"magic_attack": 15, "sp": 18}, HealHP: 0, HealSP: 0},
	{ID: "off_arcane_tome", Name: "Veilkeeper Tome", Category: "accessory", Rarity: "rare", MinLevel: 2, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"mage", "cleric"}, Stats: map[string]int{"magic_attack": 12, "magic_defense": 10, "sp": 20}, HealHP: 0, HealSP: 0},
	{ID: "wpn_ranger_crossbow", Name: "Frontier Heavy Crossbow", Category: "weapon", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"archer"}, Stats: map[string]int{"attack": 16, "crit_rate": 6}, HealHP: 0, HealSP: 0},
	{ID: "wpn_shadow_dagger", Name: "Nightshade Dagger", Category: "weapon", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"thief"}, Stats: map[string]int{"attack": 13, "crit_rate": 8, "move_speed": 1}, HealHP: 0, HealSP: 0},
	{ID: "off_twin_dagger", Name: "Twin Fang Offhand", Category: "weapon", Rarity: "rare", MinLevel: 2, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"thief"}, Stats: map[string]int{"attack": 11, "crit_damage": 12, "crit_rate": 7}, HealHP: 0, HealSP: 0},
	{ID: "wpn_sanctuary_staff", Name: "Sanctuary Holy Staff", Category: "weapon", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"cleric"}, Stats: map[string]int{"magic_attack": 14, "magic_defense": 8, "sp": 15}, HealHP: 0, HealSP: 0},
	{ID: "arm_iron_helm", Name: "Vanguard Helm", Category: "armor", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "head", AllowedClasses: []string{"warrior"}, Stats: map[string]int{"defense": 10, "hp": 18}, HealHP: 0, HealSP: 0},
	{ID: "arm_frontier_chest", Name: "Frontier Brigandine", Category: "armor", Rarity: "rare", MinLevel: 2, MaxStack: 1, EquipSlot: "chest", AllowedClasses: []string{"warrior", "archer", "thief"}, Stats: map[string]int{"defense": 16, "hp": 30}, HealHP: 0, HealSP: 0},
	{ID: "arm_veil_robe", Name: "Scholar's Silk Robe", Category: "armor", Rarity: "rare", MinLevel: 2, MaxStack: 1, EquipSlot: "chest", AllowedClasses: []string{"mage", "cleric"}, Stats: map[string]int{"hp": 15, "magic_defense": 18, "sp": 25}, HealHP: 0, HealSP: 0},
	{ID: "acc_frontier_ring", Name: "Signet of Asteria", Category: "accessory", Rarity: "epic", MinLevel: 1, MaxStack: 1, EquipSlot: "ring_1", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"attack": 6, "crit_rate": 4, "hp": 25, "magic_attack": 6}, HealHP: 0, HealSP: 0},
	{ID: "acc_celestial_amulet", Name: "Amulet of the Dawn", Category: "accessory", Rarity: "legendary", MinLevel: 5, MaxStack: 1, EquipSlot: "necklace", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 12, "hp": 60, "magic_defense": 12, "sp": 35}, HealHP: 0, HealSP: 0},
	{ID: "mat_iron_ore", Name: "Highland Iron Ore", Category: "material", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_copper_ore", Name: "Frontier Copper Ore", Category: "material", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_copper_ingot", Name: "Refined Copper Ingot", Category: "material", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_silver_ore", Name: "Moonlight Silver Ore", Category: "material", Rarity: "uncommon", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_gold_ore", Name: "Sunfire Gold Ore", Category: "material", Rarity: "rare", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_healing_herb", Name: "Asteria Healing Herb", Category: "material", Rarity: "common", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_medicinal_plant", Name: "Sunleaf Medicinal Plant", Category: "material", Rarity: "uncommon", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_magical_herb", Name: "Veilbloom Magical Herb", Category: "material", Rarity: "rare", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_enhance_stone", Name: "Etheria Enhancement Stone", Category: "material", Rarity: "uncommon", MinLevel: 1, MaxStack: 99, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_protect_stone", Name: "Enhancement Protection Stone", Category: "material", Rarity: "rare", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "mat_lucky_charm", Name: "Lucky Enhancement Charm", Category: "material", Rarity: "rare", MinLevel: 1, MaxStack: 50, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "arm_iron_boots", Name: "Asteria Greaves", Category: "armor", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "feet", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 8, "move_speed": 1}, HealHP: 0, HealSP: 0},
	{ID: "wpn_excalibur_legendary", Name: "Solaris, Blade of the Veil", Category: "weapon", Rarity: "legendary", MinLevel: 5, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"}, Stats: map[string]int{"attack": 42, "crit_damage": 25, "crit_rate": 8, "hp": 55}, HealHP: 0, HealSP: 0},
	{ID: "qst_survey_ledger", Name: "Frontier Survey Ledger", Category: "quest", Rarity: "uncommon", MinLevel: 1, MaxStack: 1, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "egg_meadow_pet", Name: "Meadow Companion Egg", Category: "consumable", Rarity: "rare", MinLevel: 1, MaxStack: 10, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "egg_forest_pet", Name: "Forest Spirit Egg", Category: "consumable", Rarity: "rare", MinLevel: 3, MaxStack: 10, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "egg_elite_pet", Name: "Astral Elite Egg", Category: "consumable", Rarity: "epic", MinLevel: 5, MaxStack: 10, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "egg_boss_aether_pet", Name: "Aether Drake Sovereign Egg", Category: "consumable", Rarity: "legendary", MinLevel: 10, MaxStack: 5, EquipSlot: "", AllowedClasses: nil, Stats: nil, HealHP: 0, HealSP: 0},
	{ID: "wpn_astral_staff_legendary", Name: "Aetherion, Staff of Stars", Category: "weapon", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"mage"}, Stats: map[string]int{"crit_damage": 25, "crit_rate": 9, "magic_attack": 48, "mp": 65}, HealHP: 0, HealSP: 0},
	{ID: "wpn_starfall_bow_legendary", Name: "Starfall Longbow", Category: "weapon", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"archer"}, Stats: map[string]int{"attack": 44, "crit_damage": 28, "crit_rate": 12}, HealHP: 0, HealSP: 0},
	{ID: "wpn_eclipse_daggers_legendary", Name: "Eclipse Twin Fangs", Category: "weapon", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"thief"}, Stats: map[string]int{"attack": 42, "crit_damage": 30, "crit_rate": 14}, HealHP: 0, HealSP: 0},
	{ID: "wpn_seraphic_mace_legendary", Name: "Seraphic Dawn Scepter", Category: "weapon", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"cleric"}, Stats: map[string]int{"defense": 10, "hp": 45, "magic_attack": 44, "mp": 60}, HealHP: 0, HealSP: 0},
	{ID: "off_aegis_shield_legendary", Name: "Aegis of the First Dawn", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"warrior"}, Stats: map[string]int{"defense": 32, "hp": 90, "magic_defense": 18}, HealHP: 0, HealSP: 0},
	{ID: "off_arcane_grimoire_legendary", Name: "Codex of the Shattered Core", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"mage"}, Stats: map[string]int{"magic_attack": 22, "magic_defense": 16, "mp": 55}, HealHP: 0, HealSP: 0},
	{ID: "off_windrunner_quiver_legendary", Name: "Windrunner Astral Quiver", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"archer"}, Stats: map[string]int{"attack": 20, "crit_rate": 8, "move_speed": 1}, HealHP: 0, HealSP: 0},
	{ID: "off_shadow_dirk_legendary", Name: "Umbral Parrying Dirk", Category: "weapon", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"thief"}, Stats: map[string]int{"attack": 22, "crit_rate": 10, "defense": 10}, HealHP: 0, HealSP: 0},
	{ID: "off_radiant_censer_legendary", Name: "Radiant Halo Censer", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"cleric"}, Stats: map[string]int{"magic_attack": 20, "magic_defense": 22, "mp": 50}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_helm_legendary", Name: "Sovereign Crown of Etheria", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "head", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 22, "hp": 55, "magic_defense": 18}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_chest_legendary", Name: "Sovereign Aegis Cuirass", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "chest", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 36, "hp": 110, "magic_defense": 26}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_legs_legendary", Name: "Sovereign Starlight Greaves", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "legs", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 26, "hp": 70, "magic_defense": 20}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_gloves_legendary", Name: "Sovereign Gauntlets of Valor", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "hands", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"attack": 12, "crit_rate": 5, "defense": 18, "magic_attack": 12}, HealHP: 0, HealSP: 0},
	{ID: "armor_golden_royal_boots", Name: "Sovereign Golden Greaves", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "feet", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 20, "magic_defense": 14, "move_speed": 2}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_belt_legendary", Name: "Sovereign Waistguard of Stability", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "belt", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"defense": 16, "hp": 60, "mp": 30}, HealHP: 0, HealSP: 0},
	{ID: "arm_sovereign_cape_legendary", Name: "Mantle of the Five Guardians", Category: "armor", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "cape", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"crit_rate": 4, "defense": 18, "magic_defense": 24}, HealHP: 0, HealSP: 0},
	{ID: "acc_sovereign_ring_l_legendary", Name: "Signet of Dawn (Left)", Category: "accessory", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "ring_1", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"attack": 14, "crit_rate": 6, "magic_attack": 14}, HealHP: 0, HealSP: 0},
	{ID: "acc_sovereign_ring_r_legendary", Name: "Signet of Twilight (Right)", Category: "accessory", Rarity: "legendary", MinLevel: 1, MaxStack: 1, EquipSlot: "ring_2", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"}, Stats: map[string]int{"crit_damage": 15, "hp": 65, "mp": 45}, HealHP: 0, HealSP: 0},
}
