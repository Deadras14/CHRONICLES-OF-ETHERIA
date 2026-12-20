class_name SkillData
extends Resource

## Shared skill definition used by both the Character Selection Showcase
## and the playable Class Trial Arena.

@export var skill_id: String = ""
@export var class_id: String = ""
@export var skill_name: String = ""
@export var description: String = ""
@export var icon_path: String = ""
@export var cooldown: float = 1.5
@export var mana_cost: int = 0
@export var cast_time: float = 0.0
@export var range_dist: float = 3.0
@export var damage: int = 0
@export var heal_amount: int = 0
@export var buff_duration: float = 0.0
@export var kind: String = "melee" # melee, aoe_melee, projectile, multi_projectile, target_aoe, nova, dash, buff, heal
@export var targeting_type: String = "forward_cone" # self, directional, forward_cone, single_target, area
@export var attack_angle_deg: float = 110.0
@export var animation_name: String = "Idle"
@export var accent_color: Color = Color.WHITE
@export var secondary_color: Color = Color.GOLD
@export var sfx_id: String = "click"
@export var speed: float = 18.0
@export var radius: float = 2.0
@export var job_tier: String = "basic" # basic, first, second
@export var max_rank: int = 5
@export var prereq_skill_id: String = ""
@export var is_passive: bool = false
@export var passive_stat: String = ""
@export var passive_bonus_per_rank: int = 0


static func create_entry(cfg: Dictionary) -> SkillData:
	var s := SkillData.new()
	s.skill_id = str(cfg.get("skill_id", ""))
	s.class_id = str(cfg.get("class_id", ""))
	s.skill_name = str(cfg.get("skill_name", ""))
	s.description = str(cfg.get("description", ""))
	s.icon_path = str(cfg.get("icon_path", ""))
	s.cooldown = float(cfg.get("cooldown", 1.5))
	s.kind = str(cfg.get("kind", "melee"))
	s.mana_cost = int(cfg.get("mana_cost", _default_mana_for_skill(s)))
	s.cast_time = float(cfg.get("cast_time", 0.0))
	s.range_dist = float(cfg.get("range_dist", 3.0))
	s.damage = int(cfg.get("damage", 0))
	s.heal_amount = int(cfg.get("heal_amount", 0))
	s.buff_duration = float(cfg.get("buff_duration", 0.0))
	s.targeting_type = str(cfg.get("targeting_type", _default_targeting_for_kind(s.kind)))
	s.attack_angle_deg = float(cfg.get("attack_angle_deg", _default_angle_for_targeting(s.targeting_type)))
	s.animation_name = str(cfg.get("animation_name", "Idle"))
	s.accent_color = cfg.get("accent_color", Color.WHITE)
	s.secondary_color = cfg.get("secondary_color", Color.GOLD)
	s.sfx_id = str(cfg.get("sfx_id", "click"))
	s.speed = float(cfg.get("speed", 18.0))
	s.radius = float(cfg.get("radius", 2.0))
	s.job_tier = str(cfg.get("job_tier", "basic"))
	s.max_rank = int(cfg.get("max_rank", 5))
	s.prereq_skill_id = str(cfg.get("prereq_skill_id", ""))
	s.is_passive = bool(cfg.get("is_passive", false))
	s.passive_stat = str(cfg.get("passive_stat", ""))
	s.passive_bonus_per_rank = int(cfg.get("passive_bonus_per_rank", 0))
	return s


static func _default_mana_for_skill(s: SkillData) -> int:
	if s.skill_id in ["warrior_basic", "thief_dagger_strike", "archer_quick_shot"]:
		return 0
	if s.kind == "resurrect":
		return 35
	if s.kind in ["nova", "target_aoe"]:
		return 20
	if s.kind in ["heal", "buff"]:
		return 18
	return 12


static func _default_targeting_for_kind(k: String) -> String:
	match k:
		"melee", "aoe_melee":
			return "forward_cone"
		"projectile", "multi_projectile":
			return "directional"
		"nova", "target_aoe":
			return "area"
		_:
			return "self"


static func _default_angle_for_targeting(t: String) -> float:
	match t:
		"forward_cone":
			return 110.0
		"directional":
			return 45.0
		"area":
			return 360.0
		_:
			return 360.0
