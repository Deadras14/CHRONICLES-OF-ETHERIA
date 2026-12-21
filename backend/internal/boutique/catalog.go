package boutique

type GemPackage struct {
	PackageID string `json:"package_id"`
	Name      string `json:"name"`
	Currency  string `json:"currency"`
	PricePHP  int    `json:"price_php"`
	Gems      int64  `json:"gems"`
}

type CosmeticProduct struct {
	ProductID   string   `json:"product_id"`
	Name        string   `json:"name"`
	Description string   `json:"description"`
	Category    string   `json:"category"`
	Rarity      string   `json:"rarity"`
	Slot        string   `json:"slot"`
	AssetRef    string   `json:"asset_ref"`
	Currency    string   `json:"currency"` // ether_gems, etherian_marks, ether_coins
	Price       int64    `json:"price"`
	Classes     []string `json:"classes"` // empty or ["all"] = all classes
	Available   bool     `json:"available"`
	Featured    bool     `json:"featured"`
}

type SeasonTier struct {
	Level         int    `json:"level"`
	XPRequired    int    `json:"xp_required"`
	FreeReward    string `json:"free_reward"`
	PremiumReward string `json:"premium_reward"`
}

var GemPackages = map[string]GemPackage{
	"pkg_starter":    {PackageID: "pkg_starter", Name: "Starter Pouch", Currency: "PHP", PricePHP: 49, Gems: 60},
	"pkg_adventurer": {PackageID: "pkg_adventurer", Name: "Adventurer Satchel", Currency: "PHP", PricePHP: 99, Gems: 130},
	"pkg_heroic":     {PackageID: "pkg_heroic", Name: "Heroic Coffer", Currency: "PHP", PricePHP: 249, Gems: 350},
	"pkg_legendary":  {PackageID: "pkg_legendary", Name: "Legendary Chest", Currency: "PHP", PricePHP: 499, Gems: 750},
	"pkg_royal":      {PackageID: "pkg_royal", Name: "Royal Treasury", Currency: "PHP", PricePHP: 999, Gems: 1600},
}

var ProductCatalog = map[string]CosmeticProduct{
	"cos_outfit_starlight": {
		ProductID: "cos_outfit_starlight", Name: "Starlight Vanguard Regalia",
		Description: "Midnight-navy ceremonial armor trimmed in antique gold. Purely cosmetic.",
		Category: "Outfits", Slot: "outfit", AssetRef: "tint_starlight_gold",
		Currency: "ether_gems", Price: 280, Classes: []string{"all"}, Available: true, Featured: true,
	},
	"cos_outfit_astral_mage": {
		ProductID: "cos_outfit_astral_mage", Name: "Astral Archmage Vestments",
		Description: "Sapphire-woven arcane robes for Mages & Clerics. Purely cosmetic.",
		Category: "Outfits", Slot: "outfit", AssetRef: "tint_astral_sapphire",
		Currency: "ether_gems", Price: 260, Classes: []string{"mage", "cleric"}, Available: true, Featured: true,
	},
	"cos_wpn_dawn_skin": {
		ProductID: "cos_wpn_dawn_skin", Name: "Dawnforged Weapon Illusion",
		Description: "Bathes your equipped weapon in warm golden starlight. Zero stat bonus.",
		Category: "Weapon Skins", Slot: "weapon_skin", AssetRef: "vfx_dawn_glow",
		Currency: "ether_gems", Price: 180, Classes: []string{"all"}, Available: true, Featured: true,
	},
	"cos_aura_sapphire": {
		ProductID: "cos_aura_sapphire", Name: "Sapphire Veil Aura",
		Description: "Subtle floating sapphire motes around your character.",
		Category: "Wings and Auras", Slot: "aura", AssetRef: "aura_sapphire",
		Currency: "ether_gems", Price: 220, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_wings_seraph": {
		ProductID: "cos_wings_seraph", Name: "Echoes of Dawn Wings",
		Description: "Translucent golden spirit wings earned with Etherian Marks or Gems.",
		Category: "Wings and Auras", Rarity: "Epic", Slot: "wings", AssetRef: "wings_dawn",
		Currency: "etherian_marks", Price: 50, Classes: []string{"all"}, Available: true, Featured: true,
	},
	"cosmetic_devil_wings": {
		ProductID: "cosmetic_devil_wings", Name: "Devil Wings",
		Description: "Crimson abyssal wings forged in the Outer Veil. Permanent cosmetic unlock with zero stat bonuses.",
		Category: "Cosmetic Wings", Rarity: "Legendary", Slot: "wings",
		AssetRef: "res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb",
		Currency: "ether_gems", Price: 450, Classes: []string{"all"}, Available: true, Featured: true,
	},
	"cos_mount_frost_steed": {
		ProductID: "cos_mount_frost_steed", Name: "Asteria Crest Steed Skin",
		Description: "Ceremonial mount appearance for open-world travel.",
		Category: "Mounts", Slot: "mount", AssetRef: "mount_asteria",
		Currency: "ether_gems", Price: 320, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_pet_wisp": {
		ProductID: "cos_pet_wisp", Name: "Ethereal Wisp Companion",
		Description: "A friendly miniature Core wisp that floats beside you.",
		Category: "Pets", Slot: "pet", AssetRef: "pet_wisp",
		Currency: "ether_gems", Price: 150, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_emote_salute": {
		ProductID: "cos_emote_salute", Name: "Guardian's Salute Emote",
		Description: "Perform the ancient salute of the Five Guardians.",
		Category: "Emotes", Slot: "emote", AssetRef: "emote_salute",
		Currency: "ether_coins", Price: 120, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_hair_silver_crown": {
		ProductID: "cos_hair_silver_crown", Name: "Silver-Crest Appearance Style",
		Description: "Distinctive silver-ivory hair & hood trim.",
		Category: "Hairstyles and Appearance", Slot: "hair", AssetRef: "hair_silver",
		Currency: "ether_gems", Price: 90, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_wardrobe_slot": {
		ProductID: "cos_wardrobe_slot", Name: "Extra Wardrobe Preset Slot",
		Description: "Unlocks an additional saved appearance preset.",
		Category: "Wardrobe", Slot: "wardrobe_slot", AssetRef: "preset_extra",
		Currency: "ether_gems", Price: 100, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"cos_bundle_echoes": {
		ProductID: "cos_bundle_echoes", Name: "Echoes Pioneer Bundle",
		Description: "Includes Starlight Regalia + Dawnforged Weapon Illusion. Purely cosmetic.",
		Category: "Bundles", Slot: "outfit", AssetRef: "bundle_echoes",
		Currency: "ether_gems", Price: 400, Classes: []string{"all"}, Available: true, Featured: true,
	},
	// Optional Developer Support Packages (100% voluntary, cosmetic title/aura recognition only, zero gameplay power)
	"sup_bronze": {
		ProductID: "sup_bronze", Name: "Bronze Supporter",
		Description: "Voluntary developer support tier. Grants the cosmetic 'Bronze Patron' title & badge. Zero gameplay advantage.",
		Category: "Support the Developer", Rarity: "Uncommon", Slot: "supporter_title", AssetRef: "title_bronze_supporter",
		Currency: "ether_gems", Price: 60, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"sup_silver": {
		ProductID: "sup_silver", Name: "Silver Supporter",
		Description: "Voluntary developer support tier. Grants the cosmetic 'Silver Patron' title & subtle silver aura. Zero gameplay advantage.",
		Category: "Support the Developer", Rarity: "Rare", Slot: "supporter_title", AssetRef: "title_silver_supporter",
		Currency: "ether_gems", Price: 130, Classes: []string{"all"}, Available: true, Featured: false,
	},
	"sup_gold": {
		ProductID: "sup_gold", Name: "Gold Supporter",
		Description: "Voluntary developer support tier. Grants the cosmetic 'Gold Patron' title & golden starlight aura. Zero gameplay advantage.",
		Category: "Support the Developer", Rarity: "Epic", Slot: "supporter_title", AssetRef: "title_gold_supporter",
		Currency: "ether_gems", Price: 350, Classes: []string{"all"}, Available: true, Featured: true,
	},
	"sup_founder": {
		ProductID: "sup_founder", Name: "Founder Supporter",
		Description: "Voluntary developer support tier. Grants the cosmetic 'Founder of Etheria' title, recognition crest & cosmetic aura. Zero gameplay advantage.",
		Category: "Support the Developer", Rarity: "Legendary", Slot: "supporter_title", AssetRef: "title_founder_supporter",
		Currency: "ether_gems", Price: 750, Classes: []string{"all"}, Available: true, Featured: true,
	},
}

var Season1Tiers = []SeasonTier{
	{Level: 1, XPRequired: 0, FreeReward: "100 Ether Coins", PremiumReward: "Sapphire Veil Aura"},
	{Level: 2, XPRequired: 300, FreeReward: "Guardian's Salute Emote", PremiumReward: "Dawnforged Weapon Illusion"},
	{Level: 3, XPRequired: 700, FreeReward: "25 Etherian Marks", PremiumReward: "Ethereal Wisp Companion"},
	{Level: 4, XPRequired: 1200, FreeReward: "250 Ether Coins", PremiumReward: "Starlight Vanguard Regalia"},
}

func IsClassCompatible(p CosmeticProduct, classID string) bool {
	if len(p.Classes) == 0 {
		return true
	}
	for _, c := range p.Classes {
		if c == "all" || c == classID {
			return true
		}
	}
	return false
}
