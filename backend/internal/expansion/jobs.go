package expansion

import "strings"

type JobStageDef struct {
	Stage          int      `json:"stage"`
	Title          string   `json:"title"`
	Available      bool     `json:"available"`
	MinLevel       int      `json:"min_level"`
	MinJobLevel    int      `json:"min_job_level"`
	QuestID        string   `json:"quest_id"`
	QuestNPC       string   `json:"quest_npc"`
	QuestTrial     string   `json:"quest_trial"`
	Role           string   `json:"role"`
	Mechanic       string   `json:"mechanic"`
	PartySynergy   string   `json:"party_synergy"`
	UltimateSkill  string   `json:"ultimate_skill"`
	SignaturePass  string   `json:"signature_passive"`
	UnlockSkills   []string `json:"unlock_skills"`
	EquipmentFocus string   `json:"equipment_focus"`
}

// JobTrees defines all 5 classes × 4 job advancement stages.
// Job 1 and Job 2 are playable; Job 3 and Job 4 are locked future content.
var JobTrees = map[string][]JobStageDef{
	"warrior": {
		{Stage: 1, Title: "Vanguard Recruit", Available: true, MinLevel: 1, MinJobLevel: 1, QuestID: "jq_war_1", QuestNPC: "Guard Captain Rhea", QuestTrial: "Prove shield timing against Frontier threats", Role: "Frontline Bruiser", Mechanic: "Guard Stance & Counter", PartySynergy: "Holds frontline threat", UltimateSkill: "Power Strike", SignaturePass: "Sword Mastery", UnlockSkills: []string{"warrior_basic", "warrior_power_strike", "warrior_shield_guard"}, EquipmentFocus: "Sword & Shield / Plate"},
		{Stage: 2, Title: "Iron Sentinel", Available: true, MinLevel: 15, MinJobLevel: 10, QuestID: "jq_war_2", QuestNPC: "Training Instructor", QuestTrial: "Defend the Asteria training vanguard and interrupt a heavy strike", Role: "Fortress Tank", Mechanic: "Bulwark Mitigation & Bash Interrupt", PartySynergy: "Interrupts boss channels & protects allies", UltimateSkill: "Whirlwind", SignaturePass: "Iron Will", UnlockSkills: []string{"warrior_whirlwind", "warrior_shield_bash", "warrior_battle_cry"}, EquipmentFocus: "Heavy Plate & Tower Shield"},
		{Stage: 3, Title: "Dawnbreaker Warlord", Available: false, MinLevel: 40, MinJobLevel: 30, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Battlefield Commander", Mechanic: "Armor Shatter & Rallying Warcry", PartySynergy: "Amplifies party physical burst windows", UltimateSkill: "Earth Shatter", SignaturePass: "Lionheart", UnlockSkills: []string{"warrior_armor_break", "warrior_cleave", "warrior_earth_shatter"}, EquipmentFocus: "Dawnforged Greatsword / Plate"},
		{Stage: 4, Title: "Sovereign Aegis", Available: false, MinLevel: 70, MinJobLevel: 45, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Elite Guardian", Mechanic: "Unbreakable Bastion & Radiant Judgment", PartySynergy: "Absorbs raid-wide hazards for party", UltimateSkill: "Judgment", SignaturePass: "Unbreakable", UnlockSkills: []string{"warrior_guardians_resolve", "warrior_meteor_slash", "warrior_judgment"}, EquipmentFocus: "Legendary Bastion Plate"},
	},
	"mage": {
		{Stage: 1, Title: "Aether Initiate", Available: true, MinLevel: 1, MinJobLevel: 1, QuestID: "jq_mag_1", QuestNPC: "Scholar Eldrin", QuestTrial: "Channel elemental resonance at Asteria Fountain", Role: "Elemental Caster", Mechanic: "Elemental Bolt & Burn", PartySynergy: "Consistent magical damage", UltimateSkill: "Fireball", SignaturePass: "Staff Mastery", UnlockSkills: []string{"mage_bolt", "mage_fireball", "mage_frost_nova"}, EquipmentFocus: "Staff & Arcane Tome"},
		{Stage: 2, Title: "Arcane Weaver", Available: true, MinLevel: 15, MinJobLevel: 10, QuestID: "jq_mag_2", QuestNPC: "Grand Elder Aurelion", QuestTrial: "Execute a Frost-Fire elemental shatter trial", Role: "Control Specialist", Mechanic: "Frost-Fire Shatter Combos", PartySynergy: "Slows & freezes enemy waves", UltimateSkill: "Arcane Burst", SignaturePass: "Mana Flow", UnlockSkills: []string{"mage_arcane_burst", "mage_chain_lightning", "mage_mana_shield"}, EquipmentFocus: "Runed Staff & Veil Robes"},
		{Stage: 3, Title: "Astral Tempest", Available: false, MinLevel: 40, MinJobLevel: 30, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "AoE Nuker & Debuffer", Mechanic: "Spell Resonance & Elemental Vulnerability", PartySynergy: "Applies elemental vulnerability during burn phases", UltimateSkill: "Meteor Storm", SignaturePass: "Astral Conduit", UnlockSkills: []string{"mage_blizzard", "mage_meteor_storm", "mage_arcane_amplify"}, EquipmentFocus: "Astral Vestments"},
		{Stage: 4, Title: "Ethereal Archon", Available: false, MinLevel: 70, MinJobLevel: 45, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Grand Arcanist", Mechanic: "Core Convergence & Time Dilation", PartySynergy: "Accelerates party cooldowns & bursts priority adds", UltimateSkill: "Supernova", SignaturePass: "Archon Ascendancy", UnlockSkills: []string{"mage_time_warp", "mage_void_rift", "mage_supernova"}, EquipmentFocus: "Legendary Archon Regalia"},
	},
	"archer": {
		{Stage: 1, Title: "Frontier Scout", Available: true, MinLevel: 1, MinJobLevel: 1, QuestID: "jq_arc_1", QuestNPC: "Hunter Selene", QuestTrial: "Demonstrate ranged precision in Whispering Fields", Role: "Ranged Striker", Mechanic: "Steady Aim & Evasive Step", PartySynergy: "Eliminates distant threats", UltimateSkill: "Piercing Shot", SignaturePass: "Bow Mastery", UnlockSkills: []string{"archer_basic", "archer_piercing_shot", "archer_volley"}, EquipmentFocus: "Longbow / Light Leather"},
		{Stage: 2, Title: "Gale Marksman", Available: true, MinLevel: 15, MinJobLevel: 10, QuestID: "jq_arc_2", QuestNPC: "Ranger Kael", QuestTrial: "Snare and neutralize agile targets in Forest Outskirts", Role: "Precision & Trap Control", Mechanic: "Snare Traps & Wind Step", PartySynergy: "Roots flanking mobs & reveals weak points", UltimateSkill: "Wind Barrage", SignaturePass: "Eagle Eye", UnlockSkills: []string{"archer_snare_trap", "archer_wind_barrage", "archer_hunters_mark"}, EquipmentFocus: "Composite Bow / Ranger Mail"},
		{Stage: 3, Title: "Sylvan Deadeye", Available: false, MinLevel: 40, MinJobLevel: 30, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Weak-Point Specialist", Mechanic: "Marked Target Crit Chain", PartySynergy: "Breaks boss weak points & boosts party crit", UltimateSkill: "Arrow Rain", SignaturePass: "Lethal Focus", UnlockSkills: []string{"archer_arrow_rain", "archer_frost_trap", "archer_weakpoint_shot"}, EquipmentFocus: "Sylvan Recurve"},
		{Stage: 4, Title: "Celestial Ranger", Available: false, MinLevel: 70, MinJobLevel: 45, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Apex Sharpshooter", Mechanic: "Starfall Salvo & Gale Aura", PartySynergy: "Grants party haste & deletes priority targets", UltimateSkill: "Starfall Piercer", SignaturePass: "Horizon Stride", UnlockSkills: []string{"archer_gale_aura", "archer_phantom_arrow", "archer_starfall"}, EquipmentFocus: "Legendary Celestial Bow"},
	},
	"thief": {
		{Stage: 1, Title: "Veil Stalker", Available: true, MinLevel: 1, MinJobLevel: 1, QuestID: "jq_thf_1", QuestNPC: "Kaelen, the Veiled Wanderer", QuestTrial: "Retrieve the hidden cache unseen", Role: "Agile Skirmisher", Mechanic: "Combo Points & Dodge", PartySynergy: "Fast flank damage", UltimateSkill: "Shadow Strike", SignaturePass: "Dagger Mastery", UnlockSkills: []string{"thief_basic", "thief_shadow_strike", "thief_evasion"}, EquipmentFocus: "Twin Daggers / Shadow Garb"},
		{Stage: 2, Title: "Nightblade", Available: true, MinLevel: 15, MinJobLevel: 10, QuestID: "jq_thf_2", QuestNPC: "Kaelen, the Veiled Wanderer", QuestTrial: "Apply venom disruption and evade counter-strikes", Role: "Venom & Interrupt Specialist", Mechanic: "Stacking Venom & Smoke Veil", PartySynergy: "Interrupts casts & weakens boss attack power", UltimateSkill: "Venom Slash", SignaturePass: "Lethal Tempo", UnlockSkills: []string{"thief_venom_slash", "thief_smoke_bomb", "thief_backstab"}, EquipmentFocus: "Venomous Daggers"},
		{Stage: 3, Title: "Phantom Reaver", Available: false, MinLevel: 40, MinJobLevel: 30, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Tactical Executioner", Mechanic: "Shadowstep & Execute Window", PartySynergy: "Executes priority mechanics & strips enemy buffs", UltimateSkill: "Phantom Dance", SignaturePass: "Shadow Reflex", UnlockSkills: []string{"thief_shadowstep", "thief_expose_armor", "thief_phantom_dance"}, EquipmentFocus: "Reaver Blades"},
		{Stage: 4, Title: "Eclipse Assassin", Available: false, MinLevel: 70, MinJobLevel: 45, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Master Assassin", Mechanic: "Eclipse Mark & Mirage Burst", PartySynergy: "High single-target burst & tactical stealth utility", UltimateSkill: "Eclipse Execution", SignaturePass: "Veilborn", UnlockSkills: []string{"thief_mirage_clone", "thief_eclipse_mark", "thief_eclipse_execution"}, EquipmentFocus: "Legendary Eclipse Blades"},
	},
	"cleric": {
		{Stage: 1, Title: "Dawn Acolyte", Available: true, MinLevel: 1, MinJobLevel: 1, QuestID: "jq_clr_1", QuestNPC: "Alchemist Lyra", QuestTrial: "Restore injured frontier scouts", Role: "Divine Healer", Mechanic: "Direct Heal & Smite", PartySynergy: "Keeps frontline alive", UltimateSkill: "Divine Heal", SignaturePass: "Devotion", UnlockSkills: []string{"cleric_basic", "cleric_heal", "cleric_smite"}, EquipmentFocus: "Sanctuary Staff / Robes"},
		{Stage: 2, Title: "Sanctuary Priest", Available: true, MinLevel: 15, MinJobLevel: 10, QuestID: "jq_clr_2", QuestNPC: "Grand Elder Aurelion", QuestTrial: "Cleanse Void corruption and sustain a ward", Role: "Party Support & Cleanse", Mechanic: "Purify Debuffs & Sanctuary Ward", PartySynergy: "Cleanses poisons/curses & shields party", UltimateSkill: "Sanctuary Pulse", SignaturePass: "Blessed Grace", UnlockSkills: []string{"cleric_cleanse", "cleric_blessing", "cleric_resurrect"}, EquipmentFocus: "Blessed Staff & Vestments"},
		{Stage: 3, Title: "Radiant Templar", Available: false, MinLevel: 40, MinJobLevel: 30, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Aegis Support", Mechanic: "Aegis Barrier & Holy Nova", PartySynergy: "Mitigates boss AoE & sustains party mana", UltimateSkill: "Radiant Sanctuary", SignaturePass: "Beacon of Dawn", UnlockSkills: []string{"cleric_aegis_barrier", "cleric_holy_nova", "cleric_mana_hymn"}, EquipmentFocus: "Radiant Plate-Robe"},
		{Stage: 4, Title: "Seraphic Hierophant", Available: false, MinLevel: 70, MinJobLevel: 45, QuestID: "", QuestNPC: "", QuestTrial: "Future Content (Locked)", Role: "Grand Divine Support", Mechanic: "Seraphic Revival & Dawn Benediction", PartySynergy: "Full-party restoration & divine damage empowerment", UltimateSkill: "Dawn Benediction", SignaturePass: "Eternal Light", UnlockSkills: []string{"cleric_mass_resurrect", "cleric_divine_wrath", "cleric_dawn_benediction"}, EquipmentFocus: "Legendary Seraphic Regalia"},
	},
}

func GetJobTree(classID string) []JobStageDef {
	if t, ok := JobTrees[strings.ToLower(strings.TrimSpace(classID))]; ok {
		return t
	}
	return JobTrees["warrior"]
}

func GetJobStage(classID string, stage int) (JobStageDef, bool) {
	tree := GetJobTree(classID)
	for _, j := range tree {
		if j.Stage == stage {
			return j, true
		}
	}
	return JobStageDef{}, false
}
