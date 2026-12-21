class_name JobAdvancementCatalog
extends RefCounted

## Mirrors backend/internal/expansion/jobs.go — 5 playable classes × 4 job advancement stages.

const JOB_TREES := {
	"warrior": [
		{"stage": 1, "title": "Vanguard Recruit", "min_level": 1, "quest_id": "jq_war_1", "quest_npc": "Guard Captain Rhea", "quest_trial": "Prove shield timing against Frontier threats", "role": "Frontline Bruiser", "mechanic": "Guard Stance & Counter", "synergy": "Holds frontline threat", "ultimate": "Power Strike"},
		{"stage": 2, "title": "Iron Sentinel", "min_level": 30, "quest_id": "jq_war_2", "quest_npc": "Training Instructor", "quest_trial": "Defend the Asteria training vanguard and interrupt a heavy strike", "role": "Fortress Tank", "mechanic": "Bulwark Mitigation & Bash Interrupt", "synergy": "Interrupts boss channels & protects allies", "ultimate": "Whirlwind"},
		{"stage": 3, "title": "Dawnbreaker Warlord", "min_level": 60, "quest_id": "jq_war_3", "quest_npc": "Commander Vaelen", "quest_trial": "Slay Catacomb Guardians and prove mastery of Armor Break", "role": "Battlefield Commander", "mechanic": "Armor Shatter & Rallying Warcry", "synergy": "Amplifies party physical burst windows", "ultimate": "Earth Shatter"},
		{"stage": 4, "title": "Sovereign Aegis", "min_level": 100, "quest_id": "jq_war_4", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Endure the Trial of the Sovereign and conquer a World Boss", "role": "Elite Guardian", "mechanic": "Unbreakable Bastion & Radiant Judgment", "synergy": "Absorbs raid-wide hazards for party", "ultimate": "Judgment"},
	],
	"mage": [
		{"stage": 1, "title": "Aether Initiate", "min_level": 1, "quest_id": "jq_mag_1", "quest_npc": "Scholar Eldrin", "quest_trial": "Channel elemental resonance at Asteria Fountain", "role": "Elemental Caster", "mechanic": "Elemental Bolt & Burn", "synergy": "Consistent magical damage", "ultimate": "Fireball"},
		{"stage": 2, "title": "Arcane Weaver", "min_level": 30, "quest_id": "jq_mag_2", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Execute a Frost-Fire elemental shatter trial", "role": "Control Specialist", "mechanic": "Frost-Fire Shatter Combos", "synergy": "Slows & freezes enemy waves", "ultimate": "Arcane Burst"},
		{"stage": 3, "title": "Astral Tempest", "min_level": 60, "quest_id": "jq_mag_3", "quest_npc": "Archmage Lyris", "quest_trial": "Harmonize Fire, Ice, and Lightning runes in the Ancient Forest", "role": "AoE Nuker & Debuffer", "mechanic": "Spell Resonance & Vulnerability", "synergy": "Applies elemental vulnerability during burn phases", "ultimate": "Meteor Storm"},
		{"stage": 4, "title": "Ethereal Archon", "min_level": 100, "quest_id": "jq_mag_4", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Master Astral Cataclysm at the Astral Spire", "role": "Grand Arcanist", "mechanic": "Core Convergence & Time Dilation", "synergy": "Accelerates party cooldowns & bursts adds", "ultimate": "Supernova"},
	],
	"archer": [
		{"stage": 1, "title": "Frontier Scout", "min_level": 1, "quest_id": "jq_arc_1", "quest_npc": "Hunter Selene", "quest_trial": "Demonstrate ranged precision in Whispering Fields", "role": "Ranged Striker", "mechanic": "Steady Aim & Evasive Step", "synergy": "Eliminates distant threats", "ultimate": "Piercing Shot"},
		{"stage": 2, "title": "Gale Marksman", "min_level": 30, "quest_id": "jq_arc_2", "quest_npc": "Ranger Kael", "quest_trial": "Snare and neutralize agile targets in Forest Outskirts", "role": "Precision & Trap Control", "mechanic": "Snare Traps & Wind Step", "synergy": "Roots flanking mobs & reveals weak points", "ultimate": "Wind Barrage"},
		{"stage": 3, "title": "Sylvan Deadeye", "min_level": 60, "quest_id": "jq_arc_3", "quest_npc": "Hunter Selene", "quest_trial": "Track and strike elite beasts with Arrow Rain", "role": "Weak-Point Specialist", "mechanic": "Marked Target Crit Chain", "synergy": "Breaks boss weak points & boosts party crit", "ultimate": "Arrow Rain"},
		{"stage": 4, "title": "Celestial Ranger", "min_level": 100, "quest_id": "jq_arc_4", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Unleash Celestial Barrage upon a high-tier guardian", "role": "Apex Sharpshooter", "mechanic": "Starfall Salvo & Gale Aura", "synergy": "Grants party haste & deletes priority targets", "ultimate": "Starfall Piercer"},
	],
	"thief": [
		{"stage": 1, "title": "Veil Stalker", "min_level": 1, "quest_id": "jq_thf_1", "quest_npc": "Kaelen, the Veiled Wanderer", "quest_trial": "Retrieve the hidden cache unseen", "role": "Agile Skirmisher", "mechanic": "Combo Points & Dodge", "synergy": "Fast flank damage", "ultimate": "Shadow Strike"},
		{"stage": 2, "title": "Nightblade", "min_level": 30, "quest_id": "jq_thf_2", "quest_npc": "Kaelen, the Veiled Wanderer", "quest_trial": "Apply venom disruption and evade counter-strikes", "role": "Venom & Interrupt", "mechanic": "Stacking Venom & Smoke Veil", "synergy": "Interrupts casts & weakens boss attack power", "ultimate": "Venom Slash"},
		{"stage": 3, "title": "Phantom Reaver", "min_level": 60, "quest_id": "jq_thf_3", "quest_npc": "Shadow Master Vex", "quest_trial": "Infiltrate the Catacombs and execute a shadow ambush", "role": "Tactical Executioner", "mechanic": "Shadowstep & Execute Window", "synergy": "Executes priority mechanics & strips enemy buffs", "ultimate": "Phantom Dance"},
		{"stage": 4, "title": "Eclipse Assassin", "min_level": 100, "quest_id": "jq_thf_4", "quest_npc": "Kaelen, the Veiled Wanderer", "quest_trial": "Complete the Eclipse Assassination Rite", "role": "Master Assassin", "mechanic": "Eclipse Mark & Mirage Burst", "synergy": "High single-target burst & stealth utility", "ultimate": "Eclipse Execution"},
	],
	"cleric": [
		{"stage": 1, "title": "Dawn Acolyte", "min_level": 1, "quest_id": "jq_clr_1", "quest_npc": "Alchemist Lyra", "quest_trial": "Restore injured frontier scouts", "role": "Divine Healer", "mechanic": "Direct Heal & Smite", "synergy": "Keeps frontline alive", "ultimate": "Divine Heal"},
		{"stage": 2, "title": "Sanctuary Priest", "min_level": 30, "quest_id": "jq_clr_2", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Cleanse Void corruption and sustain a ward", "role": "Party Support & Cleanse", "mechanic": "Purify Debuffs & Sanctuary Ward", "synergy": "Cleanses poisons/curses & shields party", "ultimate": "Sanctuary Pulse"},
		{"stage": 3, "title": "Radiant Templar", "min_level": 60, "quest_id": "jq_clr_3", "quest_npc": "High Priestess Seraphina", "quest_trial": "Consecrate the Catacombs with Sanctuary and Divine Judgment", "role": "Aegis Support", "mechanic": "Aegis Barrier & Holy Nova", "synergy": "Mitigates boss AoE & sustains party mana", "ultimate": "Radiant Sanctuary"},
		{"stage": 4, "title": "Seraphic Hierophant", "min_level": 100, "quest_id": "jq_clr_4", "quest_npc": "Grand Elder Aurelion", "quest_trial": "Receive the Dawn Benediction after purifying the Void", "role": "Grand Divine Support", "mechanic": "Seraphic Revival & Dawn Benediction", "synergy": "Full-party restoration & divine empowerment", "ultimate": "Dawn Benediction"},
	],
}


static func get_tree(class_id: String) -> Array:
	return JOB_TREES.get(class_id.to_lower().strip_edges(), JOB_TREES["warrior"])


static func get_stage(class_id: String, stage: int) -> Dictionary:
	for j in get_tree(class_id):
		if int(j.get("stage", 0)) == stage:
			return j
	return get_tree(class_id)[0]
