class_name LevelProgression
extends RefCounted

## Client mirror of the server-authoritative Level 1-100 nonlinear Base EXP curve.
## Hard cap: Level 100 (never Level 101). Exactly 3 Skill Points per genuine Base Level.

const MIN_LEVEL := 1
const MAX_LEVEL := 100
const SKILL_POINTS_PER_LEVEL := 3
const MAX_SINGLE_AWARD := 20000000
const MAX_CATCHUP_BONUS := 1.50


static func xp_to_next_level(level: int) -> int:
	if level < MIN_LEVEL or level >= MAX_LEVEL:
		return 0
	var base := 100 * level + 25 * level * level
	var cubic := int(floor(float(level * level * level * 2) / 5.0))
	var raw := 0
	if level >= 90:
		raw = int(floor(float((base + cubic * 8) * 18) / 10.0))
	elif level >= 80:
		raw = int(floor(float((base + cubic * 5) * 14) / 10.0))
	elif level >= 60:
		raw = int(floor(float((base + cubic * 3) * 12) / 10.0))
	elif level >= 40:
		raw = base + cubic * 2
	elif level >= 20:
		raw = base + cubic
	else:
		raw = base + int(floor(float(cubic) / 2.0))
	return int(floor(float(raw + 12) / 25.0)) * 25


static func cumulative_xp_for_level(level: int) -> int:
	if level <= MIN_LEVEL:
		return 0
	var cap := mini(level, MAX_LEVEL)
	var total := 0
	for lv in range(MIN_LEVEL, cap):
		total += xp_to_next_level(lv)
	return total


static func progress_percent(level: int, current_xp: int) -> float:
	if level >= MAX_LEVEL:
		return 100.0
	var req := xp_to_next_level(level)
	if req <= 0 or current_xp <= 0:
		return 0.0
	return clampf((float(current_xp) / float(req)) * 100.0, 0.0, 100.0)


static func compute_catchup_multiplier(char_level: int, server_ref_level: int) -> float:
	if char_level < MIN_LEVEL or char_level >= MAX_LEVEL or server_ref_level <= char_level:
		return 1.0
	var gap := server_ref_level - char_level
	if gap < 10:
		return 1.0
	var t := clampf(float(gap - 10) / 30.0, 0.0, 1.0)
	return snappedf(1.0 + t * (MAX_CATCHUP_BONUS - 1.0), 0.01)


static func apply_xp(current_level: int, current_xp: int, delta_xp: int) -> Dictionary:
	var level := maxi(current_level, MIN_LEVEL)
	if level >= MAX_LEVEL:
		return {"level": MAX_LEVEL, "xp": 0, "levels_gained": 0, "skill_points_gained": 0, "is_max_level": true}
	var xp := maxi(current_xp, 0)
	if delta_xp <= 0:
		return {"level": level, "xp": xp, "levels_gained": 0, "skill_points_gained": 0, "is_max_level": false}

	var award := mini(delta_xp, MAX_SINGLE_AWARD)
	xp += award
	var gained := 0

	while level < MAX_LEVEL:
		var req := xp_to_next_level(level)
		if req <= 0 or xp < req:
			break
		xp -= req
		level += 1
		gained += 1

	if level >= MAX_LEVEL:
		level = MAX_LEVEL
		xp = 0

	return {
		"level": level,
		"xp": xp,
		"levels_gained": gained,
		"skill_points_gained": gained * SKILL_POINTS_PER_LEVEL,
		"is_max_level": level >= MAX_LEVEL,
	}


static func format_level_badge(level: int) -> String:
	if level >= MAX_LEVEL:
		return "MAX LEVEL (Lv. 100)"
	return "Lv. %d" % maxi(level, MIN_LEVEL)
