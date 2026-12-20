package inventory

import (
	"crypto/rand"
	"math/big"
)

const MaxEnhancementLevel = 10

type EnhancementTier struct {
	TargetLevel    int
	SuccessPct     int
	BonusPct       int
	GoldCost       int64
	StonesRequired int
	DowngradeOnFail bool
}

var EnhancementTable = map[int]EnhancementTier{
	1:  {TargetLevel: 1, SuccessPct: 95, BonusPct: 8, GoldCost: 50, StonesRequired: 1, DowngradeOnFail: false},
	2:  {TargetLevel: 2, SuccessPct: 85, BonusPct: 16, GoldCost: 80, StonesRequired: 1, DowngradeOnFail: false},
	3:  {TargetLevel: 3, SuccessPct: 75, BonusPct: 25, GoldCost: 120, StonesRequired: 1, DowngradeOnFail: false},
	4:  {TargetLevel: 4, SuccessPct: 60, BonusPct: 36, GoldCost: 200, StonesRequired: 2, DowngradeOnFail: true},
	5:  {TargetLevel: 5, SuccessPct: 50, BonusPct: 48, GoldCost: 300, StonesRequired: 2, DowngradeOnFail: true},
	6:  {TargetLevel: 6, SuccessPct: 40, BonusPct: 62, GoldCost: 450, StonesRequired: 2, DowngradeOnFail: true},
	7:  {TargetLevel: 7, SuccessPct: 30, BonusPct: 78, GoldCost: 650, StonesRequired: 3, DowngradeOnFail: true},
	8:  {TargetLevel: 8, SuccessPct: 22, BonusPct: 96, GoldCost: 900, StonesRequired: 3, DowngradeOnFail: true},
	9:  {TargetLevel: 9, SuccessPct: 15, BonusPct: 118, GoldCost: 1300, StonesRequired: 4, DowngradeOnFail: true},
	10: {TargetLevel: 10, SuccessPct: 10, BonusPct: 145, GoldCost: 2000, StonesRequired: 5, DowngradeOnFail: true},
}

func ComputeEnhancedStats(baseStats map[string]int, enhLevel int) map[string]int {
	out := map[string]int{}
	bonusPct := 0
	if tier, ok := EnhancementTable[enhLevel]; ok {
		bonusPct = tier.BonusPct
	}
	for k, v := range baseStats {
		if v <= 0 {
			out[k] = 0
			continue
		}
		if bonusPct == 0 {
			out[k] = v
			continue
		}
		scaled := (v*(100+bonusPct) + 99) / 100
		if scaled <= v {
			scaled = v + 1
		}
		out[k] = scaled
	}
	return out
}

func RollEnhancementAttempt(currentLevel int, useProtection bool, useLucky bool) (newLevel int, succeeded bool, ok bool) {
	if currentLevel < 0 || currentLevel >= MaxEnhancementLevel {
		return currentLevel, false, false
	}
	tier, exists := EnhancementTable[currentLevel+1]
	if !exists {
		return currentLevel, false, false
	}
	chance := tier.SuccessPct
	if useLucky {
		chance += 15
		if chance > 100 {
			chance = 100
		}
	}
	n, err := rand.Int(rand.Reader, big.NewInt(100))
	if err != nil {
		return currentLevel, false, false
	}
	if int(n.Int64()) < chance {
		return currentLevel + 1, true, true
	}
	if tier.DowngradeOnFail && !useProtection && currentLevel > 0 {
		return currentLevel - 1, false, true
	}
	return currentLevel, false, true
}
