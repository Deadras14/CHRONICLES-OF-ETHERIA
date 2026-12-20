package professions

import (
	"math"
)

const MaxRankIndex = 4

type RankDef struct {
	Index      int    `json:"index"`
	Name       string `json:"name"`
	RequiredXP int    `json:"required_xp"`
}

var Ranks = []RankDef{
	{Index: 0, Name: "Novice", RequiredXP: 0},
	{Index: 1, Name: "Apprentice", RequiredXP: 100},
	{Index: 2, Name: "Journeyman", RequiredXP: 300},
	{Index: 3, Name: "Expert", RequiredXP: 700},
	{Index: 4, Name: "Master", RequiredXP: 1400},
}

var AllProfessions = []string{"mining", "herbalism", "blacksmithing", "alchemy"}

type GatheringNodeDef struct {
	NodeID         string  `json:"node_id"`
	Name           string  `json:"name"`
	ProfessionID   string  `json:"profession_id"`
	ResourceItemID string  `json:"resource_item_id"`
	RequiredRank   int     `json:"required_rank"`
	MinYield       int     `json:"min_yield"`
	MaxYield       int     `json:"max_yield"`
	XPRate         int     `json:"xp_reward"`
	RespawnSec     int     `json:"respawn_sec"`
	PosX           float64 `json:"pos_x"`
	PosZ           float64 `json:"pos_z"`
}

var GatheringNodes = map[string]GatheringNodeDef{
	"node_copper_1": {
		NodeID: "node_copper_1", Name: "Copper Vein", ProfessionID: "mining",
		ResourceItemID: "mat_copper_ore", RequiredRank: 0, MinYield: 1, MaxYield: 2,
		XPRate: 25, RespawnSec: 15, PosX: -18.0, PosZ: -18.0,
	},
	"node_copper_2": {
		NodeID: "node_copper_2", Name: "Copper Vein", ProfessionID: "mining",
		ResourceItemID: "mat_copper_ore", RequiredRank: 0, MinYield: 1, MaxYield: 2,
		XPRate: 25, RespawnSec: 15, PosX: 20.0, PosZ: -20.0,
	},
	"node_iron_1": {
		NodeID: "node_iron_1", Name: "Highland Iron Vein", ProfessionID: "mining",
		ResourceItemID: "mat_iron_ore", RequiredRank: 1, MinYield: 1, MaxYield: 2,
		XPRate: 40, RespawnSec: 20, PosX: -28.0, PosZ: -28.0,
	},
	"node_silver_1": {
		NodeID: "node_silver_1", Name: "Moonlight Silver Vein", ProfessionID: "mining",
		ResourceItemID: "mat_silver_ore", RequiredRank: 2, MinYield: 1, MaxYield: 2,
		XPRate: 65, RespawnSec: 30, PosX: 30.0, PosZ: -32.0,
	},
	"node_gold_1": {
		NodeID: "node_gold_1", Name: "Sunfire Gold Vein", ProfessionID: "mining",
		ResourceItemID: "mat_gold_ore", RequiredRank: 3, MinYield: 1, MaxYield: 1,
		XPRate: 100, RespawnSec: 45, PosX: 36.0, PosZ: -48.0,
	},
	"node_herb_healing_1": {
		NodeID: "node_herb_healing_1", Name: "Healing Herb Patch", ProfessionID: "herbalism",
		ResourceItemID: "mat_healing_herb", RequiredRank: 0, MinYield: 1, MaxYield: 2,
		XPRate: 25, RespawnSec: 15, PosX: -14.0, PosZ: 18.0,
	},
	"node_herb_healing_2": {
		NodeID: "node_herb_healing_2", Name: "Healing Herb Patch", ProfessionID: "herbalism",
		ResourceItemID: "mat_healing_herb", RequiredRank: 0, MinYield: 1, MaxYield: 2,
		XPRate: 25, RespawnSec: 15, PosX: 16.0, PosZ: 22.0,
	},
	"node_herb_medicinal_1": {
		NodeID: "node_herb_medicinal_1", Name: "Sunleaf Medicinal Bush", ProfessionID: "herbalism",
		ResourceItemID: "mat_medicinal_plant", RequiredRank: 1, MinYield: 1, MaxYield: 2,
		XPRate: 40, RespawnSec: 20, PosX: -26.0, PosZ: 28.0,
	},
	"node_herb_magic_1": {
		NodeID: "node_herb_magic_1", Name: "Veilbloom Magical Herb", ProfessionID: "herbalism",
		ResourceItemID: "mat_magical_herb", RequiredRank: 2, MinYield: 1, MaxYield: 2,
		XPRate: 70, RespawnSec: 30, PosX: -32.0, PosZ: -48.0,
	},
}

type MaterialReq struct {
	ItemID   string `json:"item_id"`
	Quantity int    `json:"quantity"`
}

type RecipeDef struct {
	RecipeID       string        `json:"recipe_id"`
	Name           string        `json:"name"`
	ProfessionID   string        `json:"profession_id"`
	StationID      string        `json:"station_id"`
	RequiredRank   int           `json:"required_rank"`
	RequiredLevel  int           `json:"required_level"`
	Materials      []MaterialReq `json:"materials"`
	OutputItemID   string        `json:"output_item_id"`
	OutputQuantity int           `json:"output_quantity"`
	XPReward       int           `json:"xp_reward"`
	DurationSec    float64       `json:"duration_sec"`
}

var Recipes = map[string]RecipeDef{
	"rec_copper_ingot": {
		RecipeID: "rec_copper_ingot", Name: "Smelt Copper Ingot", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 0, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_copper_ore", Quantity: 2}},
		OutputItemID: "mat_copper_ingot", OutputQuantity: 1, XPReward: 20, DurationSec: 1.0,
	},
	"rec_iron_sword": {
		RecipeID: "rec_iron_sword", Name: "Forge Asteria Iron Sword", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 0, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_copper_ingot", Quantity: 1}, {ItemID: "mat_iron_ore", Quantity: 2}},
		OutputItemID: "wpn_iron_sword", OutputQuantity: 1, XPReward: 35, DurationSec: 1.5,
	},
	"rec_oak_shield": {
		RecipeID: "rec_oak_shield", Name: "Forge Garrison Kite Shield", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 1, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_copper_ingot", Quantity: 2}, {ItemID: "mat_iron_ore", Quantity: 2}},
		OutputItemID: "off_oak_shield", OutputQuantity: 1, XPReward: 50, DurationSec: 1.5,
	},
	"rec_iron_helm": {
		RecipeID: "rec_iron_helm", Name: "Forge Vanguard Helm", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 1, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_copper_ingot", Quantity: 1}, {ItemID: "mat_iron_ore", Quantity: 3}},
		OutputItemID: "arm_iron_helm", OutputQuantity: 1, XPReward: 55, DurationSec: 1.5,
	},
	"rec_iron_boots": {
		RecipeID: "rec_iron_boots", Name: "Forge Asteria Greaves", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 1, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_copper_ingot", Quantity: 2}, {ItemID: "mat_iron_ore", Quantity: 2}},
		OutputItemID: "arm_iron_boots", OutputQuantity: 1, XPReward: 55, DurationSec: 1.5,
	},
	"rec_frontier_chest": {
		RecipeID: "rec_frontier_chest", Name: "Forge Frontier Brigandine", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 2, RequiredLevel: 2,
		Materials: []MaterialReq{{ItemID: "mat_iron_ore", Quantity: 4}, {ItemID: "mat_silver_ore", Quantity: 2}},
		OutputItemID: "arm_frontier_chest", OutputQuantity: 1, XPReward: 85, DurationSec: 2.0,
	},
	"rec_enhance_stone": {
		RecipeID: "rec_enhance_stone", Name: "Refine Enhancement Stone", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 2, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_silver_ore", Quantity: 2}, {ItemID: "mat_magical_herb", Quantity: 1}},
		OutputItemID: "mat_enhance_stone", OutputQuantity: 1, XPReward: 75, DurationSec: 1.5,
	},
	"rec_dawn_greatsword": {
		RecipeID: "rec_dawn_greatsword", Name: "Forge Dawnbreaker Greatsword", ProfessionID: "blacksmithing", StationID: "blacksmith",
		RequiredRank: 3, RequiredLevel: 3,
		Materials: []MaterialReq{{ItemID: "mat_silver_ore", Quantity: 4}, {ItemID: "mat_gold_ore", Quantity: 2}, {ItemID: "mat_enhance_stone", Quantity: 1}},
		OutputItemID: "wpn_dawn_greatsword", OutputQuantity: 1, XPReward: 140, DurationSec: 2.5,
	},
	"rec_health_potion": {
		RecipeID: "rec_health_potion", Name: "Brew Health Potion", ProfessionID: "alchemy", StationID: "alchemy",
		RequiredRank: 0, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_healing_herb", Quantity: 2}},
		OutputItemID: "potion_health_minor", OutputQuantity: 1, XPReward: 25, DurationSec: 1.0,
	},
	"rec_mana_potion": {
		RecipeID: "rec_mana_potion", Name: "Brew Mana Potion", ProfessionID: "alchemy", StationID: "alchemy",
		RequiredRank: 0, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_healing_herb", Quantity: 1}, {ItemID: "mat_magical_herb", Quantity: 1}},
		OutputItemID: "potion_mana_minor", OutputQuantity: 1, XPReward: 30, DurationSec: 1.0,
	},
	"rec_recovery_potion": {
		RecipeID: "rec_recovery_potion", Name: "Brew Recovery Potion", ProfessionID: "alchemy", StationID: "alchemy",
		RequiredRank: 1, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_healing_herb", Quantity: 2}, {ItemID: "mat_medicinal_plant", Quantity: 2}},
		OutputItemID: "potion_recovery_basic", OutputQuantity: 1, XPReward: 50, DurationSec: 1.5,
	},
	"rec_lucky_charm": {
		RecipeID: "rec_lucky_charm", Name: "Transmute Lucky Charm", ProfessionID: "alchemy", StationID: "alchemy",
		RequiredRank: 3, RequiredLevel: 1,
		Materials: []MaterialReq{{ItemID: "mat_gold_ore", Quantity: 1}, {ItemID: "mat_magical_herb", Quantity: 3}},
		OutputItemID: "mat_lucky_charm", OutputQuantity: 1, XPReward: 120, DurationSec: 2.0,
	},
}

func ComputeRankFromXP(xp int) int {
	rank := 0
	for _, r := range Ranks {
		if xp >= r.RequiredXP {
			rank = r.Index
		}
	}
	return rank
}

func Distance2D(x1, z1, x2, z2 float64) float64 {
	dx := x1 - x2
	dz := z1 - z2
	return math.Sqrt(dx*dx + dz*dz)
}
