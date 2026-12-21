package progression

import (
	"math"
	"strings"
)

const (
	MinLevel          = 1
	MaxLevel          = 100
	SkillPointsPerLvl = 3
	MaxSingleAward    = int64(20_000_000)
	MaxCatchUpBonus   = 1.50
)

// XPToNextLevel returns the authoritative Base EXP required to advance from `level` to `level + 1`.
// Strictly increasing nonlinear curve across Levels 1–99; returns 0 at MaxLevel (100).
func XPToNextLevel(level int) int64 {
	if level < MinLevel || level >= MaxLevel {
		return 0
	}
	l := int64(level)
	base := 100*l + 25*l*l
	cubic := (l * l * l * 2) / 5
	var raw int64
	switch {
	case level >= 90:
		raw = ((base + cubic*8) * 18) / 10
	case level >= 80:
		raw = ((base + cubic*5) * 14) / 10
	case level >= 60:
		raw = ((base + cubic*3) * 12) / 10
	case level >= 40:
		raw = base + cubic*2
	case level >= 20:
		raw = base + cubic
	default:
		raw = base + cubic/2
	}
	return ((raw + 12) / 25) * 25
}

// CumulativeXPForLevel returns total Base EXP required from Level 1 to reach `level`.
func CumulativeXPForLevel(level int) int64 {
	if level <= MinLevel {
		return 0
	}
	if level > MaxLevel {
		level = MaxLevel
	}
	var sum int64
	for lv := MinLevel; lv < level; lv++ {
		sum += XPToNextLevel(lv)
	}
	return sum
}

// ProgressPercent returns 0..100 HUD percentage toward the next Base Level.
func ProgressPercent(level int, currentXP int64) float64 {
	if level >= MaxLevel {
		return 100.0
	}
	req := XPToNextLevel(level)
	if req <= 0 || currentXP <= 0 {
		return 0.0
	}
	pct := (float64(currentXP) / float64(req)) * 100.0
	if pct > 100.0 {
		pct = 100.0
	}
	return math.Round(pct*100) / 100
}

// SkillPointsForLevelUps strictly grants 3 Skill Points per genuine Base Level gained.
func SkillPointsForLevelUps(levelsGained int) int {
	if levelsGained <= 0 {
		return 0
	}
	return levelsGained * SkillPointsPerLvl
}

// ComputeCatchUpBonusMultiplier calculates a server-authoritative catch-up EXP multiplier (1.00..1.50)
// based on server progression reference level vs character level. Gradually tapers to 1.0 as player catches up.
func ComputeCatchUpBonusMultiplier(charLevel, serverRefLevel int) float64 {
	if charLevel < MinLevel || charLevel >= MaxLevel || serverRefLevel <= charLevel {
		return 1.0
	}
	gap := serverRefLevel - charLevel
	if gap < 10 {
		return 1.0
	}
	// +0.50 max at >= 40 levels behind, tapering linearly down to 1.00 at < 10 levels behind
	t := float64(gap-10) / 30.0
	if t > 1.0 {
		t = 1.0
	}
	mult := 1.0 + t*(MaxCatchUpBonus-1.0)
	return math.Round(mult*100) / 100
}

// ComputeMonsterXP calculates server-authoritative monster EXP considering monster level,
// category, character level delta (anti-low-level farming), and active party participation.
func ComputeMonsterXP(monsterLevel int, category string, charLevel int, partySize int, contributed bool) int64 {
	if !contributed || charLevel >= MaxLevel || monsterLevel < 1 {
		return 0
	}
	diff := charLevel - monsterLevel
	var levelDeltaMult float64
	switch {
	case diff >= 15:
		return 0 // grey monster: no useful EXP
	case diff >= 10:
		levelDeltaMult = 0.15
	case diff >= 5:
		levelDeltaMult = 0.50
	case diff <= -3:
		levelDeltaMult = 1.20 // capped bonus for tougher monsters
	default:
		levelDeltaMult = 1.0
	}

	catMult := 1.0
	switch strings.ToLower(strings.TrimSpace(category)) {
	case "strong", "rare":
		catMult = 1.8
	case "elite":
		catMult = 3.5
	case "mini_boss", "miniboss":
		catMult = 8.0
	case "boss", "field_mvp":
		catMult = 15.0
	}

	baseXP := float64(24 + monsterLevel*16 + monsterLevel*monsterLevel*2)
	xp := baseXP * catMult * levelDeltaMult

	if partySize > 1 {
		if partySize > 8 {
			partySize = 8
		}
		coopMult := (1.0 + 0.15*float64(partySize-1)) / float64(partySize)
		xp *= coopMult
	}
	res := int64(math.Round(xp))
	if res < 1 && levelDeltaMult > 0 {
		res = 1
	}
	return res
}

// NormalizePvPStats returns a bracket-normalized copy of combat stats for fair PvP
// without modifying the character's PvE stats.
func NormalizePvPStats(pveStats map[string]int, charLevel int) map[string]int {
	out := make(map[string]int, len(pveStats))
	for k, v := range pveStats {
		out[k] = v
	}
	// Bracket target baseline (compresses extreme gear gaps while preserving 35% of build identity)
	bracketBaseHP := 400 + charLevel*20
	bracketBaseAtk := 40 + charLevel*4
	bracketBaseDef := 20 + charLevel*2
	if v, ok := out["hp"]; ok {
		out["hp"] = int(math.Round(float64(bracketBaseHP)*0.65 + float64(v)*0.35))
	}
	if v, ok := out["attack"]; ok {
		out["attack"] = int(math.Round(float64(bracketBaseAtk)*0.65 + float64(v)*0.35))
	}
	if v, ok := out["defense"]; ok {
		out["defense"] = int(math.Round(float64(bracketBaseDef)*0.65 + float64(v)*0.35))
	}
	return out
}

// ApplyXP adds deltaXP to (currentLevel, currentXP), advancing through multiple
// thresholds if needed, and strictly enforcing the Level 100 hard cap.
func ApplyXP(currentLevel int, currentXP int64, deltaXP int64) (int, int64, int) {
	if currentLevel < MinLevel {
		currentLevel = MinLevel
	}
	if currentLevel >= MaxLevel {
		return MaxLevel, 0, 0
	}
	if currentXP < 0 {
		currentXP = 0
	}
	if deltaXP <= 0 {
		return currentLevel, currentXP, 0
	}
	if deltaXP > MaxSingleAward {
		deltaXP = MaxSingleAward
	}

	level := currentLevel
	xp := currentXP + deltaXP
	gained := 0

	for level < MaxLevel {
		req := XPToNextLevel(level)
		if req <= 0 || xp < req {
			break
		}
		xp -= req
		level++
		gained++
	}

	if level >= MaxLevel {
		level = MaxLevel
		xp = 0
	}
	return level, xp, gained
}
