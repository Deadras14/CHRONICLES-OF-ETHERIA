class_name MonsterCatalog
extends RefCounted
## Centralized monster definitions, leveled hunting zones around Asteria,
## and balanced non-uniform level/rarity attribute scaling.

const BASELINE_HP_TABLE := {
	1: 100, 2: 140, 3: 190, 4: 250, 5: 330,
	6: 430, 7: 550, 8: 700, 9: 880, 10: 1100,
}

const BASELINE_MP_TABLE := {
	1: 20, 2: 25, 3: 30, 4: 40, 5: 50,
	6: 60, 7: 75, 8: 90, 9: 110, 10: 130,
}

const CLASSIFICATION_RULES := {
	"normal":    {"hp_mult": 1.0,  "mp_mult": 1.0, "xp_mult": 1.0,  "respawn": 30.0},
	"strong":    {"hp_mult": 1.5,  "mp_mult": 1.2, "xp_mult": 1.8,  "respawn": 60.0},
	"rare":      {"hp_mult": 1.5,  "mp_mult": 1.2, "xp_mult": 2.0,  "respawn": 60.0},
	"elite":     {"hp_mult": 3.0,  "mp_mult": 1.5, "xp_mult": 3.5,  "respawn": 180.0},
	"mini_boss": {"hp_mult": 8.0,  "mp_mult": 2.0, "xp_mult": 8.0,  "respawn": 300.0},
	"boss":      {"hp_mult": 20.0, "mp_mult": 3.0, "xp_mult": 15.0, "respawn": 900.0},
}

const ZONE_DEFS := {
	"beginner_meadow": {
		"id": "beginner_meadow",
		"name": "Beginner Meadow",
		"min_level": 1,
		"max_level": 3,
		"center": Vector3(-22.0, 0.0, 24.0),
		"radius": 14.0,
		"color": Color(0.45, 0.90, 0.52),
	},
	"whispering_fields": {
		"id": "whispering_fields",
		"name": "Whispering Fields",
		"min_level": 3,
		"max_level": 5,
		"center": Vector3(26.0, 0.0, 10.0),
		"radius": 15.0,
		"color": Color(0.65, 0.88, 0.42),
	},
	"forest_outskirts": {
		"id": "forest_outskirts",
		"name": "Forest Outskirts",
		"min_level": 5,
		"max_level": 7,
		"center": Vector3(-26.0, 0.0, -14.0),
		"radius": 15.0,
		"color": Color(0.95, 0.78, 0.32),
	},
	"ancient_forest": {
		"id": "ancient_forest",
		"name": "Ancient Forest",
		"min_level": 7,
		"max_level": 10,
		"center": Vector3(-16.0, 0.0, -40.0),
		"radius": 16.0,
		"color": Color(0.98, 0.52, 0.28),
	},
	"forgotten_catacombs": {
		"id": "forgotten_catacombs",
		"name": "Forgotten Catacombs",
		"min_level": 8,
		"max_level": 10,
		"center": Vector3(0.0, 0.0, 0.0),
		"radius": 20.0,
		"color": Color(0.75, 0.45, 0.96),
	},
}

const MONSTER_DEFS := {
	"tiny_slime": {
		"id": "tiny_slime", "name": "Tiny Slime", "type": "slime", "level": 1,
		"zone": "beginner_meadow", "classification": "normal", "personality": "aggressive",
		"base_hp": 72, "base_mp": 35, "base_atk": 6, "base_def": 2, "base_matk": 5, "base_mdef": 2,
		"speed": 2.3, "aggro": 8.5, "range": 2.0, "tint": Color(0.45, 0.92, 0.55),
		"skills": ["slime_bounce_strike", "slime_acid_splash"],
	},
	"meadow_frog": {
		"id": "meadow_frog", "name": "Meadow Toad", "type": "frog", "level": 2,
		"zone": "beginner_meadow", "classification": "normal", "personality": "ambush",
		"base_hp": 84, "base_mp": 40, "base_atk": 8, "base_def": 3, "base_matk": 6, "base_mdef": 3,
		"speed": 2.7, "aggro": 9.0, "range": 2.2, "tint": Color(0.55, 0.85, 0.35),
		"skills": ["frog_tongue_lash", "frog_toxic_leap"],
	},
	"field_rat": {
		"id": "field_rat", "name": "Plague Rat", "type": "rat", "level": 3,
		"zone": "beginner_meadow", "classification": "normal", "personality": "aggressive",
		"base_hp": 92, "base_mp": 35, "base_atk": 9, "base_def": 3, "base_matk": 4, "base_mdef": 2,
		"speed": 3.1, "aggro": 9.5, "range": 2.0, "tint": Color(0.76, 0.68, 0.62),
		"skills": ["rat_gnaw", "rat_quick_scuttle"],
	},
	"field_serpent": {
		"id": "field_serpent", "name": "Field Serpent", "type": "snake", "level": 3,
		"zone": "whispering_fields", "classification": "normal", "personality": "ambush",
		"base_hp": 96, "base_mp": 50, "base_atk": 10, "base_def": 3, "base_matk": 9, "base_mdef": 4,
		"speed": 2.9, "aggro": 10.0, "range": 2.3, "tint": Color(0.58, 0.82, 0.40),
		"skills": ["snake_venom_bite", "snake_coil_strike"],
	},
	"briar_spider": {
		"id": "briar_spider", "name": "Briar Spider", "type": "spider", "level": 4,
		"zone": "whispering_fields", "classification": "normal", "personality": "aggressive",
		"base_hp": 112, "base_mp": 55, "base_atk": 11, "base_def": 4, "base_matk": 10, "base_mdef": 4,
		"speed": 3.1, "aggro": 10.5, "range": 2.3, "tint": Color(0.45, 0.35, 0.58),
		"skills": ["spider_web_shot", "spider_fang_lunge"],
	},
	"gilded_wasp": {
		"id": "gilded_wasp", "name": "Gilded Frontier Wasp", "type": "wasp", "level": 5,
		"zone": "whispering_fields", "classification": "rare", "personality": "ranged",
		"base_hp": 125, "base_mp": 75, "base_atk": 12, "base_def": 4, "base_matk": 14, "base_mdef": 5,
		"speed": 3.6, "aggro": 12.0, "range": 3.6, "tint": Color(1.0, 0.82, 0.25),
		"skills": ["wasp_stinger_dart", "wasp_wind_gust"],
	},
	"dusk_bat": {
		"id": "dusk_bat", "name": "Dusk Bat", "type": "bat", "level": 5,
		"zone": "forest_outskirts", "classification": "normal", "personality": "ranged",
		"base_hp": 108, "base_mp": 70, "base_atk": 11, "base_def": 4, "base_matk": 13, "base_mdef": 5,
		"speed": 3.4, "aggro": 11.5, "range": 3.5, "tint": Color(0.55, 0.45, 0.72),
		"skills": ["bat_sonic_screech", "bat_blood_drain"],
	},
	"venom_adder": {
		"id": "venom_adder", "name": "Venomous Adder", "type": "snake_angry", "level": 6,
		"zone": "forest_outskirts", "classification": "normal", "personality": "aggressive",
		"base_hp": 128, "base_mp": 65, "base_atk": 14, "base_def": 5, "base_matk": 13, "base_mdef": 5,
		"speed": 3.2, "aggro": 11.0, "range": 2.4, "tint": Color(0.75, 0.28, 0.48),
		"skills": ["snake_acid_spit", "snake_venom_bite"],
	},
	"forest_spider": {
		"id": "forest_spider", "name": "Thornwood Spider", "type": "spider", "level": 7,
		"zone": "forest_outskirts", "classification": "normal", "personality": "ambush",
		"base_hp": 140, "base_mp": 70, "base_atk": 15, "base_def": 6, "base_matk": 12, "base_mdef": 5,
		"speed": 3.3, "aggro": 11.5, "range": 2.4, "tint": Color(0.28, 0.55, 0.35),
		"skills": ["spider_web_shot", "spider_fang_lunge"],
	},
	"ancient_wasp": {
		"id": "ancient_wasp", "name": "Venomtail Hornet", "type": "wasp", "level": 8,
		"zone": "ancient_forest", "classification": "normal", "personality": "ranged",
		"base_hp": 145, "base_mp": 85, "base_atk": 16, "base_def": 5, "base_matk": 17, "base_mdef": 6,
		"speed": 3.7, "aggro": 12.5, "range": 3.8, "tint": Color(0.92, 0.36, 0.22),
		"skills": ["wasp_stinger_dart", "wasp_wind_gust"],
	},
	"moss_warden": {
		"id": "moss_warden", "name": "Void-Touched Warden", "type": "skeleton", "level": 9,
		"zone": "ancient_forest", "classification": "elite", "personality": "guardian",
		"base_hp": 195, "base_mp": 100, "base_atk": 18, "base_def": 9, "base_matk": 14, "base_mdef": 7,
		"speed": 2.9, "aggro": 12.5, "range": 2.6, "tint": Color(1.0, 0.72, 0.22),
		"skills": ["skeleton_heavy_slash", "skeleton_bone_shield", "skeleton_piercing_strike"],
	},
	"ancient_wyrmling": {
		"id": "ancient_wyrmling", "name": "Ancient Forest Wyrm", "type": "dragon", "level": 10,
		"zone": "ancient_forest", "classification": "elite", "personality": "guardian",
		"base_hp": 220, "base_mp": 120, "base_atk": 20, "base_def": 9, "base_matk": 22, "base_mdef": 9,
		"speed": 3.1, "aggro": 13.5, "range": 3.8, "tint": Color(0.32, 0.78, 0.56),
		"skills": ["dragon_flame_breath", "dragon_draconic_scales", "dragon_wing_buffet"],
	},
	"skeleton_warrior": {
		"id": "skeleton_warrior", "name": "Skeleton Warrior", "type": "skeleton", "level": 8,
		"zone": "forgotten_catacombs", "classification": "normal", "personality": "guardian",
		"base_hp": 160, "base_mp": 75, "base_atk": 16, "base_def": 7, "base_matk": 10, "base_mdef": 5,
		"speed": 2.9, "aggro": 11.5, "range": 2.4, "tint": Color(0.86, 0.86, 0.90),
		"skills": ["skeleton_heavy_slash", "skeleton_bone_shield"],
	},
	"crypt_guardian": {
		"id": "crypt_guardian", "name": "Crypt Guardian", "type": "skeleton", "level": 10,
		"zone": "forgotten_catacombs", "classification": "elite", "personality": "guardian",
		"base_hp": 215, "base_mp": 120, "base_atk": 20, "base_def": 9, "base_matk": 18, "base_mdef": 8,
		"speed": 3.0, "aggro": 12.5, "range": 2.8, "tint": Color(0.75, 0.42, 0.96),
		"skills": ["skeleton_heavy_slash", "skeleton_bone_shield", "crypt_dark_pulse"],
	},
	"void_titan": {
		"id": "void_titan", "name": "The Void Titan", "type": "dragon", "level": 18,
		"zone": "ancient_forest", "classification": "boss", "personality": "boss",
		"base_hp": 280, "base_mp": 260, "base_atk": 28, "base_def": 12, "base_matk": 32, "base_mdef": 12,
		"speed": 3.0, "aggro": 18.0, "range": 5.0, "tint": Color(1.0, 0.25, 0.15),
		"skills": ["dragon_flame_breath", "dragon_draconic_scales", "dragon_wing_buffet", "crypt_dark_pulse"],
	},
}


static func get_baseline_hp(lv: int) -> int:
	if BASELINE_HP_TABLE.has(lv):
		return int(BASELINE_HP_TABLE[lv])
	return int(round(1100.0 * pow(1.16, float(maxi(lv, 1) - 10))))


static func get_baseline_mp(lv: int) -> int:
	if BASELINE_MP_TABLE.has(lv):
		return int(BASELINE_MP_TABLE[lv])
	return 130 + (maxi(lv, 1) - 10) * 24


static func get_default_respawn(cls: String) -> float:
	var rule: Dictionary = CLASSIFICATION_RULES.get(cls, CLASSIFICATION_RULES["normal"])
	return float(rule.get("respawn", 30.0))


static func get_scaled_config(monster_id: String, pos: Vector3, slot_id: String = "", respawn_override: float = -1.0) -> Dictionary:
	var base: Dictionary = MONSTER_DEFS.get(monster_id, MONSTER_DEFS["tiny_slime"])
	var lv := maxi(int(base.get("level", 1)), 1)
	var cls := str(base.get("classification", "normal"))
	var rule: Dictionary = CLASSIFICATION_RULES.get(cls, CLASSIFICATION_RULES["normal"])
	var hp_mult := float(rule.get("hp_mult", 1.0))
	var mp_mult := float(rule.get("mp_mult", 1.0))
	var xp_mult := float(rule.get("xp_mult", 1.0))
	var respawn := respawn_override if respawn_override > 0.0 else float(rule.get("respawn", 30.0))

	var max_hp := int(round(float(get_baseline_hp(lv)) * hp_mult))
	var max_mp := int(round(float(get_baseline_mp(lv)) * mp_mult))
	var atk := int(round(float(base["base_atk"]) + float(lv - 1) * 2.1))
	var def := int(round(float(base["base_def"]) + float(lv - 1) * 1.3))
	var matk := int(round(float(base["base_matk"]) + float(lv - 1) * 2.0))
	var mdef := int(round(float(base["base_mdef"]) + float(lv - 1) * 1.1))
	var xp := int(round((24.0 + float(lv - 1) * 16.0) * xp_mult))
	var gold := int(round((8.0 + float(lv - 1) * 5.0) * xp_mult))

	return {
		"slot": slot_id,
		"monster_id": monster_id,
		"type": str(base["type"]),
		"name": str(base["name"]),
		"level": lv,
		"zone": str(base["zone"]),
		"classification": cls,
		"personality": str(base["personality"]),
		"elite": cls == "elite" or cls == "mini_boss",
		"boss": cls == "boss",
		"hp": max_hp,
		"mp": max_mp,
		"atk": atk,
		"def": def,
		"matk": matk,
		"mdef": mdef,
		"speed": float(base["speed"]),
		"aggro": float(base["aggro"]),
		"range": float(base["range"]),
		"tint": base["tint"],
		"skills": base["skills"],
		"xp_reward": xp,
		"gold_reward": gold,
		"respawn": respawn,
		"pos": pos,
	}
