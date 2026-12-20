class_name RaidConfig
extends RefCounted
## Centralized data-driven configuration for Chronicles of Etheria Raids & World Bosses.

const SUPPORTED_PARTY_SIZES: Array[int] = [5, 10, 15, 20]

const DIFFICULTIES := {
	"normal": {
		"id": "normal",
		"label": "Normal",
		"base_hp": 50000,
		"per_player_factor": 0.35,
		"dmg_mult": 1.0,
		"enrage_sec": 600,
		"gold": 450,
		"xp": 2500,
		"loot_summary": "Void Dragon Scales, Pet Evolution Core, Voidforged Epic Gear",
	},
	"hard": {
		"id": "hard",
		"label": "Hard",
		"base_hp": 95000,
		"per_player_factor": 0.40,
		"dmg_mult": 1.25,
		"enrage_sec": 480,
		"gold": 850,
		"xp": 4800,
		"loot_summary": "Void Drake Pet Egg, Voidforged Epic Weapon, Protection Stones",
	},
	"elite": {
		"id": "elite",
		"label": "Elite",
		"base_hp": 160000,
		"per_player_factor": 0.45,
		"dmg_mult": 1.55,
		"enrage_sec": 420,
		"gold": 1400,
		"xp": 8000,
		"loot_summary": "Void Drake Egg, Vorath Legendary Blade (F2P), Void Aura Crest Cosmetic",
	},
}

const VORATH_PHASES := {
	1: {
		"phase": 1,
		"title": "PHASE 1 — AWAKENING",
		"hp_threshold": 1.00,
		"attacks": ["claw_strike", "tail_sweep"],
		"banner": "Vorath awakens from the Obsidian Rift! Establish frontline positioning.",
		"aura_color": Color(0.56, 0.25, 0.92),
	},
	2: {
		"phase": 2,
		"title": "PHASE 2 — VOID ASSAULT",
		"hp_threshold": 0.75,
		"attacks": ["claw_strike", "tail_sweep", "void_breath", "ground_rupture"],
		"banner": "PHASE 2: VOID ASSAULT — Watch Vorath's directional Void Breath and Ground Ruptures!",
		"aura_color": Color(0.72, 0.22, 0.98),
	},
	3: {
		"phase": 3,
		"title": "PHASE 3 — CORRUPTED ENERGY",
		"hp_threshold": 0.45,
		"attacks": ["claw_strike", "void_breath", "ground_rupture", "void_meteor"],
		"banner": "PHASE 3: CORRUPTED ENERGY — Dodge Void Meteors and clear Voidling reinforcements!",
		"aura_color": Color(0.88, 0.18, 0.75),
	},
	4: {
		"phase": 4,
		"title": "PHASE 4 — FINAL AWAKENING",
		"hp_threshold": 0.20,
		"attacks": ["claw_strike", "tail_sweep", "void_breath", "void_meteor", "dragons_fury"],
		"banner": "PHASE 4: FINAL AWAKENING — Interrupt Dragon's Fury or enter Golden Safe Zones!",
		"aura_color": Color(1.0, 0.78, 0.22),
	},
}

const VORATH_ATTACKS := {
	"claw_strike": {
		"id": "claw_strike",
		"name": "Obsidian Claw Strike",
		"shape": "cone",
		"windup": 1.0,
		"recovery": 0.8,
		"cooldown": 3.5,
		"range": 7.5,
		"angle_deg": 75.0,
		"damage": 48,
		"interruptible": false,
		"warning": "Vorath raises its obsidian claws! Step out of the frontal arc!",
		"color": Color(0.95, 0.30, 0.25, 0.60),
	},
	"tail_sweep": {
		"id": "tail_sweep",
		"name": "Abyssal Tail Sweep",
		"shape": "ring",
		"windup": 1.35,
		"recovery": 1.0,
		"cooldown": 6.5,
		"range": 9.2,
		"angle_deg": 360.0,
		"damage": 62,
		"interruptible": false,
		"warning": "Abyssal Tail Sweep incoming! Clear the immediate perimeter!",
		"color": Color(0.85, 0.22, 0.55, 0.55),
	},
	"void_breath": {
		"id": "void_breath",
		"name": "Void Breath",
		"shape": "cone",
		"windup": 1.8,
		"recovery": 1.2,
		"cooldown": 9.5,
		"range": 16.5,
		"angle_deg": 55.0,
		"damage": 88,
		"interruptible": true,
		"warning": "Vorath inhales corrupted aether — VOID BREATH! Flank or interrupt!",
		"color": Color(0.58, 0.16, 0.96, 0.62),
	},
	"ground_rupture": {
		"id": "ground_rupture",
		"name": "Ground Rupture",
		"shape": "circle",
		"windup": 1.6,
		"recovery": 0.9,
		"cooldown": 8.0,
		"range": 5.5,
		"angle_deg": 360.0,
		"damage": 74,
		"interruptible": false,
		"warning": "Ground Rupture beneath targeted raiders! Move out of the fissure!",
		"color": Color(0.75, 0.18, 0.90, 0.58),
	},
	"void_meteor": {
		"id": "void_meteor",
		"name": "Void Meteor Barrage",
		"shape": "meteors",
		"windup": 2.1,
		"recovery": 1.1,
		"cooldown": 12.0,
		"range": 4.2,
		"meteor_count": 4,
		"damage": 95,
		"interruptible": false,
		"warning": "VOID METEORS falling! Evade the violet impact zones!",
		"color": Color(0.68, 0.12, 1.0, 0.65),
	},
	"dragons_fury": {
		"id": "dragons_fury",
		"name": "Dragon's Fury",
		"shape": "arena_safe_zones",
		"windup": 3.0,
		"recovery": 2.0,
		"cooldown": 18.0,
		"range": 24.0,
		"safe_radius": 3.8,
		"damage": 145,
		"interruptible": true,
		"warning": "DRAGON'S FURY! Interrupt Vorath or stand inside the Golden Sanctum Rings!",
		"color": Color(0.95, 0.15, 0.35, 0.68),
	},
}

const CLASS_RAID_ROLES := {
	"Warrior": "Frontline Tank • Taunt & Boss Positioning • Interrupts • Mitigation",
	"Mage": "Arcane Burst • Void Weakness Exploitation • AoE Add Control",
	"Archer": "Precision Ranged DPS • Weak-Point Crits • Priority Voidling Elimination",
	"Thief": "High Mobility • Burst Strikes • Strategic Interrupts • Armor Debuffs",
	"Cleric": "Raid Healing • Debuff Cleansing • Sanctuary Shields • Resurrection",
}


static func compute_scaled_hp(difficulty: String, participant_count: int) -> int:
	var cfg: Dictionary = DIFFICULTIES.get(difficulty.to_lower(), DIFFICULTIES["normal"])
	var pcount := clampi(participant_count, 1, 20)
	var mult := 1.0 + float(cfg["per_player_factor"]) * float(pcount - 1)
	return int(round(float(cfg["base_hp"]) * mult))


static func compute_phase(current_hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var ratio := float(current_hp) / float(max_hp)
	if ratio <= 0.20:
		return 4
	if ratio <= 0.45:
		return 3
	if ratio <= 0.75:
		return 2
	return 1
