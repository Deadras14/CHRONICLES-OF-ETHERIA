class_name MountCatalog
extends RefCounted
## Centralized Mount Catalog (Phase 49 Addition).
## Uses verified non-humanoid creature assets from extracted_assets/.
## All mounts are obtainable through free-to-play gameplay; mounts provide
## transportation speed only (zero combat/PvP stat advantage).

const RARITY_COLORS := {
	"common": Color(0.82, 0.85, 0.90),
	"uncommon": Color(0.36, 0.86, 0.52),
	"rare": Color(0.35, 0.68, 1.0),
	"epic": Color(0.76, 0.45, 0.98),
	"legendary": Color(1.0, 0.78, 0.26),
}

const PROHIBITED_MAPS := ["forgotten_catacombs", "raid_vorath_lair", "pvp_arena"]

const MOUNTS := {
	# --- Common ---
	"mount_meadow_runner": {
		"mount_id": "mount_meadow_runner", "name": "Meadow Runner", "rarity": "common",
		"acquisition": "Beginner Quest / Asteria Stable NPC",
		"speed_mult": 1.35, "sprint_mult": 1.55, "saddle_y": 1.54, "scale": 1.0,
		"tint": Color(0.96, 0.92, 0.88),
		"asset_path": "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_riding_horse.glb",
		"saddle_bone": "riding_horse_saddle_seat",
		"idle_anim": "riding_horse_idle", "walk_anim": "riding_horse_trot", "move_anim": "riding_horse_gallop",
	},
	"mount_crimson_raptor": {
		"mount_id": "mount_crimson_raptor", "name": "Crimson Velociraptor", "rarity": "uncommon",
		"acquisition": "Whispering Fields Hunt / Asteria Stable",
		"speed_mult": 1.35, "sprint_mult": 1.60, "saddle_y": 1.42, "scale": 1.0,
		"tint": Color(1.0, 0.90, 0.86),
		"asset_path": "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_raptor.glb",
		"saddle_bone": "raptor_saddle_seat",
		"idle_anim": "raptor_idle", "walk_anim": "raptor_trot", "move_anim": "raptor_gallop",
	},
	"mount_stylized_warhorse": {
		"mount_id": "mount_stylized_warhorse", "name": "Asteria Charger", "rarity": "rare",
		"acquisition": "Frontier Cavalry Achievement / Asteria Stable",
		"speed_mult": 1.35, "sprint_mult": 1.62, "saddle_y": 1.54, "scale": 1.05,
		"tint": Color(0.90, 0.94, 1.0),
		"asset_path": "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_riding_horse.glb",
		"saddle_bone": "riding_horse_saddle_seat",
		"idle_anim": "riding_horse_idle", "walk_anim": "riding_horse_trot", "move_anim": "riding_horse_gallop",
	},
	"mount_forest_stag": {
		"mount_id": "mount_forest_stag", "name": "Forest Stag", "rarity": "common",
		"acquisition": "Asteria Stable (Earned Gold)",
		"speed_mult": 1.35, "sprint_mult": 1.55, "saddle_y": 0.85, "scale": 1.35,
		"tint": Color(0.78, 0.62, 0.44),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx",
		"idle_anim": "Armature|Rat_Idle", "move_anim": "Armature|Rat_Run",
	},
	"mount_highland_wolf": {
		"mount_id": "mount_highland_wolf", "name": "Highland Wolf", "rarity": "common",
		"acquisition": "Early Progression Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.55, "saddle_y": 0.92, "scale": 1.15,
		"tint": Color(0.84, 0.86, 0.90),
		"asset_path": "res://assets/creatures/fantasy_forge/ashen_direwolf.glb",
		"idle_anim": "AshenDirewolf_Skeleton__Idle", "move_anim": "AshenDirewolf_Skeleton__Run",
	},
	# --- Uncommon ---
	"mount_silvermane_wolf": {
		"mount_id": "mount_silvermane_wolf", "name": "Silvermane Wolf", "rarity": "uncommon",
		"acquisition": "Whispering Fields Hunting Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.58, "saddle_y": 0.95, "scale": 1.20,
		"tint": Color(0.88, 0.92, 1.0),
		"asset_path": "res://assets/creatures/fantasy_forge/ashen_direwolf.glb",
		"idle_anim": "AshenDirewolf_Skeleton__Idle", "move_anim": "AshenDirewolf_Skeleton__Run",
	},
	"mount_emberhorn_deer": {
		"mount_id": "mount_emberhorn_deer", "name": "Emberhorn Deer", "rarity": "uncommon",
		"acquisition": "Frontier Side Quest / Crafting",
		"speed_mult": 1.35, "sprint_mult": 1.58, "saddle_y": 0.80, "scale": 1.25,
		"tint": Color(0.96, 0.56, 0.30),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx",
		"idle_anim": "Armature|Frog_Idle", "move_anim": "Armature|Frog_Jump",
	},
	# --- Rare ---
	"mount_frostmane_wolf": {
		"mount_id": "mount_frostmane_wolf", "name": "Frostmane Wolf", "rarity": "rare",
		"acquisition": "Elite Monster Reward / Exploration Milestone",
		"speed_mult": 1.35, "sprint_mult": 1.60, "saddle_y": 0.95, "scale": 1.22,
		"tint": Color(0.60, 0.86, 1.0),
		"asset_path": "res://assets/creatures/fantasy_forge/ashen_direwolf.glb",
		"idle_anim": "AshenDirewolf_Skeleton__Idle", "move_anim": "AshenDirewolf_Skeleton__Run",
	},
	"mount_moonlight_stag": {
		"mount_id": "mount_moonlight_stag", "name": "Moonlight Stag", "rarity": "rare",
		"acquisition": "Dungeon Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.60, "saddle_y": 0.80, "scale": 1.28,
		"tint": Color(0.68, 0.78, 1.0),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx",
		"idle_anim": "Armature|Frog_Idle", "move_anim": "Armature|Frog_Jump",
	},
	"mount_storm_runner": {
		"mount_id": "mount_storm_runner", "name": "Storm Runner", "rarity": "rare",
		"acquisition": "Rare Open-World Drop",
		"speed_mult": 1.35, "sprint_mult": 1.60, "saddle_y": 1.54, "scale": 1.04,
		"tint": Color(0.55, 0.88, 0.98),
		"asset_path": "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_riding_horse.glb",
		"saddle_bone": "riding_horse_saddle_seat",
		"idle_anim": "riding_horse_idle", "walk_anim": "riding_horse_trot", "move_anim": "riding_horse_gallop",
	},
	# --- Epic ---
	"mount_celestial_griffin": {
		"mount_id": "mount_celestial_griffin", "name": "Celestial Griffin", "rarity": "epic",
		"acquisition": "Dungeon Boss / High-Level Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.62, "saddle_y": 1.20, "scale": 1.05,
		"is_flying": true, "hover_height": 0.95, "bob_amp": 0.14,
		"tint": Color(0.76, 0.86, 1.0),
		"asset_path": "res://assets/creatures/fantasy_forge/creature_highland_gryphon.glb",
		"idle_anim": "HighlandGryphon_Skeleton__Flight", "move_anim": "HighlandGryphon_Skeleton__Flight",
	},
	"mount_shadow_panther": {
		"mount_id": "mount_shadow_panther", "name": "Shadow Panther", "rarity": "epic",
		"acquisition": "Special Quest Chain / World Event",
		"speed_mult": 1.35, "sprint_mult": 1.62, "saddle_y": 0.85, "scale": 1.25,
		"tint": Color(0.42, 0.28, 0.62),
		"asset_path": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx",
		"idle_anim": "HumanArmature|Spider_Idle", "move_anim": "HumanArmature|Spider_Walk",
	},
	"mount_ancient_guardian_beast": {
		"mount_id": "mount_ancient_guardian_beast", "name": "Ancient Guardian Beast", "rarity": "epic",
		"acquisition": "Ancient Forest World Event",
		"speed_mult": 1.35, "sprint_mult": 1.62, "saddle_y": 1.25, "scale": 0.95,
		"tint": Color(0.65, 0.88, 0.68),
		"asset_path": "res://assets/creatures/fantasy_forge/creature_knotted_ent.glb",
		"idle_anim": "Oldroot thirty-bone living wood rig__Idle", "move_anim": "Oldroot thirty-bone living wood rig__SlowStride",
	},
	# --- Legendary ---
	"mount_ethereal_dragon": {
		"mount_id": "mount_ethereal_dragon", "name": "ETHEREAL DRAGON", "rarity": "legendary",
		"acquisition": "Extremely Rare Raid Boss / Field MVP / Legendary Questline",
		"speed_mult": 1.35, "sprint_mult": 1.65, "saddle_y": 1.35, "scale": 1.45,
		"is_flying": true, "hover_height": 1.15, "bob_amp": 0.16,
		"tint": Color(0.92, 0.78, 1.0),
		"aura_color": Color(0.88, 0.65, 1.0),
		"asset_path": "res://extracted_assets/FBX/Dragon.fbx",
		"idle_anim": "DragonArmature|Dragon_Flying", "move_anim": "DragonArmature|Dragon_Flying",
	},
	"mount_void_phoenix": {
		"mount_id": "mount_void_phoenix", "name": "VOID PHOENIX", "rarity": "legendary",
		"acquisition": "Extremely Rare Field MVP / Seasonal Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.65, "saddle_y": 1.30, "scale": 1.40,
		"is_flying": true, "hover_height": 1.15, "bob_amp": 0.16,
		"tint": Color(0.95, 0.35, 0.65),
		"aura_color": Color(0.98, 0.42, 0.72),
		"asset_path": "res://extracted_assets/FBX/Dragon.fbx",
		"idle_anim": "DragonArmature|Dragon_Flying", "move_anim": "DragonArmature|Dragon_Flying",
	},
	"mount_celestial_lion": {
		"mount_id": "mount_celestial_lion", "name": "CELESTIAL LION", "rarity": "legendary",
		"acquisition": "Legendary Mount Questline / Collection Achievement",
		"speed_mult": 1.35, "sprint_mult": 1.65, "saddle_y": 1.25, "scale": 1.38,
		"is_flying": true, "hover_height": 1.05, "bob_amp": 0.14,
		"tint": Color(1.0, 0.86, 0.42),
		"aura_color": Color(1.0, 0.85, 0.36),
		"asset_path": "res://extracted_assets/FBX/Dragon.fbx",
		"idle_anim": "DragonArmature|Dragon_Flying", "move_anim": "DragonArmature|Dragon_Flying",
	},
}


static func get_all_mounts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in MOUNTS.keys():
		out.append((MOUNTS[k] as Dictionary).duplicate(true))
	return out


static func get_mount(mount_id: String) -> Dictionary:
	return (MOUNTS.get(mount_id, {}) as Dictionary).duplicate(true)


static func is_mount_allowed_on_map(map_id: String) -> bool:
	return not (map_id.to_lower().strip_edges() in PROHIBITED_MAPS)


static func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity.to_lower().strip_edges(), Color.WHITE)
