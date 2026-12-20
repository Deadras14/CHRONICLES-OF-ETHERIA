class_name ClassCatalog
extends RefCounted

## Data-driven definitions for the 5 initial Chronicles of Etheria classes,
## mapped strictly to existing KayKit Adventurers 1.0 GLB models & meshes.

const MODEL_PATHS := {
	"knight": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb",
	"barbarian": "res://assets/characters/kaykit_adventurers/Characters/gltf/Barbarian.glb",
	"mage": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
	"rogue": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb",
	"rogue_hooded": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb",
}

const OUTFIT_TINTS := {
	"default": {"label": "Classic", "color": Color(1.0, 1.0, 1.0, 1.0)},
	"sapphire": {"label": "Sapphire", "color": Color(0.74, 0.85, 1.12, 1.0)},
	"crimson": {"label": "Crimson", "color": Color(1.12, 0.76, 0.76, 1.0)},
	"emerald": {"label": "Emerald", "color": Color(0.76, 1.08, 0.84, 1.0)},
	"gold": {"label": "Sanctuary Gold", "color": Color(1.14, 1.02, 0.74, 1.0)},
	"obsidian": {"label": "Obsidian", "color": Color(0.66, 0.68, 0.76, 1.0)},
}

const CLASSES := [
	{
		"id": "warrior",
		"name": "Warrior",
		"role": "Front-line Tank / Melee",
		"description": "Armored vanguard wielding sword and shield with high defense and durability.",
		"asset_note": "Uses KayKit Knight.glb or Barbarian.glb.",
		"base_stats": {"hp": 140, "sp": 40, "str": 14, "agi": 8, "vit": 15, "int": 5, "dex": 9},
		"model_variants": [
			{"id": "knight", "label": "Knight"},
			{"id": "barbarian", "label": "Barbarian"},
		],
		"weapon_styles": [
			{"id": "sword_shield", "label": "Sword & Shield"},
			{"id": "greatsword", "label": "Greatsword"},
			{"id": "axe_shield", "label": "Axe & Shield"},
		],
		"default_appearance": {
			"model_variant": "knight",
			"show_headgear": true,
			"show_cape": true,
			"outfit_tint": "default",
			"weapon_style": "sword_shield",
		},
	},
	{
		"id": "mage",
		"name": "Mage",
		"role": "Arcane Spellcaster",
		"description": "Scholar of the Veil who channels high-mana elemental sorcery from afar.",
		"asset_note": "Uses KayKit Mage.glb.",
		"base_stats": {"hp": 85, "sp": 120, "str": 5, "agi": 8, "vit": 7, "int": 16, "dex": 11},
		"model_variants": [
			{"id": "mage", "label": "Arcanist"},
		],
		"weapon_styles": [
			{"id": "staff", "label": "Arcane Staff"},
			{"id": "wand_tome", "label": "Wand & Tome"},
		],
		"default_appearance": {
			"model_variant": "mage",
			"show_headgear": true,
			"show_cape": true,
			"outfit_tint": "sapphire",
			"weapon_style": "staff",
		},
	},
	{
		"id": "archer",
		"name": "Archer",
		"role": "Ranged Precision",
		"description": "Sharp-eyed marksman specializing in ranged physical strikes and mobility.",
		"asset_note": "Uses KayKit Rogue.glb / Rogue_Hooded.glb with crossbows (no bow mesh in pack).",
		"base_stats": {"hp": 100, "sp": 65, "str": 9, "agi": 13, "vit": 8, "int": 7, "dex": 16},
		"model_variants": [
			{"id": "rogue_hooded", "label": "Hooded Ranger"},
			{"id": "rogue", "label": "Scout"},
		],
		"weapon_styles": [
			{"id": "heavy_crossbow", "label": "Heavy Crossbow"},
			{"id": "hand_crossbow", "label": "Hand Crossbow"},
		],
		"default_appearance": {
			"model_variant": "rogue_hooded",
			"show_headgear": true,
			"show_cape": true,
			"outfit_tint": "emerald",
			"weapon_style": "heavy_crossbow",
		},
	},
	{
		"id": "thief",
		"name": "Thief",
		"role": "Agile Critical Assassin",
		"description": "Swift dual-blade skirmisher built around evasion and critical strikes.",
		"asset_note": "Uses KayKit Rogue.glb / Rogue_Hooded.glb with dual daggers.",
		"base_stats": {"hp": 95, "sp": 60, "str": 10, "agi": 16, "vit": 7, "int": 6, "dex": 14},
		"model_variants": [
			{"id": "rogue", "label": "Shadow"},
			{"id": "rogue_hooded", "label": "Hooded"},
		],
		"weapon_styles": [
			{"id": "dual_daggers", "label": "Dual Daggers"},
			{"id": "dagger_throw", "label": "Dagger & Throwing"},
		],
		"default_appearance": {
			"model_variant": "rogue",
			"show_headgear": false,
			"show_cape": true,
			"outfit_tint": "obsidian",
			"weapon_style": "dual_daggers",
		},
	},
	{
		"id": "cleric",
		"name": "Cleric",
		"role": "Support & Healing",
		"description": "Sanctuary acolyte wielding restorative blessings and defensive wards.",
		"asset_note": "Uses KayKit Mage.glb with Wand & Open Spellbook (no dedicated Cleric model in pack).",
		"base_stats": {"hp": 110, "sp": 105, "str": 7, "agi": 8, "vit": 11, "int": 14, "dex": 10},
		"model_variants": [
			{"id": "mage", "label": "Acolyte"},
		],
		"weapon_styles": [
			{"id": "wand_tome", "label": "Wand & Open Tome"},
			{"id": "staff", "label": "Sanctuary Staff"},
		],
		"default_appearance": {
			"model_variant": "mage",
			"show_headgear": false,
			"show_cape": true,
			"outfit_tint": "gold",
			"weapon_style": "wand_tome",
		},
	},
]


static func get_all_classes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CLASSES:
		out.append((c as Dictionary).duplicate(true))
	return out


static func get_class_def(class_id: String) -> Dictionary:
	var normalized := class_id.strip_edges().to_lower()
	for c in CLASSES:
		if str(c["id"]) == normalized:
			return (c as Dictionary).duplicate(true)
	return (CLASSES[0] as Dictionary).duplicate(true)


static func get_model_path(variant_id: String) -> String:
	return str(MODEL_PATHS.get(variant_id, MODEL_PATHS["knight"]))


static func has_dedicated_female_model(_class_id: String) -> bool:
	## KayKit Adventurers 1.0 contains stylized unisex rigs only (no separate female anatomical GLBs).
	return false


static func get_preferred_variant_for_gender(class_id: String, gender: String) -> String:
	var cid := class_id.strip_edges().to_lower()
	var is_fem := gender.strip_edges().to_lower() == "female"
	match cid:
		"warrior":
			return "barbarian" if is_fem else "knight"
		"archer":
			return "rogue" if is_fem else "rogue_hooded"
		"thief":
			return "rogue_hooded" if is_fem else "rogue"
		_:
			return str(get_class_def(cid).get("default_appearance", {}).get("model_variant", "mage"))


static func get_tint_color(tint_id: String) -> Color:
	var entry: Dictionary = OUTFIT_TINTS.get(tint_id, OUTFIT_TINTS["default"])
	return entry.get("color", Color.WHITE) as Color


static func get_tint_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in ["default", "sapphire", "crimson", "emerald", "gold", "obsidian"]:
		var entry: Dictionary = OUTFIT_TINTS[k]
		out.append({"id": k, "label": str(entry["label"]), "color": entry["color"]})
	return out
