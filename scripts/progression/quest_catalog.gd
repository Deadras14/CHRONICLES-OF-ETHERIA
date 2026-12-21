class_name QuestCatalog
extends RefCounted

## Complete Level 1-100 Chronicles of Etheria quest campaign definitions.
## Levels 1-10 (Asteria: "The First Calling") are fully playable in Phase 7;
## Levels 11-100 define the ten-region campaign roadmap (marked implemented=false).

static var _quests: Array[QuestData] = []


static func get_all_quests() -> Array[QuestData]:
	if _quests.is_empty():
		_build_catalog()
	return _quests


static func get_quest(quest_id: String) -> QuestData:
	for q in get_all_quests():
		if q.quest_id == quest_id:
			return q
	return null


static func _build_catalog() -> void:
	var defs: Array[Dictionary] = [
		# --- LEVEL 1-10: ASTERIA ("THE FIRST CALLING") ---
		{
			"quest_id": "ast_01_awakening",
			"title": "The First Calling",
			"chapter": 1, "next_quest_id": "ast_02_steel_and_ember", "lore_reward_id": "lore_asteria_fountain",
			"story_context": "When you approach the Asteria Fountain, a crystalline hum answers your presence—an Echo of the shattered Ethereal Core.",
			"description": "Report to Guard Captain Rhea at Asteria's South Gate and inspect the ancient Etheria Fountain in the town square.",
			"category": "main_story", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 1, "recommended_level": 1, "quest_giver": "Guard Captain Rhea",
			"prerequisites": [],
			"objectives": [
				{"id": "talk_guard", "type": "talk_npc", "target": "Guard Captain Rhea", "quantity": 1, "label": "Speak with Guard Captain Rhea"},
				{"id": "visit_fountain", "type": "discover_location", "target": "Asteria Fountain", "quantity": 1, "label": "Inspect the Asteria Fountain"},
			],
			"xp_reward": 450, "gold_reward": 120, "implemented": true,
		},
		{
			"quest_id": "ast_02_steel_and_ember",
			"title": "Steel and Ember",
			"description": "Blacksmith Doran needs a reliable adventurer to check the garrison forge in eastern Asteria.",
			"category": "main_story", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 1, "recommended_level": 2, "quest_giver": "Blacksmith Doran",
			"prerequisites": ["ast_01_awakening"],
			"objectives": [
				{"id": "talk_blacksmith", "type": "talk_npc", "target": "Blacksmith Doran", "quantity": 1, "label": "Speak with Blacksmith Doran"},
				{"id": "inspect_forge", "type": "interact_object", "target": "Asteria Forge Anvil", "quantity": 1, "label": "Inspect the Blacksmith Yard"},
			],
			"xp_reward": 850, "gold_reward": 180, "implemented": true,
		},
		{
			"quest_id": "ast_03_sanctuary_trials",
			"title": "Sanctuary Trials",
			"description": "Meet Innkeeper Mara for sanctuary supplies and sharpen your class abilities against a practice dummy.",
			"category": "main_story", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 2, "recommended_level": 4, "quest_giver": "Innkeeper Mara",
			"prerequisites": ["ast_02_steel_and_ember"],
			"objectives": [
				{"id": "talk_mara", "type": "talk_npc", "target": "Innkeeper Mara", "quantity": 1, "label": "Speak with Innkeeper Mara"},
				{"id": "complete_training", "type": "complete_training", "target": "Class Trial Dummy", "quantity": 1, "label": "Complete Class Trial Training"},
			],
			"xp_reward": 1800, "gold_reward": 300, "implemented": true,
		},
		{
			"quest_id": "ast_04_frontier_watch",
			"title": "Shadows Beyond the Gate",
			"description": "Scout the Northern Stone Bridge across the First Frontier river and report back to Guard Captain Rhea.",
			"category": "main_story", "bracket": "1-10", "region_name": "Etheria — The First Frontier",
			"min_level": 3, "recommended_level": 6, "quest_giver": "Guard Captain Rhea",
			"prerequisites": ["ast_03_sanctuary_trials"],
			"objectives": [
				{"id": "discover_bridge", "type": "discover_location", "target": "Northern Stone Bridge", "quantity": 1, "label": "Discover the Northern Stone Bridge"},
				{"id": "report_rhea", "type": "return_npc", "target": "Guard Captain Rhea", "quantity": 1, "label": "Report to Guard Captain Rhea"},
			],
			"xp_reward": 3200, "gold_reward": 480, "implemented": true,
		},
		{
			"quest_id": "ast_05_seal_of_asteria",
			"title": "Seal of the First Frontier",
			"chapter": 1, "next_quest_id": "ast_06_forgotten_catacombs", "lore_reward_id": "lore_ashen_oath_seal",
			"story_context": "Near the Northern Bridge, Void-tainted beasts and an obsidian Ashen Oath seal reveal that someone is hiding Etheria's history.",
			"description": "Deliver the frontier survey ledger to Merchant Pip and attune yourself to the Asteria Fountain before venturing further.",
			"category": "main_story", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 5, "recommended_level": 9, "quest_giver": "Merchant Pip",
			"prerequisites": ["ast_04_frontier_watch"],
			"objectives": [
				{"id": "deliver_ledger", "type": "deliver_item", "target": "Merchant Pip", "quantity": 1, "label": "Deliver Survey Ledger to Merchant Pip"},
				{"id": "bless_monument", "type": "interact_object", "target": "Asteria Fountain", "quantity": 1, "label": "Attune at the Asteria Fountain"},
			],
			"xp_reward": 6500, "gold_reward": 800, "implemented": true,
		},
		{
			"quest_id": "ast_side_pip_supplies",
			"title": "Orchard Harvest",
			"description": "Merchant Pip's market stall is running low on fresh orchard crates. Gather supplies around the square and return to Pip.",
			"category": "side", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 1, "recommended_level": 2, "quest_giver": "Merchant Pip",
			"prerequisites": [],
			"objectives": [
				{"id": "collect_apples", "type": "collect_item", "target": "Asteria Apple Crate", "quantity": 2, "label": "Gather Apple Crates (2)"},
				{"id": "return_pip", "type": "return_npc", "target": "Merchant Pip", "quantity": 1, "label": "Return to Merchant Pip"},
			],
			"xp_reward": 700, "gold_reward": 160, "implemented": true,
		},
		{
			"quest_id": "ast_daily_patrol",
			"title": "Daily Frontier Patrol",
			"description": "Walk the northern frontier bridge each day to keep Asteria's trade road secure.",
			"category": "daily", "bracket": "1-10", "region_name": "Etheria — The First Frontier",
			"min_level": 2, "recommended_level": 5, "quest_giver": "Guard Captain Rhea",
			"prerequisites": ["ast_01_awakening"],
			"objectives": [
				{"id": "patrol_bridge", "type": "discover_location", "target": "Northern Stone Bridge", "quantity": 1, "label": "Patrol Northern Stone Bridge"},
				{"id": "report_rhea", "type": "return_npc", "target": "Guard Captain Rhea", "quantity": 1, "label": "Report to Guard Captain Rhea"},
			],
			"xp_reward": 2200, "gold_reward": 320, "repeatable": true, "daily": true, "implemented": true,
		},
		{
			"quest_id": "ast_rep_training",
			"title": "Sparring with the Garrison",
			"description": "Test your skills in the Class Trial Arena to earn extra combat experience.",
			"category": "repeatable", "bracket": "1-10", "region_name": "Class Trial Arena",
			"min_level": 2, "recommended_level": 5, "quest_giver": "Blacksmith Doran",
			"prerequisites": [],
			"objectives": [
				{"id": "spar_dummy", "type": "complete_training", "target": "Class Trial Dummy", "quantity": 1, "label": "Practice on a Trial Dummy"},
			],
			"xp_reward": 1400, "gold_reward": 220, "repeatable": true, "max_repeats": 10, "implemented": true,
		},
		# --- MAP-SPECIFIC ZONE QUESTS (PHASE 25) ---
		{
			"quest_id": "meadow_01_slimes", "title": "Slime Census",
			"description": "Meadow Caretaker Elwen asks you to thin out the aggressive Tiny Slimes in Beginner Meadow.",
			"category": "repeatable", "bracket": "1-10", "region_name": "Beginner Meadow",
			"min_level": 1, "recommended_level": 1, "quest_giver": "Meadow Caretaker Elwen",
			"prerequisites": [], "repeatable": true, "implemented": true,
			"objectives": [{"id": "kill_slimes", "type": "kill_monster", "target": "Tiny Slime", "quantity": 3, "label": "Defeat Tiny Slimes (3)"}],
			"xp_reward": 450, "gold_reward": 120,
		},
		{
			"quest_id": "meadow_02_ecology", "title": "Meadow Specimens",
			"description": "Field Researcher Tomas is cataloging Beginner Meadow wildlife.",
			"category": "side", "bracket": "1-10", "region_name": "Beginner Meadow",
			"min_level": 1, "recommended_level": 2, "quest_giver": "Field Researcher Tomas",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "kill_frogs", "type": "kill_monster", "target": "Meadow Toad", "quantity": 2, "label": "Study Meadow Toads (2)"}],
			"xp_reward": 650, "gold_reward": 160,
		},
		{
			"quest_id": "fields_01_livestock", "title": "Serpents in the Clover",
			"description": "Farmer Bram needs help clearing Field Serpents threatening his pastures in Whispering Fields.",
			"category": "side", "bracket": "1-10", "region_name": "Whispering Fields",
			"min_level": 3, "recommended_level": 3, "quest_giver": "Farmer Bram",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "kill_serpents", "type": "kill_monster", "target": "Field Serpent", "quantity": 3, "label": "Defeat Field Serpents (3)"}],
			"xp_reward": 1100, "gold_reward": 240,
		},
		{
			"quest_id": "fields_02_daily_hunt", "title": "Daily Briar Sweep",
			"description": "Hunter Selene posts a daily bounty on Briar Spiders in Whispering Fields.",
			"category": "daily", "bracket": "1-10", "region_name": "Whispering Fields",
			"min_level": 3, "recommended_level": 4, "quest_giver": "Hunter Selene",
			"prerequisites": [], "repeatable": true, "daily": true, "implemented": true,
			"objectives": [{"id": "kill_spiders", "type": "kill_monster", "target": "Briar Spider", "quantity": 3, "label": "Defeat Briar Spiders (3)"}],
			"xp_reward": 1800, "gold_reward": 320,
		},
		{
			"quest_id": "outskirts_01_scouts", "title": "Dusk Bat Menace",
			"description": "Ranger Kael reports Dusk Bats swarming the Forest Outskirts.",
			"category": "side", "bracket": "1-10", "region_name": "Forest Outskirts",
			"min_level": 5, "recommended_level": 5, "quest_giver": "Ranger Kael",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "kill_bats", "type": "kill_monster", "target": "Dusk Bat", "quantity": 3, "label": "Defeat Dusk Bats (3)"}],
			"xp_reward": 2400, "gold_reward": 380,
		},
		{
			"quest_id": "outskirts_02_herbs", "title": "Sunleaf Remedies",
			"description": "Herbalist Mira needs fresh Sunleaf Herbs from the Forest Outskirts.",
			"category": "side", "bracket": "1-10", "region_name": "Forest Outskirts",
			"min_level": 5, "recommended_level": 6, "quest_giver": "Herbalist Mira",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "gather_sunleaf", "type": "collect_item", "target": "Sunleaf Herb", "quantity": 2, "label": "Gather Sunleaf Herbs (2)"}],
			"xp_reward": 2600, "gold_reward": 420,
		},
		{
			"quest_id": "ancient_01_wardens", "title": "Corrupted Wardens",
			"description": "Forest Guardian Thalen asks you to purify the Void-Touched Warden in Ancient Forest.",
			"category": "elite", "bracket": "1-10", "region_name": "Ancient Forest",
			"min_level": 7, "recommended_level": 9, "quest_giver": "Forest Guardian Thalen",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "kill_warden", "type": "kill_monster", "target": "Void-Touched Warden", "quantity": 1, "label": "Defeat Void-Touched Warden"}],
			"xp_reward": 5200, "gold_reward": 750,
		},
		{
			"quest_id": "ancient_02_inscriptions", "title": "Sunken Shrine Runes",
			"description": "Ancient Scholar Erynd seeks a transcription of the Sunken Bridge Shrine.",
			"category": "side", "bracket": "1-10", "region_name": "Ancient Forest",
			"min_level": 7, "recommended_level": 9, "quest_giver": "Ancient Scholar Erynd",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "visit_shrine", "type": "discover_location", "target": "Sunken Bridge Shrine", "quantity": 1, "label": "Discover Sunken Bridge Shrine"}],
			"xp_reward": 4500, "gold_reward": 650,
		},
		{
			"quest_id": "catacombs_01_relics", "title": "Bones of the Crypt",
			"description": "Archaeologist Veyra needs the catacombs cleared of Skeleton Warriors.",
			"category": "dungeon", "bracket": "1-10", "region_name": "The Forgotten Catacombs",
			"min_level": 8, "recommended_level": 8, "quest_giver": "Archaeologist Veyra",
			"prerequisites": [], "implemented": true,
			"objectives": [{"id": "kill_skels", "type": "kill_monster", "target": "Skeleton Warrior", "quantity": 3, "label": "Defeat Skeleton Warriors (3)"}],
			"xp_reward": 5400, "gold_reward": 800,
		},
		{
			"quest_id": "catacombs_02_expedition", "title": "Daily Catacomb Purge",
			"description": "Expedition Leader Garrick offers a daily bounty for defeating the Crypt Guardian.",
			"category": "daily", "bracket": "1-10", "region_name": "The Forgotten Catacombs",
			"min_level": 8, "recommended_level": 10, "quest_giver": "Expedition Leader Garrick",
			"prerequisites": [], "repeatable": true, "daily": true, "implemented": true,
			"objectives": [{"id": "kill_crypt_guard", "type": "kill_monster", "target": "Crypt Guardian", "quantity": 1, "label": "Defeat Crypt Guardian"}],
			"xp_reward": 7500, "gold_reward": 1100,
		},
		{
			"quest_id": "ro_bounty_15_forest", "title": "Eden Bounty: Dusk Bat Swarm",
			"description": "Ranger Kael offers a high-EXP Ragnarok-style bounty for thinning Dusk Bats in Forest Outskirts.",
			"category": "repeatable", "bracket": "11-30", "region_name": "Forest Outskirts",
			"min_level": 12, "recommended_level": 18, "quest_giver": "Ranger Kael",
			"prerequisites": [], "repeatable": true, "implemented": true,
			"objectives": [{"id": "kill_bats_15", "type": "kill_monster", "target": "Dusk Bat", "quantity": 5, "label": "Defeat Dusk Bats (5)"}],
			"xp_reward": 12000, "gold_reward": 850,
		},
		{
			"quest_id": "ro_bounty_30_catacombs", "title": "Eden Bounty: Crypt Purge",
			"description": "Expedition Leader Garrick offers a high-EXP bounty for clearing Skeleton Warriors in the Catacombs.",
			"category": "repeatable", "bracket": "30-60", "region_name": "The Forgotten Catacombs",
			"min_level": 25, "recommended_level": 35, "quest_giver": "Expedition Leader Garrick",
			"prerequisites": [], "repeatable": true, "implemented": true,
			"objectives": [{"id": "kill_skels_30", "type": "kill_monster", "target": "Skeleton Warrior", "quantity": 5, "label": "Defeat Skeleton Warriors (5)"}],
			"xp_reward": 42000, "gold_reward": 2400,
		},
		{
			"quest_id": "ro_bounty_60_void", "title": "Eden Bounty: Void Warden Suppression",
			"description": "Grand Elder Aurelion grants a massive high-tier bounty for defeating Void-Touched Wardens.",
			"category": "repeatable", "bracket": "60-100", "region_name": "Ancient Forest",
			"min_level": 55, "recommended_level": 70, "quest_giver": "Grand Elder Aurelion",
			"prerequisites": [], "repeatable": true, "implemented": true,
			"objectives": [{"id": "kill_warden_60", "type": "kill_monster", "target": "Void-Touched Warden", "quantity": 2, "label": "Defeat Void-Touched Wardens (2)"}],
			"xp_reward": 185000, "gold_reward": 6500,
		},

		{
			"quest_id": "ast_06_forgotten_catacombs",
			"title": "Into the Forgotten Catacombs",
			"chapter": 1, "next_quest_id": "ast_07_echo_of_the_core", "lore_reward_id": "lore_ignis_memory",
			"story_context": "Scholar Eldrin discovered that the Forgotten Catacombs seal a fallen Core shard guarded by Ignis, a drake twisted by centuries of Void seepage.",
			"description": "Enter the Forgotten Catacombs beneath the First Frontier, defeat the Elite Skeleton Warden, and slay Ignis, the Catacomb Wyrm.",
			"category": "dungeon", "bracket": "1-10", "region_name": "The Forgotten Catacombs",
			"min_level": 1, "recommended_level": 5, "quest_giver": "Guard Captain Rhea",
			"prerequisites": [],
			"objectives": [
				{"id": "enter_cat", "type": "enter_dungeon", "target": "forgotten_catacombs", "quantity": 1, "label": "Enter The Forgotten Catacombs"},
				{"id": "kill_elite", "type": "kill_dungeon_elite", "target": "elite_warden", "quantity": 1, "label": "Defeat Elite Skeleton Warden"},
				{"id": "kill_boss", "type": "kill_dungeon_boss", "target": "ignis_wyrm", "quantity": 1, "label": "Slay Ignis, the Catacomb Wyrm"},
			],
			"xp_reward": 4800, "gold_reward": 650, "implemented": true,
		},
		{
			"quest_id": "ast_07_echo_of_the_core",
			"title": "The Shattered Echo",
			"chapter": 1, "next_quest_id": "ww_01_lost_caravan", "lore_reward_id": "lore_ethereal_core",
			"story_context": "Ignis's dying memory spoke of a Fifth Guardian who shattered the Core. Decide who to trust with the Catacomb Core Shard and report to Grand Elder Aurelion.",
			"description": "Decide the fate of Ignis's Core Shard and speak with Grand Elder Aurelion in Asteria.",
			"category": "main_story", "bracket": "1-10", "region_name": "Town of Asteria",
			"min_level": 5, "recommended_level": 10, "quest_giver": "Grand Elder Aurelion",
			"prerequisites": ["ast_06_forgotten_catacombs"],
			"objectives": [
				{"id": "decide_shard", "type": "story_choice", "target": "ch1_core_shard_fate", "quantity": 1, "label": "Decide the fate of the Catacomb Core Shard"},
				{"id": "report_elder", "type": "talk_npc", "target": "Grand Elder Aurelion", "quantity": 1, "label": "Speak with Grand Elder Aurelion"},
			],
			"xp_reward": 9500, "gold_reward": 1200, "implemented": true,
		},

		# --- LEVEL 11-100: FUTURE REGION CAMPAIGN DEFINITIONS ---
		{
			"quest_id": "ww_01_lost_caravan",
			"title": "Echoes in Whispering Woods",
			"description": "[Future Region] Follow the vanished merchant caravan into the canopy of Whispering Woods.",
			"category": "main_story", "bracket": "11-20", "region_name": "Whispering Woods (Future)",
			"min_level": 11, "recommended_level": 12, "quest_giver": "Guard Captain Rhea",
			"prerequisites": ["ast_05_seal_of_asteria"],
			"objectives": [{"id": "scout_woods", "type": "discover_location", "target": "Whispering Woods", "quantity": 1, "label": "Enter Whispering Woods"}],
			"xp_reward": 4200, "gold_reward": 420, "implemented": false,
		},
		{
			"quest_id": "ah_01_ember_vein",
			"title": "Cinders of Ashen Highlands",
			"description": "[Future Region] Aid the highland miners against molten rock beasts and uncover ancient ruins.",
			"category": "main_story", "bracket": "21-30", "region_name": "Ashen Highlands (Future)",
			"min_level": 21, "recommended_level": 22, "quest_giver": "Blacksmith Doran",
			"prerequisites": ["ww_01_lost_caravan"],
			"objectives": [{"id": "survey_mines", "type": "discover_location", "target": "Ashen Highlands", "quantity": 1, "label": "Survey Ashen Highlands"}],
			"xp_reward": 14500, "gold_reward": 900, "implemented": false,
		},
		{
			"quest_id": "fm_01_frozen_oath",
			"title": "The Lost Frostveil Expedition",
			"description": "[Future Region] Brave the blizzard peaks of Frostveil Mountains to recover the lost expedition'schronicle.",
			"category": "main_story", "bracket": "31-40", "region_name": "Frostveil Mountains (Future)",
			"min_level": 31, "recommended_level": 33, "quest_giver": "Innkeeper Mara",
			"prerequisites": ["ah_01_ember_vein"],
			"objectives": [{"id": "enter_temple", "type": "enter_dungeon", "target": "Frostveil Temple", "quantity": 1, "label": "Enter Frostveil Temple"}],
			"xp_reward": 32000, "gold_reward": 1600, "implemented": false,
		},
		{
			"quest_id": "sk_01_tide_vault",
			"title": "Relics of the Sunken Kingdom",
			"description": "[Future Region] Descend into the submerged vaults of an ancient sea civilization.",
			"category": "dungeon", "bracket": "41-50", "region_name": "Sunken Kingdom (Future)",
			"min_level": 41, "recommended_level": 44, "quest_giver": "Merchant Pip",
			"prerequisites": ["fm_01_frozen_oath"],
			"objectives": [{"id": "enter_vault", "type": "enter_dungeon", "target": "Sunken Vault", "quantity": 1, "label": "Explore the Sunken Vault"}],
			"xp_reward": 60000, "gold_reward": 2600, "implemented": false,
		},
		{
			"quest_id": "sf_01_blight_ward",
			"title": "Shadows of the Fen",
			"description": "[Future Region] Purge corrupted elite creatures haunting the Shadowfen anomalies.",
			"category": "elite", "bracket": "51-60", "region_name": "Shadowfen (Future)",
			"min_level": 51, "recommended_level": 54, "quest_giver": "Guard Captain Rhea",
			"prerequisites": ["sk_01_tide_vault"],
			"objectives": [{"id": "defeat_stalker", "type": "defeat_monster", "target": "Fen Stalker Elite", "quantity": 3, "label": "Defeat Fen Stalker Elites (3)"}],
			"xp_reward": 110000, "gold_reward": 4200, "implemented": false,
		},
		{
			"quest_id": "ds_01_wyrm_crest",
			"title": "Ascent of Dragonspire",
			"description": "[Future Region] Confront the ancient Ignis Wyrmlord atop the volcanic Dragonspire.",
			"category": "boss", "bracket": "61-70", "region_name": "Dragonspire (Future)",
			"min_level": 61, "recommended_level": 66, "quest_giver": "Blacksmith Doran",
			"prerequisites": ["sf_01_blight_ward"],
			"objectives": [{"id": "defeat_drake", "type": "defeat_boss", "target": "Ignis Wyrmlord", "quantity": 1, "label": "Defeat Ignis Wyrmlord"}],
			"xp_reward": 175000, "gold_reward": 6800, "implemented": false,
		},
		{
			"quest_id": "cr_01_astral_seal",
			"title": "Vaults of the Celestial Ruins",
			"description": "[Future Region] Unlock the celestial observatory and uncover the origin of the Veil.",
			"category": "dungeon", "bracket": "71-80", "region_name": "Celestial Ruins (Future)",
			"min_level": 71, "recommended_level": 75, "quest_giver": "Innkeeper Mara",
			"prerequisites": ["ds_01_wyrm_crest"],
			"objectives": [{"id": "enter_ruins", "type": "enter_dungeon", "target": "Celestial Observatory", "quantity": 1, "label": "Clear Celestial Observatory"}],
			"xp_reward": 260000, "gold_reward": 9500, "implemented": false,
		},
		{
			"quest_id": "af_01_abyss_breach",
			"title": "Breach at the Abyssal Frontier",
			"description": "[Future Region] Hold the line at the Abyssal Frontier and defeat the Abyssal Warden.",
			"category": "boss", "bracket": "81-90", "region_name": "Abyssal Frontier (Future)",
			"min_level": 81, "recommended_level": 86, "quest_giver": "Guard Captain Rhea",
			"prerequisites": ["cr_01_astral_seal"],
			"objectives": [{"id": "defeat_warden", "type": "defeat_boss", "target": "Abyssal Warden", "quantity": 1, "label": "Defeat the Abyssal Warden"}],
			"xp_reward": 420000, "gold_reward": 15000, "implemented": false,
		},
		{
			"quest_id": "ec_01_crown_of_etheria",
			"title": "Ascension of the Ethereal Citadel",
			"description": "[Future Region] Enter the Ethereal Citadel, defeat the Veil Sovereign, and achieve Legend Level 100.",
			"category": "boss", "bracket": "91-100", "region_name": "Ethereal Citadel (Future)",
			"min_level": 91, "recommended_level": 100, "quest_giver": "Grand Elder Aurelion",
			"prerequisites": ["af_01_abyss_breach"],
			"objectives": [{"id": "defeat_sovereign", "type": "defeat_boss", "target": "Veil Sovereign", "quantity": 1, "label": "Defeat the Veil Sovereign"}],
			"xp_reward": 750000, "gold_reward": 30000, "implemented": false,
		},
	]
	for d in defs:
		_quests.append(QuestData.from_dict(d))
