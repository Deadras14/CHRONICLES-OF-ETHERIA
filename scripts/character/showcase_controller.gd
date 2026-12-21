class_name ShowcaseController
extends Node

## Manages automatic randomized class demonstrations and manual skill showcase
## cooldowns on the Character Selection screen.

signal skill_triggered(skill: SkillData, is_auto: bool)
signal cooldowns_updated(remaining: Dictionary, totals: Dictionary)

const AUTO_INTERVAL_MIN := 4.5
const AUTO_INTERVAL_MAX := 7.8

var _class_id: String = ""
var _skills: Array[SkillData] = []
var _cooldowns: Dictionary = {}
var _totals: Dictionary = {}
var _auto_timer: float = 4.0
var _auto_index: int = 0
var _active: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func configure_for_class(class_id: String) -> Array[SkillData]:
	_class_id = class_id.to_lower()
	_skills = ClassSkillRegistry.get_skills_for_class(_class_id)
	_cooldowns.clear()
	_totals.clear()
	for s in _skills:
		_cooldowns[s.skill_id] = 0.0
		_totals[s.skill_id] = s.cooldown
	_auto_index = 0
	_auto_timer = _rng.randf_range(AUTO_INTERVAL_MIN, AUTO_INTERVAL_MAX)
	_active = not _skills.is_empty()
	cooldowns_updated.emit(_cooldowns, _totals)
	return _skills


func set_paused(paused: bool) -> void:
	_active = not paused and not _skills.is_empty()


func trigger_manual_skill(skill_id: String) -> bool:
	var skill := _find_skill(skill_id)
	if skill == null:
		return false
	if float(_cooldowns.get(skill_id, 0.0)) > 0.01:
		return false
	_cooldowns[skill_id] = skill.cooldown
	_totals[skill_id] = skill.cooldown
	_auto_timer = _rng.randf_range(AUTO_INTERVAL_MIN, AUTO_INTERVAL_MAX)
	skill_triggered.emit(skill, false)
	cooldowns_updated.emit(_cooldowns, _totals)
	return true


func _exit_tree() -> void:
	_active = false
	_skills.clear()


func trigger_auto_demo() -> void:
	if not is_inside_tree() or not _active or _skills.is_empty():
		return
	var skill := _skills[_auto_index % _skills.size()]
	_auto_index = (_auto_index + 1) % _skills.size()
	skill_triggered.emit(skill, true)


func get_skills() -> Array[SkillData]:
	return _skills


func get_remaining_cooldown(skill_id: String) -> float:
	return float(_cooldowns.get(skill_id, 0.0))


func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	var changed := false
	for sid in _cooldowns.keys():
		var rem := float(_cooldowns[sid])
		if rem > 0.0:
			rem = maxf(rem - delta, 0.0)
			_cooldowns[sid] = rem
			changed = true
	if changed:
		cooldowns_updated.emit(_cooldowns, _totals)

	if not _active or _skills.is_empty():
		return
	_auto_timer -= delta
	if _auto_timer <= 0.0:
		_auto_timer = _rng.randf_range(AUTO_INTERVAL_MIN, AUTO_INTERVAL_MAX)
		trigger_auto_demo()


func _find_skill(skill_id: String) -> SkillData:
	for s in _skills:
		if s.skill_id == skill_id:
			return s
	return null
