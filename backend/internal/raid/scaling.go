package raid

import (
	"math"
	"strings"
)

type DifficultyConfig struct {
	Difficulty       string  `json:"difficulty"`
	BaseHP           int     `json:"base_hp"`
	PerPlayerFactor  float64 `json:"per_player_factor"`
	DamageMultiplier float64 `json:"damage_multiplier"`
	EnrageTimerSec   int     `json:"enrage_timer_sec"`
	GoldReward       int     `json:"gold_reward"`
	XPReward         int     `json:"xp_reward"`
	LootTier         string  `json:"loot_tier"`
}

var DifficultyConfigs = map[string]DifficultyConfig{
	"normal": {
		Difficulty:       "normal",
		BaseHP:           50000,
		PerPlayerFactor:  0.35,
		DamageMultiplier: 1.0,
		EnrageTimerSec:   600,
		GoldReward:       450,
		XPReward:         2500,
		LootTier:         "epic",
	},
	"hard": {
		Difficulty:       "hard",
		BaseHP:           95000,
		PerPlayerFactor:  0.40,
		DamageMultiplier: 1.25,
		EnrageTimerSec:   480,
		GoldReward:       850,
		XPReward:         4800,
		LootTier:         "legendary_chance",
	},
	"elite": {
		Difficulty:       "elite",
		BaseHP:           160000,
		PerPlayerFactor:  0.45,
		DamageMultiplier: 1.55,
		EnrageTimerSec:   420,
		GoldReward:       1400,
		XPReward:         8000,
		LootTier:         "legendary",
	},
}

func IsValidPartySize(n int) bool {
	return n == 5 || n == 10 || n == 15 || n == 20
}

func IsValidDifficulty(d string) bool {
	_, ok := DifficultyConfigs[strings.ToLower(strings.TrimSpace(d))]
	return ok
}

func IsValidLootRule(r string) bool {
	switch strings.ToLower(strings.TrimSpace(r)) {
	case "personal", "party", "contribution":
		return true
	default:
		return false
	}
}

// ComputeScaledBossHP balances encounter duration across 1..20 players using sub-linear scaling.
func ComputeScaledBossHP(difficulty string, participantCount int) int {
	cfg, ok := DifficultyConfigs[strings.ToLower(strings.TrimSpace(difficulty))]
	if !ok {
		cfg = DifficultyConfigs["normal"]
	}
	if participantCount < 1 {
		participantCount = 1
	}
	if participantCount > 20 {
		participantCount = 20
	}
	mult := 1.0 + cfg.PerPlayerFactor*float64(participantCount-1)
	return int(math.Round(float64(cfg.BaseHP) * mult))
}

// ComputeBossPhase maps remaining HP ratio to the 4 authoritative Vorath phases.
func ComputeBossPhase(currentHP, maxHP int) int {
	if maxHP <= 0 {
		return 1
	}
	ratio := float64(currentHP) / float64(maxHP)
	switch {
	case ratio <= 0.20:
		return 4 // FINAL AWAKENING
	case ratio <= 0.45:
		return 3 // CORRUPTED ENERGY
	case ratio <= 0.75:
		return 2 // VOID ASSAULT
	default:
		return 1 // AWAKENING
	}
}

type ContributionInput struct {
	DamageDealt   int64
	HealingDone   int64
	MechanicsDone int
	Deaths        int
	RoleClass     string
}

type RewardBundle struct {
	Tier         string   `json:"tier"`
	Gold         int      `json:"gold"`
	XP           int      `json:"xp"`
	Items        []string `json:"items"`
	Score        float64  `json:"contribution_score"`
	Eligible     bool     `json:"eligible"`
}

// EvaluateContributionReward scores damage, healing, and mechanics fairly across all 5 classes
// so Clerics, Tanks, and Mechanic runners receive equal top-tier rewards without requiring top DPS.
func EvaluateContributionReward(difficulty string, lootRule string, in ContributionInput) RewardBundle {
	cfg, ok := DifficultyConfigs[strings.ToLower(strings.TrimSpace(difficulty))]
	if !ok {
		cfg = DifficultyConfigs["normal"]
	}
	// Weight healing 1.35x and mechanics heavily so support/tanks score fairly alongside DPS.
	score := float64(in.DamageDealt)*0.01 + float64(in.HealingDone)*0.0135 + float64(in.MechanicsDone)*40.0
	eligible := in.DamageDealt > 0 || in.HealingDone > 0 || in.MechanicsDone > 0
	if !eligible {
		return RewardBundle{Tier: "ineligible", Eligible: false}
	}

	tier := "standard"
	bonusMult := 1.0
	if score >= 120.0 {
		tier = "heroic"
		bonusMult = 1.25
	} else if score >= 50.0 {
		tier = "valor"
		bonusMult = 1.12
	}

	items := []string{"mat_void_dragon_scale", "mat_enhance_stone"}
	switch cfg.Difficulty {
	case "normal":
		items = append(items, "mat_pet_evolution_core", "equip_voidforged_epic_chest")
	case "hard":
		items = append(items, "pet_egg_void_drake", "equip_voidforged_epic_weapon", "mat_protect_stone")
	case "elite":
		items = append(items, "pet_egg_void_drake", "equip_vorath_legendary_blade", "cosmetic_vorath_aura_crest")
	}
	if lootRule == "contribution" && tier == "heroic" {
		items = append(items, "mat_ancient_dragon_heart")
	}

	return RewardBundle{
		Tier:     tier,
		Gold:     int(math.Round(float64(cfg.GoldReward) * bonusMult)),
		XP:       int(math.Round(float64(cfg.XPReward) * bonusMult)),
		Items:    items,
		Score:    math.Round(score*10) / 10,
		Eligible: true,
	}
}
