class_name QuestData
extends Resource

@export var quest_id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var story_context: String = ""
@export var chapter: int = 1
@export var next_quest_id: String = ""
@export var lore_reward_id: String = ""
@export var title_reward: String = ""
@export var category: String = "main_story" # main_story, side, daily, repeatable, elite, dungeon, boss
@export var bracket: String = "1-10"
@export var region_name: String = "Town of Asteria"
@export var min_level: int = 1
@export var recommended_level: int = 1
@export var quest_giver: String = ""
@export var prerequisites: Array[String] = []
@export var objectives: Array[Dictionary] = [] # {id, type, target, quantity, label}
@export var xp_reward: int = 0
@export var job_xp_reward: int = 0
@export var gold_reward: int = 0
@export var repeatable: bool = false
@export var daily: bool = false
@export var max_repeats: int = 0
@export var implemented: bool = true


static func from_dict(d: Dictionary) -> QuestData:
	var q := QuestData.new()
	q.quest_id = str(d.get("quest_id", ""))
	q.title = str(d.get("title", ""))
	q.description = str(d.get("description", ""))
	q.story_context = str(d.get("story_context", ""))
	q.chapter = int(d.get("chapter", 1))
	q.next_quest_id = str(d.get("next_quest_id", ""))
	q.lore_reward_id = str(d.get("lore_reward_id", ""))
	q.title_reward = str(d.get("title_reward", ""))
	q.category = str(d.get("category", "side"))
	q.bracket = str(d.get("bracket", "1-10"))
	q.region_name = str(d.get("region_name", "Town of Asteria"))
	q.min_level = int(d.get("min_level", 1))
	q.recommended_level = int(d.get("recommended_level", 1))
	q.quest_giver = str(d.get("quest_giver", ""))
	for pre in d.get("prerequisites", []):
		q.prerequisites.append(str(pre))
	for obj in d.get("objectives", []):
		q.objectives.append(obj)
	q.xp_reward = int(d.get("xp_reward", 0))
	q.job_xp_reward = int(d.get("job_xp_reward", int(round(float(q.xp_reward) * 0.7))))
	q.gold_reward = int(d.get("gold_reward", 0))
	q.repeatable = bool(d.get("repeatable", false))
	q.daily = bool(d.get("daily", false))
	q.max_repeats = int(d.get("max_repeats", 0))
	q.implemented = bool(d.get("implemented", true))
	return q
