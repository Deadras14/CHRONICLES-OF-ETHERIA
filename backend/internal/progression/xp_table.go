package progression

const (
	MinLevel        = 1
	MaxLevel        = 100
	MaxSingleAward  = int64(5_000_000)
)

// XPToNextLevel returns the XP required to advance from `level` to `level + 1`.
// At MaxLevel (100) or above, returns 0 because progression stops permanently.
func XPToNextLevel(level int) int64 {
	if level < MinLevel || level >= MaxLevel {
		return 0
	}
	l := int64(level)
	base := 100*l + 25*l*l
	multNum := int64(100)
	if level >= 81 {
		multNum = 160
	} else if level >= 51 {
		multNum = 125
	}
	raw := (base * multNum) / 100
	// Round to nearest 25 for clean readable numbers
	return ((raw + 12) / 25) * 25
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
