package inventory

const DefaultInventoryCapacity = 24

type ItemDef struct {
	ID             string         `json:"id"`
	Name           string         `json:"name"`
	Category       string         `json:"category"` // consumable, weapon, armor, accessory, material, quest, misc
	Rarity         string         `json:"rarity"`   // common, uncommon, rare, epic, legendary, mythic
	MinLevel       int            `json:"min_level"`
	MaxStack       int            `json:"max_stack"`
	EquipSlot      string         `json:"equip_slot,omitempty"`
	AllowedClasses []string       `json:"allowed_classes,omitempty"`
	Stats          map[string]int `json:"stats,omitempty"`
	HealHP         int            `json:"heal_hp,omitempty"`
	HealSP         int            `json:"heal_sp,omitempty"`
}

var ValidEquipSlots = map[string]bool{
	"main_hand": true, "off_hand": true, "head": true, "chest": true,
	"legs": true, "hands": true, "feet": true, "necklace": true,
	"ring_1": true, "ring_2": true,
}

var ItemCatalog = map[string]ItemDef{
	"cosmetic_devil_wings": {
		ID: "cosmetic_devil_wings", Name: "Devil Wings", Category: "cosmetic", Rarity: "legendary",
		MinLevel: 1, MaxStack: 1,
	},
	"potion_health_minor": {
		ID: "potion_health_minor", Name: "Health Potion", Category: "consumable", Rarity: "common",
		MinLevel: 1, MaxStack: 20, HealHP: 45,
	},
	"potion_mana_minor": {
		ID: "potion_mana_minor", Name: "Mana Potion", Category: "consumable", Rarity: "common",
		MinLevel: 1, MaxStack: 20, HealSP: 35,
	},
	"potion_recovery_basic": {
		ID: "potion_recovery_basic", Name: "Basic Recovery Potion", Category: "consumable", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 10, HealHP: 40, HealSP: 30,
	},
	"wpn_iron_sword": {
		ID: "wpn_iron_sword", Name: "Asteria Iron Sword", Category: "weapon", Rarity: "common",
		MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"},
		Stats: map[string]int{"attack": 12, "crit_rate": 2},
	},
	"wpn_dawn_greatsword": {
		ID: "wpn_dawn_greatsword", Name: "Dawnbreaker Greatsword", Category: "weapon", Rarity: "rare",
		MinLevel: 3, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"},
		Stats: map[string]int{"attack": 26, "hp": 25, "crit_damage": 15},
	},
	"off_oak_shield": {
		ID: "off_oak_shield", Name: "Garrison Kite Shield", Category: "armor", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"warrior", "cleric"},
		Stats: map[string]int{"defense": 14, "hp": 20},
	},
	"wpn_apprentice_staff": {
		ID: "wpn_apprentice_staff", Name: "Sapphire Apprentice Staff", Category: "weapon", Rarity: "common",
		MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"mage"},
		Stats: map[string]int{"magic_attack": 15, "sp": 18},
	},
	"off_arcane_tome": {
		ID: "off_arcane_tome", Name: "Veilkeeper Tome", Category: "accessory", Rarity: "rare",
		MinLevel: 2, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"mage", "cleric"},
		Stats: map[string]int{"magic_attack": 12, "magic_defense": 10, "sp": 20},
	},
	"wpn_ranger_crossbow": {
		ID: "wpn_ranger_crossbow", Name: "Frontier Heavy Crossbow", Category: "weapon", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"archer"},
		Stats: map[string]int{"attack": 16, "crit_rate": 6},
	},
	"wpn_shadow_dagger": {
		ID: "wpn_shadow_dagger", Name: "Nightshade Dagger", Category: "weapon", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"thief"},
		Stats: map[string]int{"attack": 13, "crit_rate": 8, "move_speed": 1},
	},
	"off_twin_dagger": {
		ID: "off_twin_dagger", Name: "Twin Fang Offhand", Category: "weapon", Rarity: "rare",
		MinLevel: 2, MaxStack: 1, EquipSlot: "off_hand", AllowedClasses: []string{"thief"},
		Stats: map[string]int{"attack": 11, "crit_rate": 7, "crit_damage": 12},
	},
	"wpn_sanctuary_staff": {
		ID: "wpn_sanctuary_staff", Name: "Sanctuary Holy Staff", Category: "weapon", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"cleric"},
		Stats: map[string]int{"magic_attack": 14, "magic_defense": 8, "sp": 15},
	},
	"arm_iron_helm": {
		ID: "arm_iron_helm", Name: "Vanguard Helm", Category: "armor", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "head", AllowedClasses: []string{"warrior"},
		Stats: map[string]int{"defense": 10, "hp": 18},
	},
	"arm_frontier_chest": {
		ID: "arm_frontier_chest", Name: "Frontier Brigandine", Category: "armor", Rarity: "rare",
		MinLevel: 2, MaxStack: 1, EquipSlot: "chest", AllowedClasses: []string{"warrior", "archer", "thief"},
		Stats: map[string]int{"defense": 16, "hp": 30},
	},
	"arm_veil_robe": {
		ID: "arm_veil_robe", Name: "Scholar's Silk Robe", Category: "armor", Rarity: "rare",
		MinLevel: 2, MaxStack: 1, EquipSlot: "chest", AllowedClasses: []string{"mage", "cleric"},
		Stats: map[string]int{"magic_defense": 18, "sp": 25, "hp": 15},
	},
	"acc_frontier_ring": {
		ID: "acc_frontier_ring", Name: "Signet of Asteria", Category: "accessory", Rarity: "epic",
		MinLevel: 1, MaxStack: 1, EquipSlot: "ring_1", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"},
		Stats: map[string]int{"hp": 25, "attack": 6, "magic_attack": 6, "crit_rate": 4},
	},
	"acc_celestial_amulet": {
		ID: "acc_celestial_amulet", Name: "Amulet of the Dawn", Category: "accessory", Rarity: "legendary",
		MinLevel: 5, MaxStack: 1, EquipSlot: "necklace", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"},
		Stats: map[string]int{"hp": 60, "sp": 35, "defense": 12, "magic_defense": 12},
	},
	"mat_iron_ore": {
		ID: "mat_iron_ore", Name: "Highland Iron Ore", Category: "material", Rarity: "common",
		MinLevel: 1, MaxStack: 50,
	},
	"item_stat_reset_scroll": {
		ID: "item_stat_reset_scroll", Name: "Stat Reset Scroll", Category: "consumable", Rarity: "epic",
		MinLevel: 1, MaxStack: 20,
	},
	"item_skill_reset_scroll": {
		ID: "item_skill_reset_scroll", Name: "Skill Reset Scroll", Category: "consumable", Rarity: "epic",
		MinLevel: 1, MaxStack: 20,
	},
	"mat_copper_ore": {
		ID: "mat_copper_ore", Name: "Frontier Copper Ore", Category: "material", Rarity: "common",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_copper_ingot": {
		ID: "mat_copper_ingot", Name: "Refined Copper Ingot", Category: "material", Rarity: "common",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_silver_ore": {
		ID: "mat_silver_ore", Name: "Moonlight Silver Ore", Category: "material", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_gold_ore": {
		ID: "mat_gold_ore", Name: "Sunfire Gold Ore", Category: "material", Rarity: "rare",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_healing_herb": {
		ID: "mat_healing_herb", Name: "Asteria Healing Herb", Category: "material", Rarity: "common",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_medicinal_plant": {
		ID: "mat_medicinal_plant", Name: "Sunleaf Medicinal Plant", Category: "material", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_magical_herb": {
		ID: "mat_magical_herb", Name: "Veilbloom Magical Herb", Category: "material", Rarity: "rare",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_enhance_stone": {
		ID: "mat_enhance_stone", Name: "Etheria Enhancement Stone", Category: "material", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 99,
	},
	"mat_protect_stone": {
		ID: "mat_protect_stone", Name: "Enhancement Protection Stone", Category: "material", Rarity: "rare",
		MinLevel: 1, MaxStack: 50,
	},
	"mat_lucky_charm": {
		ID: "mat_lucky_charm", Name: "Lucky Enhancement Charm", Category: "material", Rarity: "rare",
		MinLevel: 1, MaxStack: 50,
	},
	"arm_iron_boots": {
		ID: "arm_iron_boots", Name: "Asteria Greaves", Category: "armor", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1, EquipSlot: "feet", AllowedClasses: []string{"warrior", "mage", "archer", "thief", "cleric"},
		Stats: map[string]int{"defense": 8, "move_speed": 1},
	},
	"wpn_excalibur_legendary": {
		ID: "wpn_excalibur_legendary", Name: "Solaris, Blade of the Veil", Category: "weapon", Rarity: "legendary",
		MinLevel: 5, MaxStack: 1, EquipSlot: "main_hand", AllowedClasses: []string{"warrior"},
		Stats: map[string]int{"attack": 42, "hp": 55, "crit_rate": 8, "crit_damage": 25},
	},
	"qst_survey_ledger": {
		ID: "qst_survey_ledger", Name: "Frontier Survey Ledger", Category: "quest", Rarity: "uncommon",
		MinLevel: 1, MaxStack: 1,
	},
}

func IsClassAllowed(def ItemDef, classID string) bool {
	if len(def.AllowedClasses) == 0 {
		return true
	}
	for _, c := range def.AllowedClasses {
		if c == classID {
			return true
		}
	}
	return false
}
