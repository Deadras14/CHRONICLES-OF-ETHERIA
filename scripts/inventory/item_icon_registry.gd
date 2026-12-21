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


const CATEGORY_ICONS := {
	"sword": "res://assets/ui/item_icons/wpn_sword.png",
	"greatsword": "res://assets/ui/item_icons/wpn_greatsword.png",
	"staff": "res://assets/ui/item_icons/wpn_staff.png",
	"wand": "res://assets/ui/item_icons/wpn_wand.png",
	"bow": "res://assets/ui/item_icons/wpn_bow.png",
	"dagger": "res://assets/ui/item_icons/wpn_dagger.png",
	"dual_daggers": "res://assets/ui/item_icons/wpn_dual_daggers.png",
	"mace": "res://assets/ui/item_icons/wpn_mace.png",
	"shield": "res://assets/ui/item_icons/wpn_shield.png",
	"head": "res://assets/ui/item_icons/arm_helmet.png",
	"chest": "res://assets/ui/item_icons/arm_chest.png",
	"legs": "res://assets/ui/item_icons/arm_legs.png",
	"hands": "res://assets/ui/item_icons/arm_gloves.png",
	"feet": "res://assets/ui/item_icons/arm_boots.png",
	"belt": "res://assets/ui/item_icons/arm_belt.png",
	"cape": "res://assets/ui/item_icons/arm_cape.png",
	"necklace": "res://assets/ui/item_icons/acc_necklace.png",
	"ring_1": "res://assets/ui/item_icons/acc_ring.png",
	"ring_2": "res://assets/ui/item_icons/acc_ring.png",
	"ring": "res://assets/ui/item_icons/acc_ring.png",
	"pet": "res://assets/ui/item_icons/cat_pet.png",
	"mount": "res://assets/ui/item_icons/cat_mount.png",
	"cosmetic": "res://assets/ui/item_icons/cat_cosmetic.png",
	"quest": "res://assets/ui/item_icons/cat_quest.png",
	"gem": "res://assets/ui/item_icons/cat_gem.png",
	"material": "res://assets/ui/item_icons/mkt_materials.png",
	"consumable": "res://assets/ui/item_icons/potion_hp_minor.png",
}


static func get_icon_path(item_id: String, fallback: String = "") -> String:
	var p := str(ITEM_ICONS.get(item_id, ""))
	if not p.is_empty():
		return p
	return fallback


static func get_icon_for_item(item_id: String, category: String = "", equip_slot: String = "", item_name: String = "", fallback: String = "") -> String:
	var direct := str(ITEM_ICONS.get(item_id, ""))
	if not direct.is_empty():
		return direct
	var id_low := item_id.to_lower()
	var nm_low := item_name.to_lower()
	var cat_low := category.to_lower()
	var slot_low := equip_slot.to_lower()

	if id_low.begins_with("egg_") or cat_low == "pet" or nm_low.contains("pet"):
		return CATEGORY_ICONS["pet"]
	if id_low.begins_with("mount_") or cat_low == "mount":
		return CATEGORY_ICONS["mount"]
	if id_low.begins_with("cosmetic_") or cat_low == "cosmetic" or nm_low.contains("wings"):
		return CATEGORY_ICONS["cosmetic"]
	if cat_low == "quest" or id_low.begins_with("quest_"):
		return CATEGORY_ICONS["quest"]
	if id_low.contains("gem") or nm_low.contains("gem"):
		return CATEGORY_ICONS["gem"]

	if slot_low == "main_hand" or cat_low == "weapon":
		if id_low.contains("greatsword") or nm_low.contains("greatsword"):
			return CATEGORY_ICONS["greatsword"]
		if id_low.contains("staff") or nm_low.contains("staff"):
			return CATEGORY_ICONS["staff"]
		if id_low.contains("wand") or nm_low.contains("wand"):
			return CATEGORY_ICONS["wand"]
		if id_low.contains("bow") or nm_low.contains("bow") or id_low.contains("crossbow"):
			return CATEGORY_ICONS["bow"]
		if id_low.contains("eclipse_daggers") or id_low.contains("twin") or nm_low.contains("twin"):
			return CATEGORY_ICONS["dual_daggers"]
		if id_low.contains("dagger") or id_low.contains("dirk") or nm_low.contains("dagger") or nm_low.contains("dirk"):
			return CATEGORY_ICONS["dagger"]
		if id_low.contains("mace") or nm_low.contains("scepter") or nm_low.contains("mace"):
			return CATEGORY_ICONS["mace"]
		return CATEGORY_ICONS["sword"]

	if slot_low == "off_hand":
		if id_low.contains("shield") or nm_low.contains("shield") or nm_low.contains("aegis"):
			return CATEGORY_ICONS["shield"]
		if id_low.contains("grimoire") or id_low.contains("tome") or id_low.contains("codex") or id_low.contains("censer"):
			return CATEGORY_ICONS["wand"]
		if id_low.contains("quiver"):
			return CATEGORY_ICONS["bow"]
		if id_low.contains("dirk") or id_low.contains("dagger"):
			return CATEGORY_ICONS["dagger"]
		return CATEGORY_ICONS["shield"]

	if CATEGORY_ICONS.has(slot_low):
		return CATEGORY_ICONS[slot_low]
	if CATEGORY_ICONS.has(cat_low):
		return CATEGORY_ICONS[cat_low]
	return fallback


static func get_marketplace_icon_path(key: String) -> String:
	return str(MARKETPLACE_ICONS.get(key.to_lower().strip_edges(), ""))
