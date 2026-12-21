class_name ItemIconRegistry
extends RefCounted
## Centralized Item & Marketplace Icon Registry mapping item IDs and categories
## to verified 128x128 PNG icon resources under res://assets/ui/item_icons/.

const ITEM_ICONS := {
	# 5 HP Potions
	"potion_health_minor": "res://assets/ui/item_icons/potion_hp_minor.png",
	"potion_hp_lesser": "res://assets/ui/item_icons/potion_hp_lesser.png",
	"potion_hp_greater": "res://assets/ui/item_icons/potion_hp_greater.png",
	"potion_hp_superior": "res://assets/ui/item_icons/potion_hp_superior.png",
	"potion_hp_legendary": "res://assets/ui/item_icons/potion_hp_legendary.png",
	# 5 MP Potions
	"potion_mana_minor": "res://assets/ui/item_icons/potion_mp_minor.png",
	"potion_mp_lesser": "res://assets/ui/item_icons/potion_mp_lesser.png",
	"potion_mp_greater": "res://assets/ui/item_icons/potion_mp_greater.png",
	"potion_mp_superior": "res://assets/ui/item_icons/potion_mp_superior.png",
	"potion_mp_legendary": "res://assets/ui/item_icons/potion_mp_legendary.png",
	# Gathering Materials
	"mat_copper_ore": "res://assets/ui/item_icons/mat_copper_ore.png",
	"mat_iron_ore": "res://assets/ui/item_icons/mat_iron_ore.png",
	"mat_silver_ore": "res://assets/ui/item_icons/mat_silver_ore.png",
	"mat_gold_ore": "res://assets/ui/item_icons/mat_gold_ore.png",
	"mat_ether_crystal": "res://assets/ui/item_icons/mat_ether_crystal.png",
	"mat_monster_core": "res://assets/ui/item_icons/mat_monster_core.png",
	"mat_healing_herb": "res://assets/ui/item_icons/mat_healing_herb.png",
	"mat_medicinal_plant": "res://assets/ui/item_icons/mat_healing_herb.png",
	"mat_magical_herb": "res://assets/ui/item_icons/mat_mana_herb.png",
	"mat_enchanted_wood": "res://assets/ui/item_icons/mat_enchanted_wood.png",
	# Enhancement Materials
	"mat_enhance_stone": "res://assets/ui/item_icons/mat_enhance_stone.png",
	"mat_weapon_stone": "res://assets/ui/item_icons/mat_weapon_stone.png",
	"mat_armor_stone": "res://assets/ui/item_icons/mat_armor_stone.png",
	"mat_protect_stone": "res://assets/ui/item_icons/mat_protect_stone.png",
}

const MARKETPLACE_ICONS := {
	"weapons": "res://assets/ui/item_icons/mkt_weapons.png",
	"armor": "res://assets/ui/item_icons/mkt_armor.png",
	"accessories": "res://assets/ui/item_icons/mkt_accessories.png",
	"materials": "res://assets/ui/item_icons/mkt_materials.png",
	"consumables": "res://assets/ui/item_icons/mkt_consumables.png",
	"sell": "res://assets/ui/item_icons/mkt_sell.png",
	"buy": "res://assets/ui/item_icons/mkt_buy.png",
	"search": "res://assets/ui/item_icons/mkt_search.png",
}


static func get_icon_path(item_id: String, fallback: String = "") -> String:
	var p := str(ITEM_ICONS.get(item_id, ""))
	if not p.is_empty():
		return p
	return fallback


static func get_marketplace_icon_path(key: String) -> String:
	return str(MARKETPLACE_ICONS.get(key.to_lower().strip_edges(), ""))
