class_name JobAdvancementCatalog
extends RefCounted

## Mirrors backend/internal/expansion/jobs.go — 5 playable classes × 4 job advancement stages.

const JOB_TREES := {
	"warrior": [
		{"stage": 1, "title": "Vanguard Recruit", "min_level": 1, "role": "Frontline Bruiser", "mechanic": "Guard Stance & Counter", "synergy": "Holds frontline threat", "ultimate": "Power Strike"},
		{"stage": 2, "title": "Iron Sentinel", "min_level": 15, "role": "Fortress Tank", "mechanic": "Bulwark Mitigation & Bash Interrupt", "synergy": "Interrupts boss channels & protects allies", "ultimate": "Whirlwind"},
		{"stage": 3, "title": "Dawnbreaker Warlord", "min_level": 40, "role": "Battlefield Commander", "mechanic": "Armor Shatter & Rallying Warcry", "synergy": "Amplifies party physical burst windows", "ultimate": "Earth Shatter"},
		{"stage": 4, "title": "Sovereign Aegis", "min_level": 70, "role": "Elite Guardian", "mechanic": "Unbreakable Bastion & Radiant Judgment", "synergy": "Absorbs raid-wide hazards for party", "ultimate": "Judgment"},
	],
	"mage": [
		{"stage": 1, "title": "Aether Initiate", "min_level": 1, "role": "Elemental Caster", "mechanic": "Elemental Bolt & Burn", "synergy": "Consistent magical damage", "ultimate": "Fireball"},
		{"stage": 2, "title": "Arcane Weaver", "min_level": 15, "role": "Control Specialist", "mechanic": "Frost-Fire Shatter Combos", "synergy": "Slows & freezes enemy waves", "ultimate": "Arcane Burst"},
		{"stage": 3, "title": "Astral Tempest", "min_level": 40, "role": "AoE Nuker & Debuffer", "mechanic": "Spell Resonance & Vulnerability", "synergy": "Applies elemental vulnerability during burn phases", "ultimate": "Meteor Storm"},
		{"stage": 4, "title": "Ethereal Archon", "min_level": 70, "role": "Grand Arcanist", "mechanic": "Core Convergence & Time Dilation", "synergy": "Accelerates party cooldowns & bursts adds", "ultimate": "Supernova"},
	],
	"archer": [
		{"stage": 1, "title": "Frontier Scout", "min_level": 1, "role": "Ranged Striker", "mechanic": "Steady Aim & Evasive Step", "synergy": "Eliminates distant threats", "ultimate": "Piercing Shot"},
		{"stage": 2, "title": "Gale Marksman", "min_level": 15, "role": "Precision & Trap Control", "mechanic": "Snare Traps & Wind Step", "synergy": "Roots flanking mobs & reveals weak points", "ultimate": "Wind Barrage"},
		{"stage": 3, "title": "Sylvan Deadeye", "min_level": 40, "role": "Weak-Point Specialist", "mechanic": "Marked Target Crit Chain", "synergy": "Breaks boss weak points & boosts party crit", "ultimate": "Arrow Rain"},
		{"stage": 4, "title": "Celestial Ranger", "min_level": 70, "role": "Apex Sharpshooter", "mechanic": "Starfall Salvo & Gale Aura", "synergy": "Grants party haste & deletes priority targets", "ultimate": "Starfall Piercer"},
	],
	"thief": [
		{"stage": 1, "title": "Veil Stalker", "min_level": 1, "role": "Agile Skirmisher", "mechanic": "Combo Points & Dodge", "synergy": "Fast flank damage", "ultimate": "Shadow Strike"},
		{"stage": 2, "title": "Nightblade", "min_level": 15, "role": "Venom & Interrupt", "mechanic": "Stacking Venom & Smoke Veil", "synergy": "Interrupts casts & weakens boss attack power", "ultimate": "Venom Slash"},
		{"stage": 3, "title": "Phantom Reaver", "min_level": 40, "role": "Tactical Executioner", "mechanic": "Shadowstep & Execute Window", "synergy": "Executes priority mechanics & strips enemy buffs", "ultimate": "Phantom Dance"},
		{"stage": 4, "title": "Eclipse Assassin", "min_level": 70, "role": "Master Assassin", "mechanic": "Eclipse Mark & Mirage Burst", "synergy": "High single-target burst & stealth utility", "ultimate": "Eclipse Execution"},
	],
	"cleric": [
		{"stage": 1, "title": "Dawn Acolyte", "min_level": 1, "role": "Divine Healer", "mechanic": "Direct Heal & Smite", "synergy": "Keeps frontline alive", "ultimate": "Divine Heal"},
		{"stage": 2, "title": "Sanctuary Priest", "min_level": 15, "role": "Party Support & Cleanse", "mechanic": "Purify Debuffs & Sanctuary Ward", "synergy": "Cleanses poisons/curses & shields party", "ultimate": "Sanctuary Pulse"},
		{"stage": 3, "title": "Radiant Templar", "min_level": 40, "role": "Aegis Support", "mechanic": "Aegis Barrier & Holy Nova", "synergy": "Mitigates boss AoE & sustains party mana", "ultimate": "Radiant Sanctuary"},
		{"stage": 4, "title": "Seraphic Hierophant", "min_level": 70, "role": "Grand Divine Support", "mechanic": "Seraphic Revival & Dawn Benediction", "synergy": "Full-party restoration & divine empowerment", "ultimate": "Dawn Benediction"},
	],
}


static func get_tree(class_id: String) -> Array:
	return JOB_TREES.get(class_id.to_lower().strip_edges(), JOB_TREES["warrior"])


static func get_stage(class_id: String, stage: int) -> Dictionary:
	for j in get_tree(class_id):
		if int(j.get("stage", 0)) == stage:
			return j
	return get_tree(class_id)[0]
