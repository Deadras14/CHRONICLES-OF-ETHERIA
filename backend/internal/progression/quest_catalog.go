package progression

type QuestObjectiveDef struct {
	ID       string `json:"id"`
	Type     string `json:"type"`
	Target   string `json:"target"`
	Quantity int    `json:"quantity"`
}

type QuestDef struct {
	ID            string              `json:"id"`
	Title         string              `json:"title"`
	Category      string              `json:"category"`
	Bracket       string              `json:"bracket"`
	MinLevel      int                 `json:"min_level"`
	RecLevel      int                 `json:"recommended_level"`
	Prereqs       []string            `json:"prerequisites"`
	Objectives    []QuestObjectiveDef `json:"objectives"`
	XPReward      int64               `json:"xp_reward"`
	JobXPReward   int64               `json:"job_xp_reward"`
	GoldReward    int64               `json:"gold_reward"`
	Repeatable    bool                `json:"repeatable"`
	Daily         bool                `json:"daily"`
	MaxRepeats    int                 `json:"max_repeats"`
	Implemented   bool                `json:"implemented"`
}

var QuestCatalog = map[string]QuestDef{
	// LEVEL 1-10: ASTERIA ("THE FIRST CALLING")
	"ast_01_awakening": {
		ID: "ast_01_awakening", Title: "The First Calling", Category: "main_story", Bracket: "1-10",
		MinLevel: 1, RecLevel: 1, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{
			{ID: "talk_guard", Type: "talk_npc", Target: "Guard Captain Rhea", Quantity: 1},
			{ID: "visit_fountain", Type: "discover_location", Target: "Asteria Fountain", Quantity: 1},
		},
		XPReward: 450, GoldReward: 120, Implemented: true,
	},
	"ast_02_steel_and_ember": {
		ID: "ast_02_steel_and_ember", Title: "Steel and Ember", Category: "main_story", Bracket: "1-10",
		MinLevel: 1, RecLevel: 2, Prereqs: []string{"ast_01_awakening"},
		Objectives: []QuestObjectiveDef{
			{ID: "talk_blacksmith", Type: "talk_npc", Target: "Blacksmith Doran", Quantity: 1},
			{ID: "inspect_forge", Type: "interact_object", Target: "Asteria Forge Anvil", Quantity: 1},
		},
		XPReward: 850, GoldReward: 180, Implemented: true,
	},
	"ast_03_sanctuary_trials": {
		ID: "ast_03_sanctuary_trials", Title: "Sanctuary Trials", Category: "main_story", Bracket: "1-10",
		MinLevel: 2, RecLevel: 4, Prereqs: []string{"ast_02_steel_and_ember"},
		Objectives: []QuestObjectiveDef{
			{ID: "talk_mara", Type: "talk_npc", Target: "Innkeeper Mara", Quantity: 1},
			{ID: "complete_training", Type: "complete_training", Target: "Class Trial Dummy", Quantity: 1},
		},
		XPReward: 1800, GoldReward: 300, Implemented: true,
	},
	"ast_04_frontier_watch": {
		ID: "ast_04_frontier_watch", Title: "Shadows Beyond the Gate", Category: "main_story", Bracket: "1-10",
		MinLevel: 3, RecLevel: 6, Prereqs: []string{"ast_03_sanctuary_trials"},
		Objectives: []QuestObjectiveDef{
			{ID: "discover_bridge", Type: "discover_location", Target: "Northern Stone Bridge", Quantity: 1},
			{ID: "report_rhea", Type: "return_npc", Target: "Guard Captain Rhea", Quantity: 1},
		},
		XPReward: 3200, GoldReward: 480, Implemented: true,
	},
	"ast_05_seal_of_asteria": {
		ID: "ast_05_seal_of_asteria", Title: "Seal of the First Frontier", Category: "main_story", Bracket: "1-10",
		MinLevel: 5, RecLevel: 9, Prereqs: []string{"ast_04_frontier_watch"},
		Objectives: []QuestObjectiveDef{
			{ID: "deliver_ledger", Type: "deliver_item", Target: "Merchant Pip", Quantity: 1},
			{ID: "bless_monument", Type: "interact_object", Target: "Asteria Fountain", Quantity: 1},
		},
		XPReward: 6500, GoldReward: 800, Implemented: true,
	},
	"ast_06_forgotten_catacombs": {
		ID: "ast_06_forgotten_catacombs", Title: "Into the Forgotten Catacombs", Category: "dungeon", Bracket: "1-10",
		MinLevel: 1, RecLevel: 5, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{
			{ID: "enter_cat", Type: "enter_dungeon", Target: "forgotten_catacombs", Quantity: 1},
			{ID: "kill_elite", Type: "kill_dungeon_elite", Target: "elite_warden", Quantity: 1},
			{ID: "kill_boss", Type: "kill_dungeon_boss", Target: "ignis_wyrm", Quantity: 1},
		},
		XPReward: 4800, GoldReward: 650, Implemented: true,
	},
	"ast_07_echo_of_the_core": {
		ID: "ast_07_echo_of_the_core", Title: "The Shattered Echo", Category: "main_story", Bracket: "1-10",
		MinLevel: 5, RecLevel: 10, Prereqs: []string{"ast_06_forgotten_catacombs"},
		Objectives: []QuestObjectiveDef{
			{ID: "decide_shard", Type: "story_choice", Target: "ch1_core_shard_fate", Quantity: 1},
			{ID: "report_elder", Type: "talk_npc", Target: "Grand Elder Aurelion", Quantity: 1},
		},
		XPReward: 9500, GoldReward: 1200, Implemented: true,
	},
	"ast_side_pip_supplies": {
		ID: "ast_side_pip_supplies", Title: "Orchard Harvest", Category: "side", Bracket: "1-10",
		MinLevel: 1, RecLevel: 2, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{
			{ID: "collect_apples", Type: "collect_item", Target: "Asteria Apple Crate", Quantity: 2},
			{ID: "return_pip", Type: "return_npc", Target: "Merchant Pip", Quantity: 1},
		},
		XPReward: 700, GoldReward: 160, Implemented: true,
	},
	"ast_daily_patrol": {
		ID: "ast_daily_patrol", Title: "Daily Frontier Patrol", Category: "daily", Bracket: "1-10",
		MinLevel: 2, RecLevel: 5, Prereqs: []string{"ast_01_awakening"},
		Objectives: []QuestObjectiveDef{
			{ID: "patrol_bridge", Type: "discover_location", Target: "Northern Stone Bridge", Quantity: 1},
			{ID: "report_rhea", Type: "return_npc", Target: "Guard Captain Rhea", Quantity: 1},
		},
		XPReward: 2200, GoldReward: 320, Repeatable: true, Daily: true, MaxRepeats: 0, Implemented: true,
	},
	"ast_rep_training": {
		ID: "ast_rep_training", Title: "Sparring with the Garrison", Category: "repeatable", Bracket: "1-10",
		MinLevel: 2, RecLevel: 5, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{
			{ID: "spar_dummy", Type: "complete_training", Target: "Class Trial Dummy", Quantity: 1},
		},
		XPReward: 1400, GoldReward: 220, Repeatable: true, MaxRepeats: 10, Implemented: true,
	},

	// FUTURE REGION BRACKETS (11-100) — Authored data definitions; regions marked future-content
	"ww_01_lost_caravan": {
		ID: "ww_01_lost_caravan", Title: "Echoes in Whispering Woods", Category: "main_story", Bracket: "11-20",
		MinLevel: 11, RecLevel: 12, Prereqs: []string{"ast_05_seal_of_asteria"},
		Objectives: []QuestObjectiveDef{{ID: "scout_woods", Type: "discover_location", Target: "Whispering Woods", Quantity: 1}},
		XPReward: 4200, GoldReward: 420, Implemented: false,
	},
	"ah_01_ember_vein": {
		ID: "ah_01_ember_vein", Title: "Cinders of Ashen Highlands", Category: "main_story", Bracket: "21-30",
		MinLevel: 21, RecLevel: 22, Prereqs: []string{"ww_01_lost_caravan"},
		Objectives: []QuestObjectiveDef{{ID: "survey_mines", Type: "discover_location", Target: "Ashen Highlands", Quantity: 1}},
		XPReward: 14500, GoldReward: 900, Implemented: false,
	},
	"fm_01_frozen_oath": {
		ID: "fm_01_frozen_oath", Title: "The Lost Frostveil Expedition", Category: "main_story", Bracket: "31-40",
		MinLevel: 31, RecLevel: 33, Prereqs: []string{"ah_01_ember_vein"},
		Objectives: []QuestObjectiveDef{{ID: "enter_temple", Type: "enter_dungeon", Target: "Frostveil Temple", Quantity: 1}},
		XPReward: 32000, GoldReward: 1600, Implemented: false,
	},
	"sk_01_tide_vault": {
		ID: "sk_01_tide_vault", Title: "Relics of the Sunken Kingdom", Category: "dungeon", Bracket: "41-50",
		MinLevel: 41, RecLevel: 44, Prereqs: []string{"fm_01_frozen_oath"},
		Objectives: []QuestObjectiveDef{{ID: "enter_vault", Type: "enter_dungeon", Target: "Sunken Vault", Quantity: 1}},
		XPReward: 60000, GoldReward: 2600, Implemented: false,
	},
	"sf_01_blight_ward": {
		ID: "sf_01_blight_ward", Title: "Shadows of the Fen", Category: "elite", Bracket: "51-60",
		MinLevel: 51, RecLevel: 54, Prereqs: []string{"sk_01_tide_vault"},
		Objectives: []QuestObjectiveDef{{ID: "defeat_stalker", Type: "defeat_monster", Target: "Fen Stalker Elite", Quantity: 3}},
		XPReward: 110000, GoldReward: 4200, Implemented: false,
	},
	"ds_01_wyrm_crest": {
		ID: "ds_01_wyrm_crest", Title: "Ascent of Dragonspire", Category: "boss", Bracket: "61-70",
		MinLevel: 61, RecLevel: 66, Prereqs: []string{"sf_01_blight_ward"},
		Objectives: []QuestObjectiveDef{{ID: "defeat_drake", Type: "defeat_boss", Target: "Ignis Wyrmlord", Quantity: 1}},
		XPReward: 175000, GoldReward: 6800, Implemented: false,
	},
	"cr_01_astral_seal": {
		ID: "cr_01_astral_seal", Title: "Vaults of the Celestial Ruins", Category: "dungeon", Bracket: "71-80",
		MinLevel: 71, RecLevel: 75, Prereqs: []string{"ds_01_wyrm_crest"},
		Objectives: []QuestObjectiveDef{{ID: "enter_ruins", Type: "enter_dungeon", Target: "Celestial Observatory", Quantity: 1}},
		XPReward: 260000, GoldReward: 9500, Implemented: false,
	},
	"af_01_abyss_breach": {
		ID: "af_01_abyss_breach", Title: "Breach at the Abyssal Frontier", Category: "boss", Bracket: "81-90",
		MinLevel: 81, RecLevel: 86, Prereqs: []string{"cr_01_astral_seal"},
		Objectives: []QuestObjectiveDef{{ID: "defeat_warden", Type: "defeat_boss", Target: "Abyssal Warden", Quantity: 1}},
		XPReward: 420000, GoldReward: 15000, Implemented: false,
	},
	"ec_01_crown_of_etheria": {
		ID: "ec_01_crown_of_etheria", Title: "Ascension of the Ethereal Citadel", Category: "boss", Bracket: "91-100",
		MinLevel: 91, RecLevel: 100, Prereqs: []string{"af_01_abyss_breach"},
		Objectives: []QuestObjectiveDef{{ID: "defeat_sovereign", Type: "defeat_boss", Target: "Veil Sovereign", Quantity: 1}},
		XPReward: 750000, GoldReward: 30000, Implemented: false,
	},
	// MAP-SPECIFIC ZONE QUESTS (PHASE 25)
	"meadow_01_slimes": {
		ID: "meadow_01_slimes", Title: "Slime Census", Category: "repeatable", Bracket: "1-10",
		MinLevel: 1, RecLevel: 1, Prereqs: []string{}, Repeatable: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_slimes", Type: "kill_monster", Target: "Tiny Slime", Quantity: 3}},
		XPReward: 450, GoldReward: 120, Implemented: true,
	},
	"meadow_02_ecology": {
		ID: "meadow_02_ecology", Title: "Meadow Specimens", Category: "side", Bracket: "1-10",
		MinLevel: 1, RecLevel: 2, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "kill_frogs", Type: "kill_monster", Target: "Meadow Toad", Quantity: 2}},
		XPReward: 650, GoldReward: 160, Implemented: true,
	},
	"fields_01_livestock": {
		ID: "fields_01_livestock", Title: "Serpents in the Clover", Category: "side", Bracket: "1-10",
		MinLevel: 3, RecLevel: 3, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "kill_serpents", Type: "kill_monster", Target: "Field Serpent", Quantity: 3}},
		XPReward: 1100, GoldReward: 240, Implemented: true,
	},
	"fields_02_daily_hunt": {
		ID: "fields_02_daily_hunt", Title: "Daily Briar Sweep", Category: "daily", Bracket: "1-10",
		MinLevel: 3, RecLevel: 4, Prereqs: []string{}, Repeatable: true, Daily: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_spiders", Type: "kill_monster", Target: "Briar Spider", Quantity: 3}},
		XPReward: 1800, GoldReward: 320, Implemented: true,
	},
	"outskirts_01_scouts": {
		ID: "outskirts_01_scouts", Title: "Dusk Bat Menace", Category: "side", Bracket: "1-10",
		MinLevel: 5, RecLevel: 5, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "kill_bats", Type: "kill_monster", Target: "Dusk Bat", Quantity: 3}},
		XPReward: 2400, GoldReward: 380, Implemented: true,
	},
	"outskirts_02_herbs": {
		ID: "outskirts_02_herbs", Title: "Sunleaf Remedies", Category: "side", Bracket: "1-10",
		MinLevel: 5, RecLevel: 6, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "gather_sunleaf", Type: "collect_item", Target: "Sunleaf Herb", Quantity: 2}},
		XPReward: 2600, GoldReward: 420, Implemented: true,
	},
	"ancient_01_wardens": {
		ID: "ancient_01_wardens", Title: "Corrupted Wardens", Category: "elite", Bracket: "1-10",
		MinLevel: 7, RecLevel: 9, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "kill_warden", Type: "kill_monster", Target: "Void-Touched Warden", Quantity: 1}},
		XPReward: 5200, GoldReward: 750, Implemented: true,
	},
	"ancient_02_inscriptions": {
		ID: "ancient_02_inscriptions", Title: "Sunken Shrine Runes", Category: "side", Bracket: "1-10",
		MinLevel: 7, RecLevel: 9, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "visit_shrine", Type: "discover_location", Target: "Sunken Bridge Shrine", Quantity: 1}},
		XPReward: 4500, GoldReward: 650, Implemented: true,
	},
	"catacombs_01_relics": {
		ID: "catacombs_01_relics", Title: "Bones of the Crypt", Category: "dungeon", Bracket: "1-10",
		MinLevel: 8, RecLevel: 8, Prereqs: []string{},
		Objectives: []QuestObjectiveDef{{ID: "kill_skels", Type: "kill_monster", Target: "Skeleton Warrior", Quantity: 3}},
		XPReward: 5400, GoldReward: 800, Implemented: true,
	},
	"catacombs_02_expedition": {
		ID: "catacombs_02_expedition", Title: "Daily Catacomb Purge", Category: "daily", Bracket: "1-10",
		MinLevel: 8, RecLevel: 10, Prereqs: []string{}, Repeatable: true, Daily: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_crypt_guard", Type: "kill_monster", Target: "Crypt Guardian", Quantity: 1}},
		XPReward: 7500, GoldReward: 1100, Implemented: true,
	},
	"ro_bounty_15_forest": {
		ID: "ro_bounty_15_forest", Title: "Eden Bounty: Dusk Bat Swarm", Category: "repeatable", Bracket: "11-30",
		MinLevel: 12, RecLevel: 18, Prereqs: []string{}, Repeatable: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_bats_15", Type: "kill_monster", Target: "Dusk Bat", Quantity: 5}},
		XPReward: 12000, GoldReward: 850, Implemented: true,
	},
	"ro_bounty_30_catacombs": {
		ID: "ro_bounty_30_catacombs", Title: "Eden Bounty: Crypt Purge", Category: "repeatable", Bracket: "30-60",
		MinLevel: 25, RecLevel: 35, Prereqs: []string{}, Repeatable: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_skels_30", Type: "kill_monster", Target: "Skeleton Warrior", Quantity: 5}},
		XPReward: 42000, GoldReward: 2400, Implemented: true,
	},
	"ro_bounty_60_void": {
		ID: "ro_bounty_60_void", Title: "Eden Bounty: Void Warden Suppression", Category: "repeatable", Bracket: "60-100",
		MinLevel: 55, RecLevel: 70, Prereqs: []string{}, Repeatable: true,
		Objectives: []QuestObjectiveDef{{ID: "kill_warden_60", Type: "kill_monster", Target: "Void-Touched Warden", Quantity: 2}},
		XPReward: 185000, GoldReward: 6500, Implemented: true,
	},
}
