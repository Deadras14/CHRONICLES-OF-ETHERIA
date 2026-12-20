package competitive

import (
	"crypto/sha256"
	"encoding/hex"
	"math"
	"strings"
)

const ActiveSeasonID = "S1_2026_12"

type NormalizationRuleset struct {
	NormalizedLevel       int  `json:"normalized_level"`
	EquipmentCapTier      int  `json:"equipment_cap_tier"`
	CosmeticsAffectCombat bool `json:"cosmetics_affect_combat"`
	GMPrivilegesAllowed   bool `json:"gm_privileges_allowed"`
}

var RankedRuleset = NormalizationRuleset{
	NormalizedLevel:       50,
	EquipmentCapTier:      7,
	CosmeticsAffectCombat: false,
	GMPrivilegesAllowed:   false,
}

var Top10IndividualTitles = []string{
	"ETHEREAL SOVEREIGN",
	"CELESTIAL CHAMPION",
	"ARCANE CONQUEROR",
	"DRAGONHEART",
	"ABYSS SLAYER",
	"ETERNAL VANGUARD",
	"VOIDBREAKER",
	"MYTHIC GUARDIAN",
	"AETHER KNIGHT",
	"RISING LEGEND",
}

var Top10GuildTitles = []string{
	"ETHEREAL DYNASTY",
	"CELESTIAL LEGION",
	"DRAGON EMPERORS",
	"ABYSS DOMINION",
	"ETERNAL ORDER",
	"ARCANE COUNCIL",
	"VOID SENTINELS",
	"MYTHIC ASCENDANCY",
	"AETHER GUARDIANS",
	"RISING LEGION",
}

func DivisionForRating(rating int) string {
	switch {
	case rating >= 2400:
		return "Ethereal"
	case rating >= 2100:
		return "Grandmaster"
	case rating >= 1850:
		return "Master"
	case rating >= 1650:
		return "Diamond"
	case rating >= 1450:
		return "Platinum"
	case rating >= 1250:
		return "Gold"
	case rating >= 1100:
		return "Silver"
	default:
		return "Bronze"
	}
}

func ComputeEloDelta(winnerRating, loserRating, kFactor int) (int, int) {
	if kFactor <= 0 {
		kFactor = 32
	}
	expectedWin := 1.0 / (1.0 + math.Pow(10.0, float64(loserRating-winnerRating)/400.0))
	gain := int(math.Round(float64(kFactor) * (1.0 - expectedWin)))
	if gain < 4 {
		gain = 4
	}
	loss := gain
	if loserRating-loss < 100 {
		loss = loserRating - 100
		if loss < 0 {
			loss = 0
		}
	}
	return gain, loss
}

func HashRedeemCode(raw string) string {
	norm := strings.ToUpper(strings.TrimSpace(raw))
	sum := sha256.Sum256([]byte(norm))
	return hex.EncodeToString(sum[:])
}
