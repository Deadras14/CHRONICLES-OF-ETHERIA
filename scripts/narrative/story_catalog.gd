class_name StoryCatalog
extends RefCounted
## Central narrative repository for "THE ECHOES OF ETHERIA" (Levels 1-100).
## Holds the 10-chapter campaign outline, antagonist & recurring NPC arcs,
## class-aware dialogue hooks, story choices, and discoverable Lore entries.

const CHAPTERS: Array[Dictionary] = [
	{
		"chapter": 1, "bracket": "1-10", "title": "The Forgotten Calling",
		"region": "Asteria & The First Frontier", "implemented": true,
		"summary": "An ordinary adventurer in Asteria hears the resonance of a shattered Ethereal Core fragment, uncovers Void corruption beneath the First Frontier, and confronts Ignis, the Catacomb Wyrm.",
	},
	{
		"chapter": 2, "bracket": "11-20", "title": "Whispers of the Woods",
		"region": "Whispering Woods", "implemented": false,
		"summary": "Investigate vanished villagers and corrupted beasts in Whispering Woods, meeting an ancient forest guardian who reveals the first true clue about the Core's shattering.",
	},
	{
		"chapter": 3, "bracket": "21-30", "title": "The Ashen Oath",
		"region": "Ashen Highlands", "implemented": false,
		"summary": "Uncover the Ashen Oath—a secretive order that has spent generations erasing the history of the five Guardians.",
	},
	{
		"chapter": 4, "bracket": "31-40", "title": "Kingdom Beneath the Ice",
		"region": "Frostveil Mountains", "implemented": false,
		"summary": "Explore frozen temple ruins that preserve evidence of a catastrophic betrayal among the Guardians themselves.",
	},
	{
		"chapter": 5, "bracket": "41-50", "title": "The Drowned Crown",
		"region": "Sunken Kingdom", "implemented": false,
		"summary": "Descend into a submerged civilization to investigate rumors that Seraphine, Guardian of Tides, survived the Cataclysm.",
	},
	{
		"chapter": 6, "bracket": "51-60", "title": "The Shadowfen Secret",
		"region": "Shadowfen", "implemented": false,
		"summary": "Discover that the Void is not an external invader, but the necrotic shadow of the Core's severed fifth aspect.",
	},
	{
		"chapter": 7, "bracket": "61-70", "title": "The Last Dragon",
		"region": "Dragonspire", "implemented": false,
		"summary": "Seek counsel from an ancient dragon atop Dragonspire who witnessed the original shattering of the Ethereal Core.",
	},
	{
		"chapter": 8, "bracket": "71-80", "title": "The Celestial Betrayal",
		"region": "Celestial Ruins", "implemented": false,
		"summary": "Piece together the astral archives revealing how Malakor's desperate attempt to end mortality fractured the Core.",
	},
	{
		"chapter": 9, "bracket": "81-90", "title": "Beyond the Abyss",
		"region": "Abyssal Frontier", "implemented": false,
		"summary": "Cross the Abyssal Frontier and clash directly with Malakor, the Veil Sovereign, and his Ashen Oath vanguard.",
	},
	{
		"chapter": 10, "bracket": "91-100", "title": "The Final Echo",
		"region": "Ethereal Citadel", "implemented": false,
		"summary": "Ascend the Ethereal Citadel to either reforge the Core or weave a new balance between Etheria and the Veil.",
	},
]

const CHARACTER_PROFILES: Array[Dictionary] = [
	{
		"id": "malakor", "name": "Malakor, the Veil Sovereign", "role": "Central Antagonist (Hidden until Ch. 8-9)",
		"bio": "Once the fifth Guardian of the Ethereal Core. Believing mortal death was a flaw in creation, he tried to rewrite the Core's heart—shattering it and birthing the Void.",
	},
	{
		"id": "archon_vexis", "name": "Archon Vexis", "role": "Supporting Antagonist — Ashen Oath",
		"bio": "Commander of the Ashen Oath. Seeks to confiscate all Core fragments so no mortal can awaken the truth of the Guardians' betrayal.",
	},
	{
		"id": "elder_aurelion", "name": "Grand Elder Aurelion", "role": "Village Elder of Asteria",
		"bio": "Keeper of Asteria's oral chronicles. Recognizes the protagonist's Core Resonance and guides them toward the truth.",
	},
	{
		"id": "captain_rhea", "name": "Guard Captain Rhea", "role": "Commander of the Asteria Watch",
		"bio": "Pragmatic defender of Asteria's gates who tracks Void-touched monsters spilling out of the First Frontier.",
	},
	{
		"id": "scholar_eldrin", "name": "Scholar Eldrin", "role": "Historian & Dungeon Researcher",
		"bio": "Studies ancient inscriptions beneath Asteria and believes the Dawn Concord can restore the Core peacefully.",
	},
	{
		"id": "kaelen", "name": "Kaelen, the Veiled Wanderer", "role": "Mysterious Traveler",
		"bio": "A rogue chronicler who shadows Core-resonant adventurers and warns against trusting the Ashen Oath—or even the Dawn Concord.",
	},
	{
		"id": "blacksmith_doran", "name": "Blacksmith Doran", "role": "Master Smith",
		"bio": "Forges Asteria's steel and notices strange star-iron veins humming near the Frontier.",
	},
	{
		"id": "sister_lyra", "name": "Alchemist Lyra", "role": "Healer & Alchemist",
		"bio": "Tends to travelers afflicted by Void miasma and brews elixirs from frontier herbs.",
	},
	{
		"id": "merchant_pip", "name": "Merchant Pip", "role": "Frontier Trader",
		"bio": "Connects Asteria's market with outward caravans and first hears of missing travelers.",
	},
	{
		"id": "innkeeper_mara", "name": "Innkeeper Mara", "role": "Sanctuary Keeper",
		"bio": "Runs the Asteria Hearth and shelters frontier scouts returning from the Northern Bridge.",
	},
]

const LORE_ENTRIES: Array[Dictionary] = [
	{
		"id": "lore_ethereal_core",
		"title": "Hymn of the Five Guardians",
		"category": "Ancient History",
		"text": "Before the Veil tore, five Guardians—Dawn, Tides, Stone, Stars, and the Unspoken Fifth—sang the Ethereal Core into harmony. When the Fifth sought to sever death itself, the song broke.",
	},
	{
		"id": "lore_asteria_fountain",
		"title": "The Asteria Fountain Resonance",
		"category": "Relic Memory",
		"text": "Beneath Asteria's town square lies a dormant sliver of the Dawn aspect. Only those who hear the Echoes of Etheria feel its pulse quicken.",
	},
	{
		"id": "lore_catacombs_history",
		"title": "Why the Catacombs Were Sealed",
		"category": "Dungeon Chronicle",
		"text": "The Forgotten Catacombs were built as a vault for a fallen Core shard and its bound drake, Ignis. Centuries of Void seepage twisted the wardens into restless bone and slime.",
	},
	{
		"id": "lore_ignis_memory",
		"title": "Memory of Ignis, the Catacomb Wyrm",
		"category": "Boss Echo",
		"text": "In Ignis's final breath, you hear a voice in ash and gold: 'The Fifth Guardian promised us eternity... instead he chained us in the dark.'",
	},
	{
		"id": "lore_ashen_oath_seal",
		"title": "An Ashen Oath Wax Seal",
		"category": "Faction Clues",
		"text": "Found near the Northern Stone Bridge: an obsidian seal bearing three broken crowns. Someone in the highlands is watching Asteria.",
	},
]

const STORY_CHOICES: Dictionary = {
	"ch1_core_shard_fate": {
		"title": "The Catacomb Core Shard",
		"prompt": "You hold the pulsing Core Shard recovered from Ignis's lair. Scholar Eldrin asks to study it for the Dawn Concord, while Kaelen urges you to keep it hidden from both the Concord and the Ashen Oath.",
		"options": [
			{
				"id": "entrust_concord",
				"label": "Entrust the Shard's study to Scholar Eldrin (Dawn Concord)",
				"consequence": "Dawn Concord +25 Reputation • Title: 'Dawn's Witness' • Eldrin unlocks deeper historical translations.",
				"faction": "dawn_concord",
				"rep": 25,
				"title_reward": "Dawn's Witness",
			},
			{
				"id": "conceal_veiled",
				"label": "Guard the Shard in secret with Kaelen (Veiled Watch)",
				"consequence": "Veiled Watch +25 Reputation • Title: 'Veilwalker' • Kaelen shares covert warnings about the Ashen Oath.",
				"faction": "veiled_watch",
				"rep": 25,
				"title_reward": "Veilwalker",
			},
		],
	},
}


static func get_npc_dialogue(npc_name: String, class_id: String, quest_mgr: QuestManager) -> Dictionary:
	var cid := class_id.to_lower()
	var ch1_done := quest_mgr != null and quest_mgr.get_quest_status("ast_06_forgotten_catacombs") == "claimed"
	var choice_val := quest_mgr.get_story_choice("ch1_core_shard_fate") if quest_mgr != null else ""

	var class_hook := ""
	match cid:
		"cleric":
			class_hook = "As a Cleric, you sense the faint prayer-harmonics lingering in the Core's light."
		"mage":
			class_hook = "Your arcane training lets you read the fractured ley-runes woven beneath the surface."
		"warrior":
			class_hook = "Your martial instincts tell you a heavier storm is gathering beyond the Frontier."
		"archer":
			class_hook = "Your keen eyes spot faint Void-blight tracks leading north from the bridge."
		"thief":
			class_hook = "You notice hooded watchers slipping away whenever the Core's name is spoken."

	match npc_name:
		"Grand Elder Aurelion":
			if ch1_done:
				var follow := "The Dawn Concord will guard your discovery." if choice_val == "entrust_concord" else ("Walking the shadows with Kaelen is dangerous, yet wise." if choice_val == "conceal_veiled" else "Decide wisely who you trust with Ignis's shard.")
				return {
					"speaker": "Grand Elder Aurelion",
					"role": "Village Elder of Asteria",
					"lines": [
						"So the wyrm Ignis remembered the Fifth Guardian's name... Even after centuries, the Echoes refuse to stay buried.",
						follow,
						class_hook,
					],
				}
			return {
				"speaker": "Grand Elder Aurelion",
				"role": "Village Elder of Asteria",
				"lines": [
					"Long ago, the Ethereal Core bound every root and star in Etheria. When it shattered, we forgot why—only that the Void began to creep.",
					"You heard the Asteria Fountain sing, didn't you? That gift has not awakened in three generations.",
					class_hook,
				],
			}
		"Guard Captain Rhea":
			if ch1_done:
				return {
					"speaker": "Guard Captain Rhea",
					"role": "Asteria Watch Commander",
					"lines": [
						"With Ignis defeated, the catacomb tremors have slowed—but scouts report strange movement toward Whispering Woods.",
						"Asteria owes you a debt, adventurer. Keep your blade and wits sharp.",
					],
				}
			return {
				"speaker": "Guard Captain Rhea",
				"role": "Asteria Watch Commander",
				"lines": [
					"Monsters from the First Frontier are growing bolder, and their eyes carry a violet Void-taint I've never seen before.",
					"If you're heading past the gate, check the Northern Bridge and report anything unusual.",
					class_hook,
				],
			}
		"Scholar Eldrin":
			return {
				"speaker": "Scholar Eldrin",
				"role": "Historian & Dungeon Researcher",
				"lines": [
					"The Forgotten Catacombs were never a common burial ground—they were a sealed vault built around a Core fragment!",
					"Every inscription mentions five Guardians, yet one name has been chiselled off every tablet.",
					class_hook,
				],
			}
		"Kaelen, the Veiled Wanderer":
			return {
				"speaker": "Kaelen, the Veiled Wanderer",
				"role": "Mysterious Traveler",
				"lines": [
					"Be careful whose banner you carry, Core-listener. The Ashen Oath silences anyone who asks what happened to the Fifth Guardian.",
					"Even well-meaning scholars can draw the wrong eyes when a shard awakens.",
					class_hook,
				],
			}
		"Blacksmith Doran":
			return {
				"speaker": "Blacksmith Doran",
				"role": "Master Blacksmith",
				"lines": [
					"The iron ore coming from the frontier ridge hums when it hits my anvil. Something beneath the earth is waking up.",
					"Bring me good metal and I'll forge gear worthy of a Guardian's heir.",
				],
			}
		"Alchemist Lyra":
			return {
				"speaker": "Alchemist Lyra",
				"role": "Healer & Alchemist",
				"lines": [
					"Void miasma doesn't just wound the body—it clouds memory. My herbs keep the frontier scouts lucid.",
					class_hook,
				],
			}
		"Merchant Pip":
			return {
				"speaker": "Merchant Pip",
				"role": "Frontier Merchant",
				"lines": [
					"Two caravans from Whispering Woods are overdue. Whatever is stirring out there, it's bad for trade and worse for travelers!",
				],
			}
		"Innkeeper Mara":
			return {
				"speaker": "Innkeeper Mara",
				"role": "Sanctuary Keeper",
				"lines": [
					"Rest by the hearth whenever the Frontier wears you down. Heroes don't last long on an empty stomach.",
				],
			}
		_:
			return {
				"speaker": npc_name,
				"role": "Citizen of Asteria",
				"lines": ["May the light of Etheria guide your steps."],
			}
