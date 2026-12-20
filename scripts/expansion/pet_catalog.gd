class_name PetCatalog
extends RefCounted

## Mirrors backend/internal/expansion/pets.go using ONLY verified FBX assets.
## Transparent hatch rates: Rare 75%, Epic 23%, Legendary 2% (zero paid random hatches).

const HATCH_RATES := {"rare": 75, "epic": 23, "legendary": 2}

const RARITY_COLORS := {
	"rare": Color(0.32, 0.68, 1.0),
	"epic": Color(0.76, 0.40, 1.0),
	"legendary": Color(1.0, 0.78, 0.24),
	"gm_legendary": Color(1.0, 0.35, 0.30),
}

const PETS := {
	"pet_ember_slime": {
		"species_id": "pet_ember_slime", "name": "Ember Slime", "rarity": "rare", "role": "attack",
		"skill_name": "Flame Bounce", "skill_desc": "Deals fire splash damage to a nearby monster.",
		"cooldown": 8.0, "vfx_type": "slime", "scale": 0.42, "tint": Color(1.0, 0.45, 0.25),
		"asset_path": "res://extracted_assets/FBX/Slime.fbx",
	},
	"pet_meadow_toad": {
		"species_id": "pet_meadow_toad", "name": "Dewdrop Toad", "rarity": "rare", "role": "heal",
		"skill_name": "Dew Restoration", "skill_desc": "Restores 8% of owner's max HP.",
		"cooldown": 14.0, "vfx_type": "frog", "scale": 0.38, "tint": Color(0.35, 0.92, 0.58),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx",
	},
	"pet_coin_rat": {
		"species_id": "pet_coin_rat", "name": "Lucky Whisker", "rarity": "rare", "role": "gold",
		"skill_name": "Treasure Sniff", "skill_desc": "Collects eligible nearby gold drops automatically.",
		"cooldown": 6.0, "vfx_type": "rat", "scale": 0.40, "tint": Color(0.95, 0.82, 0.42),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx",
	},
	"pet_moonlight_bat": {
		"species_id": "pet_moonlight_bat", "name": "Moonlight Sprite", "rarity": "epic", "role": "mana",
		"skill_name": "Lunar Restoration", "skill_desc": "Restores 12% of owner's max MP.",
		"cooldown": 12.0, "vfx_type": "bat", "scale": 0.38, "tint": Color(0.45, 0.72, 1.0),
		"asset_path": "res://extracted_assets/FBX/Bat.fbx",
	},
	"pet_verdant_wisp": {
		"species_id": "pet_verdant_wisp", "name": "Verdant Wisp", "rarity": "epic", "role": "gather",
		"skill_name": "Nature's Renewal", "skill_desc": "Collects eligible drops and grants brief regen.",
		"cooldown": 10.0, "vfx_type": "wasp", "scale": 0.36, "tint": Color(0.42, 0.96, 0.52),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Wasp.fbx",
	},
	"pet_shadow_spider": {
		"species_id": "pet_shadow_spider", "name": "Shadow Weaver", "rarity": "epic", "role": "buff",
		"skill_name": "Guardian Pulse", "skill_desc": "Grants +10% defense & evasion for 8s.",
		"cooldown": 16.0, "vfx_type": "spider", "scale": 0.35, "tint": Color(0.68, 0.35, 0.96),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx",
	},
	"pet_aether_drake": {
		"species_id": "pet_aether_drake", "name": "Aether Drake", "rarity": "legendary", "role": "attack",
		"skill_name": "Astral Breath", "skill_desc": "Unleashes an astral cone blast and empowers owner.",
		"cooldown": 12.0, "vfx_type": "dragon", "scale": 0.34, "tint": Color(1.0, 0.78, 0.25),
		"asset_path": "res://extracted_assets/FBX/Dragon.fbx",
	},
	"pet_gm_sovereign_dragon": {
		"species_id": "pet_gm_sovereign_dragon", "name": "Sovereign Aether Wyrm", "rarity": "gm_legendary", "role": "buff",
		"skill_name": "Sovereign Command", "skill_desc": "Designated GM testing companion with restorative & diagnostic aura.",
		"cooldown": 8.0, "vfx_type": "dragon", "scale": 0.42, "tint": Color(1.0, 0.32, 0.28),
		"asset_path": "res://extracted_assets/FBX/Dragon.fbx",
	},
}


static func get_pet(species_id: String) -> Dictionary:
	return PETS.get(species_id, PETS["pet_ember_slime"])


static func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity.to_lower(), Color.WHITE)
