package expansion

type DailyRewardDef struct {
	Day       int    `json:"day"`
	Milestone bool   `json:"milestone"`
	Label     string `json:"label"`
	Gold      int    `json:"gold"`
	Eggs      int    `json:"eggs"`
	Catalysts int    `json:"catalysts"`
	Treats    int    `json:"treats"`
}

type GameplayShopItem struct {
	ItemID      string `json:"item_id"`
	Name        string `json:"name"`
	Category    string `json:"category"` // potion, pet_material, crafting, starter_gear
	Description string `json:"description"`
	GoldCost    int    `json:"gold_cost"`
	GrantKind   string `json:"grant_kind"` // pet_egg, pet_catalyst, pet_treat, item
	GrantAmount int    `json:"grant_amount"`
}

type WeeklyObjectiveDef struct {
	ID         string `json:"id"`
	Title      string `json:"title"`
	Target     int    `json:"target"`
	GoldReward int    `json:"gold_reward"`
	Treats     int    `json:"treats"`
}

type AchievementDef struct {
	ID       string `json:"id"`
	Category string `json:"category"`
	Title    string `json:"title"`
	Desc     string `json:"desc"`
}

func BuildDailySchedule() []DailyRewardDef {
	out := make([]DailyRewardDef, 0, 28)
	for d := 1; d <= 28; d++ {
		r := DailyRewardDef{Day: d, Gold: 100 + d*15, Treats: 1}
		switch d {
		case 7:
			r.Milestone = true
			r.Label = "Day 7 Milestone: 500 Gold + 1 Pet Egg + 1 Catalyst"
			r.Gold = 500
			r.Eggs = 1
			r.Catalysts = 1
			r.Treats = 3
		case 14:
			r.Milestone = true
			r.Label = "Day 14 Milestone: 800 Gold + 2 Catalysts + 5 Pet Treats"
			r.Gold = 800
			r.Catalysts = 2
			r.Treats = 5
		case 21:
			r.Milestone = true
			r.Label = "Day 21 Milestone: 1200 Gold + 2 Pet Eggs + 2 Catalysts"
			r.Gold = 1200
			r.Eggs = 2
			r.Catalysts = 2
			r.Treats = 5
		case 28:
			r.Milestone = true
			r.Label = "Day 28 Grand Milestone: 2000 Gold + 3 Pet Eggs + 3 Catalysts + 10 Treats"
			r.Gold = 2000
			r.Eggs = 3
			r.Catalysts = 3
			r.Treats = 10
		default:
			r.Label = "Daily Supply: Gold & Pet Treat"
		}
		out = append(out, r)
	}
	return out
}

// GameplayShopCatalog contains ONLY earned-gold progression/utility items (zero real-money P2W).
var GameplayShopCatalog = []GameplayShopItem{
	{ItemID: "shop_hp_potion", Name: "Minor Health Potion", Category: "potion", Description: "Restores 120 HP during combat.", GoldCost: 35, GrantKind: "item", GrantAmount: 1},
	{ItemID: "shop_mp_potion", Name: "Aether Mana Tonic", Category: "potion", Description: "Restores 80 MP during combat.", GoldCost: 40, GrantKind: "item", GrantAmount: 1},
	{ItemID: "shop_pet_treat", Name: "Companion XP Treat", Category: "pet_material", Description: "Grants +150 XP to your active pet (Lv 1-50).", GoldCost: 75, GrantKind: "pet_treat", GrantAmount: 1},
	{ItemID: "shop_hatch_catalyst", Name: "Aether Hatch Catalyst", Category: "pet_material", Description: "Used with a monster-dropped Pet Egg to hatch a companion.", GoldCost: 180, GrantKind: "pet_catalyst", GrantAmount: 1},
	{ItemID: "shop_iron_ore", Name: "Refined Iron Ore", Category: "crafting", Description: "Blacksmithing & enhancement material.", GoldCost: 60, GrantKind: "item", GrantAmount: 2},
	{ItemID: "shop_sunleaf", Name: "Sunleaf Bundle", Category: "crafting", Description: "Alchemy herb for crafting elixirs.", GoldCost: 55, GrantKind: "item", GrantAmount: 2},
}

var WeeklyObjectives = []WeeklyObjectiveDef{
	{ID: "wk_monsters", Title: "Defeat 25 Frontier or Catacomb Monsters", Target: 25, GoldReward: 350, Treats: 3},
	{ID: "wk_dungeon", Title: "Complete The Forgotten Catacombs (Party or Solo)", Target: 1, GoldReward: 500, Treats: 5},
	{ID: "wk_quests", Title: "Complete 5 Quests across Etheria", Target: 5, GoldReward: 400, Treats: 3},
	{ID: "wk_gather", Title: "Gather 10 Ore or Herb Nodes", Target: 10, GoldReward: 300, Treats: 2},
}

var AchievementsCatalog = []AchievementDef{
	{ID: "ach_job_2", Category: "Class", Title: "Second Calling", Desc: "Advance to Job Stage 2."},
	{ID: "ach_job_4", Category: "Class", Title: "Sovereign Mastery", Desc: "Reach Job Stage 4 (Lv 70+)."},
	{ID: "ach_first_pet", Category: "Pets", Title: "First Companion", Desc: "Hatch your first Pet Egg."},
	{ID: "ach_legendary_pet", Category: "Pets", Title: "Mythic Bond", Desc: "Obtain a Legendary Pet Companion."},
	{ID: "ach_catacombs_clear", Category: "Dungeon", Title: "Catacombs Conqueror", Desc: "Defeat the Forgotten Catacombs boss with teamwork."},
	{ID: "ach_daily_7", Category: "Exploration", Title: "Steady Adventurer", Desc: "Claim the Day 7 Login Milestone."},
}
