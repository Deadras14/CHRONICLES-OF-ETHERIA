class_name EnhancementRules
extends RefCounted

## Configurable +0 through +10 equipment enhancement rules, stat progression,
## material/gold costs, and visual tier definitions.

const MAX_ENHANCEMENT := 10
const LUCKY_CHARM_BONUS_PCT := 15

const TIERS := {
	1:  {"success_pct": 95, "bonus_pct": 8,   "gold": 50,   "stones": 1, "downgrade_on_fail": false},
	2:  {"success_pct": 85, "bonus_pct": 16,  "gold": 80,   "stones": 1, "downgrade_on_fail": false},
	3:  {"success_pct": 75, "bonus_pct": 25,  "gold": 120,  "stones": 1, "downgrade_on_fail": false},
	4:  {"success_pct": 60, "bonus_pct": 36,  "gold": 200,  "stones": 2, "downgrade_on_fail": true},
	5:  {"success_pct": 50, "bonus_pct": 48,  "gold": 300,  "stones": 2, "downgrade_on_fail": true},
	6:  {"success_pct": 40, "bonus_pct": 62,  "gold": 450,  "stones": 2, "downgrade_on_fail": true},
	7:  {"success_pct": 30, "bonus_pct": 78,  "gold": 650,  "stones": 3, "downgrade_on_fail": true},
	8:  {"success_pct": 22, "bonus_pct": 96,  "gold": 900,  "stones": 3, "downgrade_on_fail": true},
	9:  {"success_pct": 15, "bonus_pct": 118, "gold": 1300, "stones": 4, "downgrade_on_fail": true},
	10: {"success_pct": 10, "bonus_pct": 145, "gold": 2000, "stones": 5, "downgrade_on_fail": true},
}


static func get_next_tier(current_level: int) -> Dictionary:
	var next_lvl := current_level + 1
	if next_lvl < 1 or next_lvl > MAX_ENHANCEMENT:
		return {}
	return TIERS.get(next_lvl, {}).duplicate()


static func compute_enhanced_stats(base_stats: Dictionary, enhancement_level: int) -> Dictionary:
	var enh := clampi(enhancement_level, 0, MAX_ENHANCEMENT)
	var bonus_pct := int(TIERS.get(enh, {}).get("bonus_pct", 0))
	var out := {}
	for k in base_stats.keys():
		var v := int(base_stats[k])
		if v <= 0:
			out[k] = 0
		elif bonus_pct == 0:
			out[k] = v
		else:
			var scaled := int(ceili(float(v * (100 + bonus_pct)) / 100.0))
			if scaled <= v:
				scaled = v + 1
			out[k] = scaled
	return out


static func get_visual_tier(enhancement_level: int) -> Dictionary:
	var enh := clampi(enhancement_level, 0, MAX_ENHANCEMENT)
	if enh <= 0:
		return {"name": "Unenhanced (+0)", "color": Color(0.8, 0.8, 0.8), "secondary": Color(0.8, 0.8, 0.8), "particles": 0, "intensity": 0.0}
	elif enh <= 3:
		return {"name": "Silver Polish (+%d)" % enh, "color": Color(0.92, 0.95, 1.0), "secondary": Color(0.78, 0.84, 0.92), "particles": 0, "intensity": 0.45}
	elif enh <= 6:
		return {"name": "Arcane Temper (+%d)" % enh, "color": Color(0.35, 0.56, 1.0), "secondary": Color(0.58, 0.36, 0.98), "particles": 8, "intensity": 0.85}
	elif enh == 7:
		return {"name": "Cyan Radiance (+7)", "color": Color(0.22, 0.92, 1.0), "secondary": Color(0.55, 0.98, 1.0), "particles": 14, "intensity": 1.2}
	elif enh == 8:
		return {"name": "Violet Surge (+8)", "color": Color(0.68, 0.32, 1.0), "secondary": Color(0.88, 0.48, 1.0), "particles": 18, "intensity": 1.45}
	elif enh == 9:
		return {"name": "Solar Gold (+9)", "color": Color(1.0, 0.84, 0.28), "secondary": Color(1.0, 0.95, 0.65), "particles": 22, "intensity": 1.75}
	else:
		return {"name": "Blazing Zenith (+10)", "color": Color(1.0, 0.72, 0.18), "secondary": Color(1.0, 0.28, 0.12), "particles": 28, "intensity": 2.1}
