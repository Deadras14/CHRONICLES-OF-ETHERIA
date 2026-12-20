package expansion

import (
	"math"
	"strings"
)

const (
	StatPointsPerBaseLevel = 5
	MaxPrimaryStat         = 99
	MaxJobLevel            = 50
)

type StatBlock struct {
	STR     int    `json:"str"`
	AGI     int    `json:"agi"`
	VIT     int    `json:"vit"`
	INT     int    `json:"int"`
	DEX     int    `json:"dex"`
	LUK     int    `json:"luk"`
	Unspent int    `json:"unspent_stat_points"`
	Preset  string `json:"stat_preset"`
}

type DerivedStats struct {
	MaxHP    int     `json:"max_hp"`
	MaxMP    int     `json:"max_mp"`
	PATK     int     `json:"patk"`
	MATK     int     `json:"matk"`
	DEF      int     `json:"def"`
	Accuracy int     `json:"accuracy"`
	CritPct  float64 `json:"crit_pct"`
	ASPD     int     `json:"aspd"`
}

// StatIncreaseCost scales at configurable 10-point thresholds: 1-10=2, 11-20=3, 21-30=4, etc.
func StatIncreaseCost(currentVal int) int {
	if currentVal < 1 {
		currentVal = 1
	}
	return 2 + (currentVal-1)/10
}

func ComputeDerivedStats(baseLevel int, s StatBlock) DerivedStats {
	maxHP := 120 + baseLevel*24 + s.VIT*18 + s.STR*2
	maxMP := 60 + baseLevel*10 + s.INT*14 + s.DEX*2
	patk := 12 + baseLevel*2 + s.STR*3 + s.DEX
	matk := 12 + baseLevel*2 + s.INT*3 + s.DEX
	def := 5 + baseLevel + s.VIT*2 + s.AGI/2
	acc := 75 + baseLevel + s.DEX*2 + s.LUK/2
	crit := math.Min(65.0, 5.0+float64(s.LUK)*0.45+float64(s.AGI)*0.1)
	aspd := 100 + s.AGI*2 + s.DEX/2
	if aspd > 195 {
		aspd = 195
	}
	return DerivedStats{
		MaxHP: maxHP, MaxMP: maxMP, PATK: patk, MATK: matk,
		DEF: def, Accuracy: acc, CritPct: math.Round(crit*10) / 10, ASPD: aspd,
	}
}

func StatCostsMap(s StatBlock) map[string]int {
	return map[string]int{
		"str": StatIncreaseCost(s.STR),
		"agi": StatIncreaseCost(s.AGI),
		"vit": StatIncreaseCost(s.VIT),
		"int": StatIncreaseCost(s.INT),
		"dex": StatIncreaseCost(s.DEX),
		"luk": StatIncreaseCost(s.LUK),
	}
}

// StatPresets define priority cycles for automatic allocation of unspent points.
var StatPresets = map[string][]string{
	"physical": {"str", "str", "vit", "agi", "dex"},
	"tank":     {"vit", "vit", "str", "dex", "agi"},
	"magic":    {"int", "int", "dex", "vit", "luk"},
	"ranged":   {"dex", "dex", "agi", "luk", "vit"},
	"critical": {"luk", "agi", "str", "dex", "vit"},
	"support":  {"int", "vit", "dex", "int", "luk"},
}

func AllocateSingleStat(s *StatBlock, statKey string) (bool, string) {
	k := strings.ToLower(strings.TrimSpace(statKey))
	var ptr *int
	switch k {
	case "str":
		ptr = &s.STR
	case "agi":
		ptr = &s.AGI
	case "vit":
		ptr = &s.VIT
	case "int":
		ptr = &s.INT
	case "dex":
		ptr = &s.DEX
	case "luk":
		ptr = &s.LUK
	default:
		return false, "unknown stat"
	}
	if *ptr >= MaxPrimaryStat {
		return false, "stat already at maximum (99)"
	}
	cost := StatIncreaseCost(*ptr)
	if s.Unspent < cost {
		return false, "insufficient stat points"
	}
	s.Unspent -= cost
	*ptr++
	return true, ""
}

// AutoAllocateStats distributes available unspent points according to a preset
// without ever overwriting previously allocated stats.
func AutoAllocateStats(s *StatBlock, preset string) (int, bool) {
	p := strings.ToLower(strings.TrimSpace(preset))
	order, ok := StatPresets[p]
	if !ok {
		return 0, false
	}
	s.Preset = p
	allocated := 0
	for guard := 0; guard < 500; guard++ {
		progressed := false
		for _, statKey := range order {
			if okStep, _ := AllocateSingleStat(s, statKey); okStep {
				allocated++
				progressed = true
			}
		}
		if !progressed {
			break
		}
	}
	return allocated, true
}

func JobEXPForNextLevel(jobLv int) int64 {
	if jobLv >= MaxJobLevel {
		return 0
	}
	return int64(80 + jobLv*jobLv*25)
}

func ApplyJobXP(jobLv int, jobXP, gain int64) (int, int64, int) {
	if jobLv >= MaxJobLevel || gain <= 0 {
		return jobLv, 0, 0
	}
	jobXP += gain
	gained := 0
	for jobLv < MaxJobLevel {
		req := JobEXPForNextLevel(jobLv)
		if jobXP < req {
			break
		}
		jobXP -= req
		jobLv++
		gained++
	}
	if jobLv >= MaxJobLevel {
		jobXP = 0
	}
	return jobLv, jobXP, gained
}
