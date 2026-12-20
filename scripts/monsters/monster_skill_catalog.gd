class_name MonsterSkillCatalog
extends RefCounted
## Active and passive skills used by monsters with mana costs, cooldowns,
## tactical usage conditions, and VFX colors.

const SKILLS := {
	"slime_bounce_strike": {
		"id": "slime_bounce_strike", "name": "Bounce Strike", "kind": "melee",
		"mana_cost": 8, "cooldown": 4.2, "range": 2.4, "dmg_mult": 1.35,
		"condition": "melee_range", "color": Color(0.45, 0.95, 0.55), "anim": "attack",
	},
	"slime_acid_splash": {
		"id": "slime_acid_splash", "name": "Acid Splash", "kind": "aoe",
		"mana_cost": 12, "cooldown": 6.5, "range": 3.2, "dmg_mult": 1.25,
		"condition": "always", "color": Color(0.55, 0.98, 0.30), "anim": "attack",
	},
	"frog_tongue_lash": {
		"id": "frog_tongue_lash", "name": "Tongue Lash", "kind": "ranged",
		"mana_cost": 10, "cooldown": 4.8, "range": 5.2, "dmg_mult": 1.25,
		"condition": "ranged_gap", "color": Color(0.95, 0.45, 0.55), "anim": "attack",
	},
	"frog_toxic_leap": {
		"id": "frog_toxic_leap", "name": "Toxic Leap", "kind": "dash",
		"mana_cost": 12, "cooldown": 6.0, "range": 4.8, "dmg_mult": 1.40,
		"condition": "ranged_gap", "color": Color(0.52, 0.88, 0.35), "anim": "attack",
	},
	"rat_gnaw": {
		"id": "rat_gnaw", "name": "Feral Gnaw", "kind": "melee",
		"mana_cost": 8, "cooldown": 3.8, "range": 2.2, "dmg_mult": 1.40,
		"condition": "melee_range", "color": Color(0.95, 0.40, 0.30), "anim": "attack",
	},
	"rat_quick_scuttle": {
		"id": "rat_quick_scuttle", "name": "Quick Scuttle", "kind": "buff",
		"mana_cost": 10, "cooldown": 8.0, "range": 0.0, "dmg_mult": 0.0,
		"condition": "low_hp_buff", "color": Color(0.95, 0.82, 0.40), "anim": "idle",
		"buff_name": "Frenzy", "buff_dur": 5.0,
	},
	"snake_venom_bite": {
		"id": "snake_venom_bite", "name": "Venom Bite", "kind": "melee",
		"mana_cost": 12, "cooldown": 4.5, "range": 2.5, "dmg_mult": 1.45,
		"condition": "melee_range", "color": Color(0.65, 0.95, 0.32), "anim": "attack",
	},
	"snake_coil_strike": {
		"id": "snake_coil_strike", "name": "Coil Strike", "kind": "aoe",
		"mana_cost": 14, "cooldown": 6.0, "range": 3.0, "dmg_mult": 1.35,
		"condition": "melee_range", "color": Color(0.45, 0.85, 0.35), "anim": "attack",
	},
	"snake_acid_spit": {
		"id": "snake_acid_spit", "name": "Acid Spit", "kind": "ranged",
		"mana_cost": 15, "cooldown": 5.0, "range": 6.2, "dmg_mult": 1.35,
		"condition": "ranged_gap", "color": Color(0.75, 0.96, 0.25), "anim": "attack",
	},
	"spider_web_shot": {
		"id": "spider_web_shot", "name": "Web Shot", "kind": "ranged",
		"mana_cost": 14, "cooldown": 5.5, "range": 6.0, "dmg_mult": 1.25,
		"condition": "ranged_gap", "color": Color(0.88, 0.90, 0.98), "anim": "attack",
	},
	"spider_fang_lunge": {
		"id": "spider_fang_lunge", "name": "Fang Lunge", "kind": "dash",
		"mana_cost": 15, "cooldown": 5.8, "range": 5.0, "dmg_mult": 1.45,
		"condition": "ranged_gap", "color": Color(0.68, 0.32, 0.88), "anim": "attack",
	},
	"wasp_stinger_dart": {
		"id": "wasp_stinger_dart", "name": "Stinger Dart", "kind": "ranged",
		"mana_cost": 14, "cooldown": 4.2, "range": 6.8, "dmg_mult": 1.35,
		"condition": "ranged_gap", "color": Color(1.0, 0.85, 0.25), "anim": "attack",
	},
	"wasp_wind_gust": {
		"id": "wasp_wind_gust", "name": "Wind Gust", "kind": "aoe",
		"mana_cost": 18, "cooldown": 6.5, "range": 3.8, "dmg_mult": 1.40,
		"condition": "always", "color": Color(0.55, 0.95, 0.72), "anim": "attack",
	},
	"bat_sonic_screech": {
		"id": "bat_sonic_screech", "name": "Sonic Screech", "kind": "aoe",
		"mana_cost": 16, "cooldown": 5.5, "range": 4.2, "dmg_mult": 1.30,
		"condition": "always", "color": Color(0.65, 0.45, 0.98), "anim": "attack",
	},
	"bat_blood_drain": {
		"id": "bat_blood_drain", "name": "Blood Drain", "kind": "heal",
		"mana_cost": 18, "cooldown": 7.5, "range": 3.5, "dmg_mult": 1.20,
		"condition": "low_hp_heal", "color": Color(0.95, 0.25, 0.35), "anim": "attack",
		"heal_pct": 0.14,
	},
	"skeleton_heavy_slash": {
		"id": "skeleton_heavy_slash", "name": "Heavy Slash", "kind": "melee",
		"mana_cost": 18, "cooldown": 4.8, "range": 2.8, "dmg_mult": 1.55,
		"condition": "melee_range", "color": Color(1.0, 0.52, 0.22), "anim": "attack",
	},
	"skeleton_bone_shield": {
		"id": "skeleton_bone_shield", "name": "Bone Shield", "kind": "buff",
		"mana_cost": 22, "cooldown": 10.0, "range": 0.0, "dmg_mult": 0.0,
		"condition": "low_hp_buff", "color": Color(0.85, 0.88, 0.95), "anim": "idle",
		"buff_name": "Bone Shield", "buff_dur": 6.0,
	},
	"skeleton_piercing_strike": {
		"id": "skeleton_piercing_strike", "name": "Piercing Strike", "kind": "dash",
		"mana_cost": 20, "cooldown": 6.2, "range": 5.2, "dmg_mult": 1.50,
		"condition": "ranged_gap", "color": Color(1.0, 0.72, 0.25), "anim": "attack",
	},
	"crypt_dark_pulse": {
		"id": "crypt_dark_pulse", "name": "Dark Pulse", "kind": "aoe",
		"mana_cost": 28, "cooldown": 7.0, "range": 4.8, "dmg_mult": 1.65,
		"condition": "always", "color": Color(0.62, 0.25, 0.96), "anim": "attack",
	},
	"dragon_flame_breath": {
		"id": "dragon_flame_breath", "name": "Flame Breath", "kind": "ranged",
		"mana_cost": 30, "cooldown": 5.5, "range": 7.5, "dmg_mult": 1.60,
		"condition": "ranged_gap", "color": Color(1.0, 0.38, 0.18), "anim": "attack2",
	},
	"dragon_wing_buffet": {
		"id": "dragon_wing_buffet", "name": "Wing Buffet", "kind": "aoe",
		"mana_cost": 26, "cooldown": 6.8, "range": 4.8, "dmg_mult": 1.50,
		"condition": "melee_range", "color": Color(0.82, 0.65, 1.0), "anim": "attack2",
	},
	"dragon_draconic_scales": {
		"id": "dragon_draconic_scales", "name": "Draconic Scales", "kind": "buff",
		"mana_cost": 25, "cooldown": 11.0, "range": 0.0, "dmg_mult": 0.0,
		"condition": "low_hp_buff", "color": Color(0.95, 0.75, 0.22), "anim": "idle",
		"buff_name": "Draconic Scales", "buff_dur": 6.5,
	},
}


static func get_skill(skill_id: String) -> Dictionary:
	return SKILLS.get(skill_id, {})
