package expansion

import "strings"

type JobStageDef struct {
	Stage          int      `json:"stage"`
	Title          string   `json:"title"`
	MinLevel       int      `json:"min_level"`
	Role           string   `json:"role"`
	Mechanic       string   `json:"mechanic"`
	PartySynergy   string   `json:"party_synergy"`
	UltimateSkill  string   `json:"ultimate_skill"`
	SignaturePass  string   `json:"signature_passive"`
	UnlockSkills   []string `json:"unlock_skills"`
	EquipmentFocus string   `json:"equipment_focus"`
}

// JobTrees defines all 5 classes × 4 job advancement stages (respecting Lv 100 cap).
var JobTrees = map[string][]JobStageDef{
	"warrior": {
		{Stage: 1, Title: "Vanguard Recruit", MinLevel: 1, Role: "Frontline Bruiser", Mechanic: "Guard Stance & Counter", PartySynergy: "Holds frontline threat", UltimateSkill: "Power Strike", SignaturePass: "Sword Mastery", UnlockSkills: []string{"warrior_basic", "warrior_power_strike", "warrior_shield_guard"}, EquipmentFocus: "Sword & Shield / Plate"},
		{Stage: 2, Title: "Iron Sentinel", MinLevel: 15, Role: "Fortress Tank", Mechanic: "Bulwark Mitigation & Bash Interrupt", PartySynergy: "Interrupts boss channels & protects allies", UltimateSkill: "Whirlwind", SignaturePass: "Iron Will", UnlockSkills: []string{"warrior_whirlwind", "warrior_shield_bash", "warrior_battle_cry"}, EquipmentFocus: "Heavy Plate & Tower Shield"},
		{Stage: 3, Title: "Dawnbreaker Warlord", MinLevel: 40, Role: "Battlefield Commander", Mechanic: "Armor Shatter & Rallying Warcry", PartySynergy: "Amplifies party physical burst windows", UltimateSkill: "Earth Shatter", SignaturePass: "Lionheart", UnlockSkills: []string{"warrior_armor_break", "warrior_cleave", "warrior_earth_shatter"}, EquipmentFocus: "Dawnforged Greatsword / Plate"},
		{Stage: 4, Title: "Sovereign Aegis", MinLevel: 70, Role: "Elite Guardian", Mechanic: "Unbreakable Bastion & Radiant Judgment", PartySynergy: "Absorbs raid-wide hazards for party", UltimateSkill: "Judgment", SignaturePass: "Unbreakable", UnlockSkills: []string{"warrior_guardians_resolve", "warrior_meteor_slash", "warrior_judgment"}, EquipmentFocus: "Legendary Bastion Plate"},
	},
	"mage": {
		{Stage: 1, Title: "Aether Initiate", MinLevel: 1, Role: "Elemental Caster", Mechanic: "Elemental Bolt & Burn", PartySynergy: "Consistent magical damage", UltimateSkill: "Fireball", SignaturePass: "Staff Mastery", UnlockSkills: []string{"mage_bolt", "mage_fireball", "mage_frost_nova"}, EquipmentFocus: "Staff & Arcane Tome"},
		{Stage: 2, Title: "Arcane Weaver", MinLevel: 15, Role: "Control Specialist", Mechanic: "Frost-Fire Shatter Combos", PartySynergy: "Slows & freezes enemy waves", UltimateSkill: "Arcane Burst", SignaturePass: "Mana Flow", UnlockSkills: []string{"mage_arcane_burst", "mage_chain_lightning", "mage_mana_shield"}, EquipmentFocus: "Runed Staff & Veil Robes"},
		{Stage: 3, Title: "Astral Tempest", MinLevel: 40, Role: "AoE Nuker & Debuffer", Mechanic: "Spell Resonance & Elemental Vulnerability", PartySynergy: "Applies elemental vulnerability during burn phases", UltimateSkill: "Meteor Storm", SignaturePass: "Astral Conduit", UnlockSkills: []string{"mage_blizzard", "mage_meteor_storm", "mage_arcane_amplify"}, EquipmentFocus: "Astral Vestments"},
		{Stage: 4, Title: "Ethereal Archon", MinLevel: 70, Role: "Grand Arcanist", Mechanic: "Core Convergence & Time Dilation", PartySynergy: "Accelerates party cooldowns & bursts priority adds", UltimateSkill: "Supernova", SignaturePass: "Archon Ascendancy", UnlockSkills: []string{"mage_time_warp", "mage_void_rift", "mage_supernova"}, EquipmentFocus: "Legendary Archon Regalia"},
	},
	"archer": {
		{Stage: 1, Title: "Frontier Scout", MinLevel: 1, Role: "Ranged Striker", Mechanic: "Steady Aim & Evasive Step", PartySynergy: "Eliminates distant threats", UltimateSkill: "Piercing Shot", SignaturePass: "Bow Mastery", UnlockSkills: []string{"archer_basic", "archer_piercing_shot", "archer_volley"}, EquipmentFocus: "Longbow / Light Leather"},
		{Stage: 2, Title: "Gale Marksman", MinLevel: 15, Role: "Precision & Trap Control", Mechanic: "Snare Traps & Wind Step", PartySynergy: "Roots flanking mobs & reveals weak points", UltimateSkill: "Wind Barrage", SignaturePass: "Eagle Eye", UnlockSkills: []string{"archer_snare_trap", "archer_wind_barrage", "archer_hunters_mark"}, EquipmentFocus: "Composite Bow / Ranger Mail"},
		{Stage: 3, Title: "Sylvan Deadeye", MinLevel: 40, Role: "Weak-Point Specialist", Mechanic: "Marked Target Crit Chain", PartySynergy: "Breaks boss weak points & boosts party crit", UltimateSkill: "Arrow Rain", SignaturePass: "Lethal Focus", UnlockSkills: []string{"archer_arrow_rain", "archer_frost_trap", "archer_weakpoint_shot"}, EquipmentFocus: "Sylvan Recurve"},
		{Stage: 4, Title: "Celestial Ranger", MinLevel: 70, Role: "Apex Sharpshooter", Mechanic: "Starfall Salvo & Gale Aura", PartySynergy: "Grants party haste & deletes priority targets", UltimateSkill: "Starfall Piercer", SignaturePass: "Horizon Stride", UnlockSkills: []string{"archer_gale_aura", "archer_phantom_arrow", "archer_starfall"}, EquipmentFocus: "Legendary Celestial Bow"},
	},
	"thief": {
		{Stage: 1, Title: "Veil Stalker", MinLevel: 1, Role: "Agile Skirmisher", Mechanic: "Combo Points & Dodge", PartySynergy: "Fast flank damage", UltimateSkill: "Shadow Strike", SignaturePass: "Dagger Mastery", UnlockSkills: []string{"thief_basic", "thief_shadow_strike", "thief_evasion"}, EquipmentFocus: "Twin Daggers / Shadow Garb"},
		{Stage: 2, Title: "Nightblade", MinLevel: 15, Role: "Venom & Interrupt Specialist", Mechanic: "Stacking Venom & Smoke Veil", PartySynergy: "Interrupts casts & weakens boss attack power", UltimateSkill: "Venom Slash", SignaturePass: "Lethal Tempo", UnlockSkills: []string{"thief_venom_slash", "thief_smoke_bomb", "thief_backstab"}, EquipmentFocus: "Venomous Daggers"},
		{Stage: 3, Title: "Phantom Reaver", MinLevel: 40, Role: "Tactical Executioner", Mechanic: "Shadowstep & Execute Window", PartySynergy: "Executes priority mechanics & strips enemy buffs", UltimateSkill: "Phantom Dance", SignaturePass: "Shadow Reflex", UnlockSkills: []string{"thief_shadowstep", "thief_expose_armor", "thief_phantom_dance"}, EquipmentFocus: "Reaver Blades"},
		{Stage: 4, Title: "Eclipse Assassin", MinLevel: 70, Role: "Master Assassin", Mechanic: "Eclipse Mark & Mirage Burst", PartySynergy: "High single-target burst & tactical stealth utility", UltimateSkill: "Eclipse Execution", SignaturePass: "Veilborn", UnlockSkills: []string{"thief_mirage_clone", "thief_eclipse_mark", "thief_eclipse_execution"}, EquipmentFocus: "Legendary Eclipse Blades"},
	},
	"cleric": {
		{Stage: 1, Title: "Dawn Acolyte", MinLevel: 1, Role: "Divine Healer", Mechanic: "Direct Heal & Smite", PartySynergy: "Keeps frontline alive", UltimateSkill: "Divine Heal", SignaturePass: "Devotion", UnlockSkills: []string{"cleric_basic", "cleric_heal", "cleric_smite"}, EquipmentFocus: "Sanctuary Staff / Robes"},
		{Stage: 2, Title: "Sanctuary Priest", MinLevel: 15, Role: "Party Support & Cleanse", Mechanic: "Purify Debuffs & Sanctuary Ward", PartySynergy: "Cleanses poisons/curses & shields party", UltimateSkill: "Sanctuary Pulse", SignaturePass: "Blessed Grace", UnlockSkills: []string{"cleric_cleanse", "cleric_blessing", "cleric_resurrect"}, EquipmentFocus: "Blessed Staff & Vestments"},
		{Stage: 3, Title: "Radiant Templar", MinLevel: 40, Role: "Aegis Support", Mechanic: "Aegis Barrier & Holy Nova", PartySynergy: "Mitigates boss AoE & sustains party mana", UltimateSkill: "Radiant Sanctuary", SignaturePass: "Beacon of Dawn", UnlockSkills: []string{"cleric_aegis_barrier", "cleric_holy_nova", "cleric_mana_hymn"}, EquipmentFocus: "Radiant Plate-Robe"},
		{Stage: 4, Title: "Seraphic Hierophant", MinLevel: 70, Role: "Grand Divine Support", Mechanic: "Seraphic Revival & Dawn Benediction", PartySynergy: "Full-party restoration & divine damage empowerment", UltimateSkill: "Dawn Benediction", SignaturePass: "Eternal Light", UnlockSkills: []string{"cleric_mass_resurrect", "cleric_divine_wrath", "cleric_dawn_benediction"}, EquipmentFocus: "Legendary Seraphic Regalia"},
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
