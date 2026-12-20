class_name LevelProgression
extends RefCounted

## Client mirror of the server-authoritative Level 1-100 XP progression curve.
## Hard cap: Level 100 (never Level 101).

const MIN_LEVEL := 1
const MAX_LEVEL := 100
const MAX_SINGLE_AWARD := 5000000


static func xp_to_next_level(level: int) -> int:
	if level < MIN_LEVEL or level >= MAX_LEVEL:
		return 0
	var base := 100 * level + 25 * level * level
	var mult_num := 100
	if level >= 81:
		mult_num = 160
	elif level >= 51:
		mult_num = 125
	var raw := (base * mult_num) / 100
	return ((raw + 12) / 25) * 25


static func apply_xp(current_level: int, current_xp: int, delta_xp: int) -> Dictionary:
	var level := maxi(current_level, MIN_LEVEL)
	if level >= MAX_LEVEL:
		return {"level": MAX_LEVEL, "xp": 0, "levels_gained": 0, "is_max_level": true}
	var xp := maxi(current_xp, 0)
	if delta_xp <= 0:
		return {"level": level, "xp": xp, "levels_gained": 0, "is_max_level": false}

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
		"is_max_level": level >= MAX_LEVEL,
	}


static func format_level_badge(level: int) -> String:
	if level >= MAX_LEVEL:
		return "MAX LEVEL (Lv. 100)"
	return "Lv. %d" % maxi(level, MIN_LEVEL)
