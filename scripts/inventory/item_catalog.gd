class_name ItemCatalog
extends RefCounted

## Central item database mirroring the Go backend inventory catalog,
## including rarity tiers, colors, drop weights, and verified icon paths.

const RARITY_INFO := {
	"common": {"label": "Common", "color": Color(0.76, 0.78, 0.82), "weight": 60, "rank": 1},
	"uncommon": {"label": "Uncommon", "color": Color(0.32, 0.86, 0.48), "weight": 25, "rank": 2},
	"rare": {"label": "Rare", "color": Color(0.32, 0.66, 1.0), "weight": 10, "rank": 3},
	"epic": {"label": "Epic", "color": Color(0.72, 0.38, 1.0), "weight": 4, "rank": 4},
	"legendary": {"label": "Legendary", "color": Color(1.0, 0.74, 0.22), "weight": 1, "rank": 5},
	"mythic": {"label": "Mythic", "color": Color(1.0, 0.30, 0.35), "weight": 0, "rank": 6},
}

const EQUIP_SLOTS := [
	{"id": "main_hand", "label": "Main Hand"},
	{"id": "off_hand", "label": "Off Hand"},
	{"id": "head", "label": "Head"},
	{"id": "chest", "label": "Chest"},
	{"id": "legs", "label": "Legs"},
	{"id": "hands", "label": "Hands"},
	{"id": "feet", "label": "Feet"},
	{"id": "necklace", "label": "Necklace"},
	{"id": "ring_1", "label": "Ring 1"},
	{"id": "ring_2", "label": "Ring 2"},
]

const ICON_POTION := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/potion_red.png"
const ICON_GEM := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/gem.png"
const ICON_HELM := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/helmet.png"
const ICON_RING := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/ring.png"
const ICON_SHIELD := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/shield.png"
const ICON_SWORD := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/sword.png"

static var _items: Dictionary = {}


static func get_rarity_color(rarity: String) -> Color:
	var info: Dictionary = RARITY_INFO.get(rarity.to_lower(), RARITY_INFO["common"])
	return info["color"] as Color


static func get_rarity_label(rarity: String) -> String:
	var info: Dictionary = RARITY_INFO.get(rarity.to_lower(), RARITY_INFO["common"])
	return str(info["label"])


static func get_rarity_rank(rarity: String) -> int:
	var info: Dictionary = RARITY_INFO.get(rarity.to_lower(), RARITY_INFO["common"])
	return int(info["rank"])


static func get_item(item_id: String) -> ItemData:
	if _items.is_empty():
		_build_catalog()
	return _items.get(item_id, null) as ItemData


static func get_all_items() -> Array[ItemData]:
	if _items.is_empty():
		_build_catalog()
	var out: Array[ItemData] = []
	for k in _items.keys():
		out.append(_items[k] as ItemData)
	return out


static func _build_catalog() -> void:
	var defs := [
		{
			"item_id": "cosmetic_devil_wings", "item_name": "Devil Wings",
			"description": "Legendary wings of the founder's sovereign set.",
			"category": "cosmetic", "rarity": "legendary", "min_level": 1, "max_stack": 1,
			"icon_path": "res://assets/ui/item_icons/cat_cosmetic.png",
		},
		{
			"item_id": "potion_health_minor", "item_name": "Minor HP Potion",
			"description": "Restores 45 HP immediately. Obtainable via quests, drops, alchemy, and vendors.",
			"category": "consumable", "rarity": "common", "min_level": 1, "max_stack": 50,
			"heal_hp": 45, "icon_path": "res://assets/ui/item_icons/potion_hp_minor.png",
		},
		{
			"item_id": "item_stat_reset_scroll", "item_name": "Stat Reset Scroll",
			"description": "Resets all allocated primary stats (STR/AGI/VIT/INT/DEX/LUK) to default and refunds unspent points after free resets are used. Obtainable via earned Gold (25,000G), dungeons, achievements, quests, or optional support.",
			"category": "consumable", "rarity": "epic", "min_level": 1, "max_stack": 20,
			"icon_path": "res://assets/ui/item_icons/stat_reset_scroll.png",
		},
		{
			"item_id": "item_skill_reset_scroll", "item_name": "Skill Reset Scroll",
			"description": "Resets all learned skill ranks and refunds authoritative Skill Points after free resets are used. Obtainable via earned Gold (25,000G), dungeons, achievements, quests, or optional support.",
			"category": "consumable", "rarity": "epic", "min_level": 1, "max_stack": 20,
			"icon_path": "res://assets/ui/item_icons/skill_reset_scroll.png",
		},
		{
			"item_id": "potion_hp_lesser", "item_name": "Lesser HP Potion",
			"description": "Restores 120 HP immediately.",
			"category": "consumable", "rarity": "uncommon", "min_level": 5, "max_stack": 50,
			"heal_hp": 120, "icon_path": "res://assets/ui/item_icons/potion_hp_lesser.png",
		},
		{
			"item_id": "potion_hp_greater", "item_name": "Greater HP Potion",
			"description": "Restores 260 HP immediately.",
			"category": "consumable", "rarity": "rare", "min_level": 15, "max_stack": 50,
			"heal_hp": 260, "icon_path": "res://assets/ui/item_icons/potion_hp_greater.png",
		},
		{
			"item_id": "potion_hp_superior", "item_name": "Superior HP Potion",
			"description": "Restores 520 HP immediately.",
			"category": "consumable", "rarity": "epic", "min_level": 35, "max_stack": 50,
			"heal_hp": 520, "icon_path": "res://assets/ui/item_icons/potion_hp_superior.png",
		},
		{
			"item_id": "potion_hp_legendary", "item_name": "Legendary HP Potion",
			"description": "Restores 1000 HP immediately. Crafted from rare herbs and monster cores.",
			"category": "consumable", "rarity": "legendary", "min_level": 60, "max_stack": 50,
			"heal_hp": 1000, "icon_path": "res://assets/ui/item_icons/potion_hp_legendary.png",
		},
		{
			"item_id": "potion_mana_minor", "item_name": "Minor MP Potion",
			"description": "Restores 35 MP immediately.",
			"category": "consumable", "rarity": "common", "min_level": 1, "max_stack": 50,
			"heal_sp": 35, "icon_path": "res://assets/ui/item_icons/potion_mp_minor.png",
		},
		{
			"item_id": "potion_mp_lesser", "item_name": "Lesser MP Potion",
			"description": "Restores 85 MP immediately.",
			"category": "consumable", "rarity": "uncommon", "min_level": 5, "max_stack": 50,
			"heal_sp": 85, "icon_path": "res://assets/ui/item_icons/potion_mp_lesser.png",
		},
		{
			"item_id": "potion_mp_greater", "item_name": "Greater MP Potion",
			"description": "Restores 180 MP immediately.",
			"category": "consumable", "rarity": "rare", "min_level": 15, "max_stack": 50,
			"heal_sp": 180, "icon_path": "res://assets/ui/item_icons/potion_mp_greater.png",
		},
		{
			"item_id": "potion_mp_superior", "item_name": "Superior MP Potion",
			"description": "Restores 340 MP immediately.",
			"category": "consumable", "rarity": "epic", "min_level": 35, "max_stack": 50,
			"heal_sp": 340, "icon_path": "res://assets/ui/item_icons/potion_mp_superior.png",
		},
		{
			"item_id": "potion_mp_legendary", "item_name": "Legendary MP Potion",
			"description": "Restores 650 MP immediately. Distilled from pure Ether Crystals.",
			"category": "consumable", "rarity": "legendary", "min_level": 60, "max_stack": 50,
			"heal_sp": 650, "icon_path": "res://assets/ui/item_icons/potion_mp_legendary.png",
		},
		{
			"item_id": "mat_ether_crystal", "item_name": "Ether Crystal",
			"description": "Luminous crystal mined from frontier ley veins for enhancement and alchemy.",
			"category": "material", "rarity": "rare", "min_level": 1, "max_stack": 99,
			"icon_path": "res://assets/ui/item_icons/mat_ether_crystal.png",
		},
		{
			"item_id": "mat_monster_core", "item_name": "Ancient Monster Core",
			"description": "Condensed essence dropped by elite monsters and dungeon bosses.",
			"category": "material", "rarity": "epic", "min_level": 5, "max_stack": 99,
			"icon_path": "res://assets/ui/item_icons/mat_monster_core.png",
		},
		{
			"item_id": "mat_enchanted_wood", "item_name": "Enchanted Wood",
			"description": "Resonant timber harvested from ancient forest groves.",
			"category": "material", "rarity": "rare", "min_level": 5, "max_stack": 99,
			"icon_path": "res://assets/ui/item_icons/mat_enchanted_wood.png",
		},
		{
			"item_id": "mat_weapon_stone", "item_name": "Weapon Enhancement Stone",
			"description": "Refined catalyst used to enhance weapons from +1 to +10.",
			"category": "material", "rarity": "epic", "min_level": 1, "max_stack": 99,
			"icon_path": "res://assets/ui/item_icons/mat_weapon_stone.png",
		},
		{
			"item_id": "mat_armor_stone", "item_name": "Armor Enhancement Stone",
			"description": "Refined catalyst used to enhance armor from +1 to +10.",
			"category": "material", "rarity": "epic", "min_level": 1, "max_stack": 99,
			"icon_path": "res://assets/ui/item_icons/mat_armor_stone.png",
		},
		{
			"item_id": "potion_recovery_basic", "item_name": "Basic Recovery Potion",
			"description": "Restores 40 HP and 30 SP.",
			"category": "consumable", "rarity": "uncommon", "min_level": 1, "max_stack": 10,
			"heal_hp": 40, "heal_sp": 30, "icon_path": "res://assets/ui/skill_icons/cleric/heal.png",
		},
		{
			"item_id": "wpn_iron_sword", "item_name": "Asteria Iron Sword",
			"description": "Standard garrison blade forged in Asteria.",
			"category": "weapon", "rarity": "common", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["warrior"], "stats": {"attack": 12, "crit_rate": 2},
			"icon_path": "res://assets/ui/skill_icons/warrior/basic_attack.png",
			"visual_meshes": ["1H_Sword"],
		},
		{
			"item_id": "wpn_dawn_greatsword", "item_name": "Dawnbreaker Greatsword",
			"description": "Heavy two-handed blade radiating frontier embers.",
			"category": "weapon", "rarity": "rare", "min_level": 3, "equip_slot": "main_hand",
			"allowed_classes": ["warrior"], "stats": {"attack": 26, "hp": 25, "crit_damage": 15},
			"icon_path": "res://assets/ui/skill_icons/warrior/power_strike.png",
			"visual_meshes": ["2H_Sword"],
		},
		{
			"item_id": "off_oak_shield", "item_name": "Garrison Kite Shield",
			"description": "Reinforced shield issued to Asteria defenders.",
			"category": "armor", "rarity": "uncommon", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["warrior", "cleric"], "stats": {"defense": 14, "hp": 20},
			"icon_path": "res://assets/ui/skill_icons/warrior/shield_guard.png",
			"visual_meshes": ["Round_Shield"],
		},
		{
			"item_id": "wpn_apprentice_staff", "item_name": "Sapphire Apprentice Staff",
			"description": "Channeling staff attuned to the First Frontier.",
			"category": "weapon", "rarity": "common", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["mage"], "stats": {"magic_attack": 15, "sp": 18},
			"icon_path": "res://assets/ui/skill_icons/mage/arcane_burst.png",
			"visual_meshes": ["2H_Staff"],
		},
		{
			"item_id": "off_arcane_tome", "item_name": "Veilkeeper Tome",
			"description": "Ancient grimoire amplifying arcane & divine channeling.",
			"category": "accessory", "rarity": "rare", "min_level": 2, "equip_slot": "off_hand",
			"allowed_classes": ["mage", "cleric"], "stats": {"magic_attack": 12, "magic_defense": 10, "sp": 20},
			"icon_path": ICON_GEM,
			"visual_meshes": ["Spellbook_open"],
		},
		{
			"item_id": "wpn_ranger_crossbow", "item_name": "Frontier Heavy Crossbow",
			"description": "Precision repeating crossbow for frontier scouts.",
			"category": "weapon", "rarity": "uncommon", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["archer"], "stats": {"attack": 16, "crit_rate": 6},
			"icon_path": "res://assets/ui/skill_icons/archer/piercing_arrow.png",
			"visual_meshes": ["2H_Crossbow"],
		},
		{
			"item_id": "wpn_shadow_dagger", "item_name": "Nightshade Dagger",
			"description": "Balanced steel dagger favored by agile rogues.",
			"category": "weapon", "rarity": "uncommon", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["thief"], "stats": {"attack": 13, "crit_rate": 8, "move_speed": 1},
			"icon_path": "res://assets/ui/skill_icons/thief/dagger_strike.png",
			"visual_meshes": ["Knife"],
		},
		{
			"item_id": "off_twin_dagger", "item_name": "Twin Fang Offhand",
			"description": "Razor-edged offhand blade for rapid twin strikes.",
			"category": "weapon", "rarity": "rare", "min_level": 2, "equip_slot": "off_hand",
			"allowed_classes": ["thief"], "stats": {"attack": 11, "crit_rate": 7, "crit_damage": 12},
			"icon_path": "res://assets/ui/skill_icons/thief/double_slash.png",
			"visual_meshes": ["Knife_Offhand"],
		},
		{
			"item_id": "wpn_sanctuary_staff", "item_name": "Sanctuary Holy Staff",
			"description": "Blessed staff of Asteria's sanctuary healers.",
			"category": "weapon", "rarity": "uncommon", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["cleric"], "stats": {"magic_attack": 14, "magic_defense": 8, "sp": 15},
			"icon_path": "res://assets/ui/skill_icons/cleric/divine_light.png",
			"visual_meshes": ["2H_Staff"],
		},
		{
			"item_id": "arm_iron_helm", "item_name": "Vanguard Helm",
			"description": "Heavy steel helm guarding against frontier blows.",
			"category": "armor", "rarity": "uncommon", "min_level": 1, "equip_slot": "head",
			"allowed_classes": ["warrior"], "stats": {"defense": 10, "hp": 18},
			"icon_path": ICON_HELM,
		},
		{
			"item_id": "arm_frontier_chest", "item_name": "Frontier Brigandine",
			"description": "Reinforced leather-and-steel cuirass.",
			"category": "armor", "rarity": "rare", "min_level": 2, "equip_slot": "chest",
			"allowed_classes": ["warrior", "archer", "thief"], "stats": {"defense": 16, "hp": 30},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "arm_veil_robe", "item_name": "Scholar's Silk Robe",
			"description": "Woven arcane vestments infused with sapphire thread.",
			"category": "armor", "rarity": "rare", "min_level": 2, "equip_slot": "chest",
			"allowed_classes": ["mage", "cleric"], "stats": {"magic_defense": 18, "sp": 25, "hp": 15},
			"icon_path": "res://assets/ui/skill_icons/cleric/holy_protection.png",
		},
		{
			"item_id": "acc_frontier_ring", "item_name": "Signet of Asteria",
			"description": "Ceremonial ring awarded to defenders of the First Frontier.",
			"category": "accessory", "rarity": "epic", "min_level": 1, "equip_slot": "ring_1",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"hp": 25, "attack": 6, "magic_attack": 6, "crit_rate": 4},
			"icon_path": ICON_RING,
		},
		{
			"item_id": "acc_celestial_amulet", "item_name": "Amulet of the Dawn",
			"description": "Legendary talisman pulsing with Etheria's light.",
			"category": "accessory", "rarity": "legendary", "min_level": 5, "equip_slot": "necklace",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"hp": 60, "sp": 35, "defense": 12, "magic_defense": 12},
			"icon_path": "res://assets/ui/skill_icons/cleric/blessing.png",
		},
		{
			"item_id": "mat_iron_ore", "item_name": "Highland Iron Ore",
			"description": "Raw ore sought by Blacksmith Doran.",
			"category": "material", "rarity": "common", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_SWORD,
		},
		{
			"item_id": "mat_copper_ore", "item_name": "Frontier Copper Ore",
			"description": "Common copper ore mined from rocky frontier veins.",
			"category": "material", "rarity": "common", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_SWORD,
		},
		{
			"item_id": "mat_copper_ingot", "item_name": "Refined Copper Ingot",
			"description": "Smelted copper bar used in novice blacksmithing.",
			"category": "material", "rarity": "common", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "mat_silver_ore", "item_name": "Moonlight Silver Ore",
			"description": "Lustrous silver ore mined by Journeyman prospectors.",
			"category": "material", "rarity": "uncommon", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_GEM,
		},
		{
			"item_id": "mat_gold_ore", "item_name": "Sunfire Gold Ore",
			"description": "Rare gold ore prized by Expert smiths and alchemists.",
			"category": "material", "rarity": "rare", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_RING,
		},
		{
			"item_id": "mat_healing_herb", "item_name": "Asteria Healing Herb",
			"description": "Fragrant green herb used in novice alchemy.",
			"category": "material", "rarity": "common", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_POTION,
		},
		{
			"item_id": "mat_medicinal_plant", "item_name": "Sunleaf Medicinal Plant",
			"description": "Potent restorative leaf harvested by Apprentice herbalists.",
			"category": "material", "rarity": "uncommon", "min_level": 1, "max_stack": 50,
			"icon_path": "res://assets/ui/skill_icons/cleric/heal.png",
		},
		{
			"item_id": "mat_magical_herb", "item_name": "Veilbloom Magical Herb",
			"description": "Luminescent arcane flora infused with Etheria's veil.",
			"category": "material", "rarity": "rare", "min_level": 1, "max_stack": 50,
			"icon_path": "res://assets/ui/skill_icons/mage/arcane_burst.png",
		},
		{
			"item_id": "mat_enhance_stone", "item_name": "Etheria Enhancement Stone",
			"description": "Refines weapons and armor from +1 up to +10 at Blacksmith Doran's forge.",
			"category": "material", "rarity": "uncommon", "min_level": 1, "max_stack": 99,
			"icon_path": ICON_GEM,
		},
		{
			"item_id": "mat_protect_stone", "item_name": "Enhancement Protection Stone",
			"description": "Prevents enhancement level loss if a +4 to +10 refinement fails.",
			"category": "material", "rarity": "rare", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "mat_lucky_charm", "item_name": "Lucky Enhancement Charm",
			"description": "Increases enhancement success probability by +15% for one attempt.",
			"category": "material", "rarity": "rare", "min_level": 1, "max_stack": 50,
			"icon_path": ICON_RING,
		},
		{
			"item_id": "arm_iron_boots", "item_name": "Asteria Greaves",
			"description": "Sturdy frontier boots granting defense and agility.",
			"category": "armor", "rarity": "uncommon", "min_level": 1, "equip_slot": "feet",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 8, "move_speed": 1},
			"icon_path": "res://assets/ui/skill_icons/archer/evasive_step.png",
		},
		{
			"item_id": "wpn_excalibur_legendary", "item_name": "Solaris, Blade of the Veil",
			"description": "Legendary golden greatsword forged from fallen starlight.",
			"category": "weapon", "rarity": "legendary", "min_level": 5, "equip_slot": "main_hand",
			"allowed_classes": ["warrior"],
			"stats": {"attack": 42, "hp": 55, "crit_rate": 8, "crit_damage": 25},
			"icon_path": "res://assets/ui/skill_icons/warrior/power_strike.png",
			"visual_meshes": ["2H_Sword"],
		},
		{
			"item_id": "qst_survey_ledger", "item_name": "Frontier Survey Ledger",
			"description": "Sealed dispatch bound for Merchant Pip.",
			"category": "quest", "rarity": "uncommon", "min_level": 1, "max_stack": 1,
			"icon_path": ICON_GEM,
		},
		# --- Phase 48: Rare Monster Pet Eggs (Gameplay Obtainable) ---
		{
			"item_id": "egg_meadow_pet", "item_name": "Meadow Companion Egg",
			"description": "A warm speckled egg dropped rarely by frontier monsters. Hatch at the Pet Sanctuary.",
			"category": "consumable", "rarity": "rare", "min_level": 1, "max_stack": 10,
			"icon_path": ICON_GEM,
		},
		{
			"item_id": "egg_forest_pet", "item_name": "Forest Spirit Egg",
			"description": "A verdant glowing egg imbued with ancient woodland ether.",
			"category": "consumable", "rarity": "rare", "min_level": 3, "max_stack": 10,
			"icon_path": ICON_GEM,
		},
		{
			"item_id": "egg_elite_pet", "item_name": "Astral Elite Egg",
			"description": "An energized violet egg dropped rarely by Elite and Mini-boss monsters.",
			"category": "consumable", "rarity": "epic", "min_level": 5, "max_stack": 10,
			"icon_path": ICON_GEM,
		},
		{
			"item_id": "egg_boss_aether_pet", "item_name": "Aether Drake Sovereign Egg",
			"description": "A radiant draconic egg dropped from Field MVPs and Raid Bosses.",
			"category": "consumable", "rarity": "legendary", "min_level": 10, "max_stack": 5,
			"icon_path": ICON_GEM,
		},
		# --- Phase 48: Complete Class-Compatible Legendary Equipment Set ---
		{
			"item_id": "wpn_astral_staff_legendary", "item_name": "Aetherion, Staff of Stars",
			"description": "Legendary arcane staff channeling condensed starlight.",
			"category": "weapon", "rarity": "legendary", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["mage"],
			"stats": {"magic_attack": 48, "mp": 65, "crit_rate": 9, "crit_damage": 25},
			"icon_path": "res://assets/ui/skill_icons/mage/fireball.png", "visual_meshes": ["2H_Staff"],
		},
		{
			"item_id": "wpn_starfall_bow_legendary", "item_name": "Starfall Longbow",
			"description": "Legendary longbow strung with luminous ethereal sinew.",
			"category": "weapon", "rarity": "legendary", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["archer"],
			"stats": {"attack": 44, "crit_rate": 12, "crit_damage": 28},
			"icon_path": "res://assets/ui/skill_icons/archer/piercing_arrow.png", "visual_meshes": ["2H_Crossbow"],
		},
		{
			"item_id": "wpn_eclipse_daggers_legendary", "item_name": "Eclipse Twin Fangs",
			"description": "Legendary twin daggers forged in umbral starlight.",
			"category": "weapon", "rarity": "legendary", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["thief"],
			"stats": {"attack": 42, "crit_rate": 14, "crit_damage": 30},
			"icon_path": "res://assets/ui/skill_icons/thief/backstab.png", "visual_meshes": ["Knife"],
		},
		{
			"item_id": "wpn_seraphic_mace_legendary", "item_name": "Seraphic Dawn Scepter",
			"description": "Legendary holy scepter radiating restorative grace.",
			"category": "weapon", "rarity": "legendary", "min_level": 1, "equip_slot": "main_hand",
			"allowed_classes": ["cleric"],
			"stats": {"magic_attack": 44, "mp": 60, "hp": 45, "defense": 10},
			"icon_path": "res://assets/ui/skill_icons/cleric/holy_smite.png", "visual_meshes": ["1H_Wand"],
		},
		{
			"item_id": "off_aegis_shield_legendary", "item_name": "Aegis of the First Dawn",
			"description": "Legendary tower shield forged for Asteria's Vanguard.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["warrior"],
			"stats": {"defense": 32, "hp": 90, "magic_defense": 18},
			"icon_path": ICON_SHIELD, "visual_meshes": ["Round_Shield"],
		},
		{
			"item_id": "off_arcane_grimoire_legendary", "item_name": "Codex of the Shattered Core",
			"description": "Legendary spellbook amplifying elemental resonance.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["mage"],
			"stats": {"magic_attack": 22, "mp": 55, "magic_defense": 16},
			"icon_path": ICON_GEM, "visual_meshes": ["Spellbook_open"],
		},
		{
			"item_id": "off_windrunner_quiver_legendary", "item_name": "Windrunner Astral Quiver",
			"description": "Legendary quiver fletching arrows with gale force.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["archer"],
			"stats": {"attack": 20, "crit_rate": 8, "move_speed": 1},
			"icon_path": "res://assets/ui/skill_icons/archer/quick_shot.png",
		},
		{
			"item_id": "off_shadow_dirk_legendary", "item_name": "Umbral Parrying Dirk",
			"description": "Legendary off-hand blade balanced for rapid counters.",
			"category": "weapon", "rarity": "legendary", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["thief"],
			"stats": {"attack": 22, "crit_rate": 10, "defense": 10},
			"icon_path": "res://assets/ui/skill_icons/thief/quick_stab.png", "visual_meshes": ["Knife_Offhand"],
		},
		{
			"item_id": "off_radiant_censer_legendary", "item_name": "Radiant Halo Censer",
			"description": "Legendary consecrated relic empowering blessings.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "off_hand",
			"allowed_classes": ["cleric"],
			"stats": {"magic_attack": 20, "mp": 50, "magic_defense": 22},
			"icon_path": "res://assets/ui/skill_icons/cleric/sanctuary_ward.png",
		},
		{
			"item_id": "arm_sovereign_helm_legendary", "item_name": "Sovereign Crown of Etheria",
			"description": "Legendary helm wrought from auric mythril.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "head",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 22, "magic_defense": 18, "hp": 55},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "arm_sovereign_chest_legendary", "item_name": "Sovereign Aegis Cuirass",
			"description": "Legendary breastplate woven with ethereal wards.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "chest",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 36, "magic_defense": 26, "hp": 110},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "arm_sovereign_legs_legendary", "item_name": "Sovereign Starlight Greaves",
			"description": "Legendary leg armor granting tireless poise.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "legs",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 26, "magic_defense": 20, "hp": 70},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "arm_sovereign_gloves_legendary", "item_name": "Sovereign Gauntlets of Valor",
			"description": "Legendary gauntlets enhancing precision and strike force.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "hands",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 18, "attack": 12, "magic_attack": 12, "crit_rate": 5},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "armor_golden_royal_boots", "item_name": "Sovereign Golden Greaves",
			"description": "Legendary royal boots inlaid with swiftness runes.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "feet",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 20, "magic_defense": 14, "move_speed": 2},
			"icon_path": "res://assets/ui/skill_icons/archer/evasive_step.png",
		},
		{
			"item_id": "arm_sovereign_belt_legendary", "item_name": "Sovereign Waistguard of Stability",
			"description": "Legendary belt reinforcing vitality and resolve.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "belt",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 16, "hp": 60, "mp": 30},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "arm_sovereign_cape_legendary", "item_name": "Mantle of the Five Guardians",
			"description": "Legendary cloak shimmering with celestial threads.",
			"category": "armor", "rarity": "legendary", "min_level": 1, "equip_slot": "cape",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"defense": 18, "magic_defense": 24, "crit_rate": 4},
			"icon_path": ICON_SHIELD,
		},
		{
			"item_id": "acc_sovereign_ring_l_legendary", "item_name": "Signet of Dawn (Left)",
			"description": "Legendary signet ring channeling solar power.",
			"category": "accessory", "rarity": "legendary", "min_level": 1, "equip_slot": "ring_1",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"attack": 14, "magic_attack": 14, "crit_rate": 6},
			"icon_path": ICON_RING,
		},
		{
			"item_id": "acc_sovereign_ring_r_legendary", "item_name": "Signet of Twilight (Right)",
			"description": "Legendary signet ring harmonizing lunar resilience.",
			"category": "accessory", "rarity": "legendary", "min_level": 1, "equip_slot": "ring_2",
			"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
			"stats": {"hp": 65, "mp": 45, "crit_damage": 15},
			"icon_path": ICON_RING,
		},
	]
	for d in defs:
		var it := ItemData.from_dict(d)
		var resolved_icon := ItemIconRegistry.get_icon_for_item(it.item_id, it.category, it.equip_slot, it.item_name, it.icon_path)
		if not resolved_icon.is_empty() and ResourceLoader.exists(resolved_icon):
			it.icon_path = resolved_icon
		_items[it.item_id] = it
