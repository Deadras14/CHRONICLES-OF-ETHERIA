package expansion

import (
	"crypto/rand"
	"math/big"
)

const (
	HatchRateRare      = 75
	HatchRateEpic      = 23
	HatchRateLegendary = 2
	MaxPetLevel        = 50
)

type PetSpeciesDef struct {
	SpeciesID   string  `json:"species_id"`
	Name        string  `json:"name"`
	Rarity      string  `json:"rarity"` // rare, epic, legendary, gm_legendary
	Role        string  `json:"role"`   // attack, heal, mana, buff, gather, gold
	SkillName   string  `json:"skill_name"`
	SkillDesc   string  `json:"skill_desc"`
	CooldownSec float64 `json:"cooldown_sec"`
	BasePower   int     `json:"base_power"`
	AssetPath   string  `json:"asset_path"`
	Hatchable   bool    `json:"hatchable"`
}

// PetCatalog uses ONLY verified FBX models present in extracted_assets/.
var PetCatalog = map[string]PetSpeciesDef{
	"pet_ember_slime": {
		SpeciesID: "pet_ember_slime", Name: "Ember Slime", Rarity: "rare", Role: "attack",
		SkillName: "Flame Bounce", SkillDesc: "Deals fire splash damage to a nearby monster.", CooldownSec: 8.0, BasePower: 18,
		AssetPath: "res://extracted_assets/FBX/Slime.fbx", Hatchable: true,
	},
	"pet_meadow_toad": {
		SpeciesID: "pet_meadow_toad", Name: "Dewdrop Toad", Rarity: "rare", Role: "heal",
		SkillName: "Dew Restoration", SkillDesc: "Restores 8% of owner's max HP.", CooldownSec: 14.0, BasePower: 25,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx", Hatchable: true,
	},
	"pet_coin_rat": {
		SpeciesID: "pet_coin_rat", Name: "Lucky Whisker", Rarity: "rare", Role: "gold",
		SkillName: "Treasure Sniff", SkillDesc: "Collects eligible nearby gold drops automatically.", CooldownSec: 6.0, BasePower: 12,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx", Hatchable: true,
	},
	"pet_moonlight_bat": {
		SpeciesID: "pet_moonlight_bat", Name: "Moonlight Sprite", Rarity: "epic", Role: "mana",
		SkillName: "Lunar Restoration", SkillDesc: "Restores 12% of owner's max MP.", CooldownSec: 12.0, BasePower: 30,
		AssetPath: "res://extracted_assets/FBX/Bat.fbx", Hatchable: true,
	},
	"pet_verdant_wisp": {
		SpeciesID: "pet_verdant_wisp", Name: "Verdant Wisp", Rarity: "epic", Role: "gather",
		SkillName: "Nature's Renewal", SkillDesc: "Collects eligible drops and grants brief regen.", CooldownSec: 10.0, BasePower: 28,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Wasp.fbx", Hatchable: true,
	},
	"pet_shadow_spider": {
		SpeciesID: "pet_shadow_spider", Name: "Shadow Weaver", Rarity: "epic", Role: "buff",
		SkillName: "Guardian Pulse", SkillDesc: "Grants +10% defense & evasion for 8s.", CooldownSec: 16.0, BasePower: 32,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx", Hatchable: true,
	},
	"pet_aether_drake": {
		SpeciesID: "pet_aether_drake", Name: "Aether Drake", Rarity: "legendary", Role: "attack",
		SkillName: "Astral Breath", SkillDesc: "Unleashes an astral cone blast and empowers owner.", CooldownSec: 12.0, BasePower: 55,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", Hatchable: true,
	},
	"pet_gm_sovereign_dragon": {
		SpeciesID: "pet_gm_sovereign_dragon", Name: "Sovereign Aether Wyrm", Rarity: "gm_legendary", Role: "buff",
		SkillName: "Sovereign Command", SkillDesc: "Designated GM testing companion with full restorative & diagnostic aura.", CooldownSec: 8.0, BasePower: 120,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", Hatchable: false,
	},
}

func RollHatchRarity() string {
	n, err := rand.Int(rand.Reader, big.NewInt(100))
	if err != nil {
		return "rare"
	}
	roll := int(n.Int64()) // 0..99
	if roll < HatchRateLegendary {
		return "legendary"
	}
	if roll < HatchRateLegendary+HatchRateEpic {
		return "epic"
	}
	return "rare"
}

func PickSpeciesForRarity(rarity string) PetSpeciesDef {
	pool := []PetSpeciesDef{}
	for _, p := range PetCatalog {
		if p.Hatchable && p.Rarity == rarity {
			pool = append(pool, p)
		}
	}
	if len(pool) == 0 {
		return PetCatalog["pet_ember_slime"]
	}
	n, err := rand.Int(rand.Reader, big.NewInt(int64(len(pool))))
	if err != nil {
		return pool[0]
	}
	return pool[int(n.Int64())]
}

func PetXPForNextLevel(level int) int {
	if level >= MaxPetLevel {
		return 0
	}
	return 100 + level*50
}

func ApplyPetXP(level, xp, gain int) (int, int) {
	if level >= MaxPetLevel || gain <= 0 {
		return level, 0
	}
	xp += gain
	for level < MaxPetLevel {
		req := PetXPForNextLevel(level)
		if xp < req {
			break
		}
		xp -= req
		level++
	}
	if level >= MaxPetLevel {
		xp = 0
	}
	return level, xp
}
