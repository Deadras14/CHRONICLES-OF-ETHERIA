package dungeon

type DungeonDef struct {
	DungeonID        string `json:"dungeon_id"`
	Name             string `json:"name"`
	RecommendedLevel int    `json:"recommended_level"`
	MinLevel         int    `json:"min_level"`
	TotalStages      int    `json:"total_stages"`
	CompletionXP     int    `json:"completion_xp"`
	CompletionGold   int    `json:"completion_gold"`
}

var Dungeons = map[string]DungeonDef{
	"forgotten_catacombs": {
		DungeonID:        "forgotten_catacombs",
		Name:             "The Forgotten Catacombs",
		RecommendedLevel: 5,
		MinLevel:         1,
		TotalStages:      4, // 1: Crypt Hall, 2: Bone Gallery, 3: Elite Ossuary, 4: Dragon Sanctum
		CompletionXP:     350,
		CompletionGold:   150,
	},
}

var ValidClaimRewards = map[string][]string{
	"elite":      {"mat_enhance_stone", "mat_silver_ore"},
	"boss":       {"wpn_dawn_greatsword", "mat_enhance_stone", "mat_protect_stone"},
	"treasure":   {"acc_frontier_ring", "mat_gold_ore", "mat_lucky_charm"},
	"completion": {"mat_enhance_stone"},
}
