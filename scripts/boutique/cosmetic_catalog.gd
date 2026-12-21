class_name CosmeticCatalog
extends RefCounted
## Client-side mirror of the backend Etherian Boutique cosmetic catalog,
## PHP Gem packages, and Season 1 Reward Pass tiers. Zero combat stats.

const CATEGORIES: Array[String] = [
	"Featured", "Support the Developer", "Cosmetic Wings", "Outfits", "Weapon Skins", "Mounts", "Pets",
	"Wings and Auras", "Emotes", "Hairstyles and Appearance", "Wardrobe", "Bundles",
]

const GEM_PACKAGES: Array[Dictionary] = [
	{"package_id": "pkg_starter", "name": "Starter Pouch", "price_php": 49, "gems": 60},
	{"package_id": "pkg_adventurer", "name": "Adventurer Satchel", "price_php": 99, "gems": 130},
	{"package_id": "pkg_heroic", "name": "Heroic Coffer", "price_php": 249, "gems": 350},
	{"package_id": "pkg_legendary", "name": "Legendary Chest", "price_php": 499, "gems": 750},
	{"package_id": "pkg_royal", "name": "Royal Treasury", "price_php": 999, "gems": 1600},
]

const PRODUCTS: Array[Dictionary] = [
	{"product_id": "cos_outfit_starlight", "name": "Starlight Vanguard Regalia", "description": "Midnight-navy ceremonial armor trimmed in antique gold. Purely cosmetic.", "category": "Outfits", "slot": "outfit", "currency": "ether_gems", "price": 280, "classes": ["all"], "featured": true, "tint": Color(0.22, 0.28, 0.48)},
	{"product_id": "cos_outfit_astral_mage", "name": "Astral Archmage Vestments", "description": "Sapphire-woven arcane robes for Mages & Clerics. Purely cosmetic.", "category": "Outfits", "slot": "outfit", "currency": "ether_gems", "price": 260, "classes": ["mage", "cleric"], "featured": true, "tint": Color(0.32, 0.55, 0.95)},
	{"product_id": "cos_wpn_dawn_skin", "name": "Dawnforged Weapon Illusion", "description": "Bathes your equipped weapon in warm golden starlight. Zero stat bonus.", "category": "Weapon Skins", "slot": "weapon_skin", "currency": "ether_gems", "price": 180, "classes": ["all"], "featured": true, "tint": Color(0.98, 0.82, 0.35)},
	{"product_id": "cos_aura_sapphire", "name": "Sapphire Veil Aura", "description": "Subtle floating sapphire motes around your character.", "category": "Wings and Auras", "slot": "aura", "currency": "ether_gems", "price": 220, "classes": ["all"], "featured": false, "tint": Color(0.38, 0.72, 1.0)},
	{"product_id": "cos_wings_seraph", "name": "Echoes of Dawn Wings", "description": "Translucent golden spirit wings earned with Etherian Marks.", "category": "Wings and Auras", "rarity": "Epic", "slot": "wings", "currency": "etherian_marks", "price": 50, "classes": ["all"], "featured": true, "tint": Color(1.0, 0.88, 0.42)},
	{"product_id": "cosmetic_devil_wings", "name": "Devil Wings", "description": "Crimson abyssal wings forged in the Outer Veil. Permanent cosmetic unlock with zero stat bonuses.", "category": "Cosmetic Wings", "rarity": "Legendary", "slot": "wings", "asset_ref": "res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb", "currency": "ether_gems", "price": 450, "classes": ["all"], "featured": true, "tint": Color(0.92, 0.18, 0.24)},
	{"product_id": "cos_mount_frost_steed", "name": "Asteria Crest Steed Skin", "description": "Ceremonial mount appearance for open-world travel.", "category": "Mounts", "slot": "mount", "currency": "ether_gems", "price": 320, "classes": ["all"], "featured": false, "tint": Color(0.75, 0.85, 0.98)},
	{"product_id": "cos_pet_wisp", "name": "Ethereal Wisp Companion", "description": "A friendly miniature Core wisp that floats beside you.", "category": "Pets", "slot": "pet", "currency": "ether_gems", "price": 150, "classes": ["all"], "featured": false, "tint": Color(0.55, 0.88, 1.0)},
	{"product_id": "cos_emote_salute", "name": "Guardian's Salute Emote", "description": "Perform the ancient salute of the Five Guardians.", "category": "Emotes", "slot": "emote", "currency": "ether_coins", "price": 120, "classes": ["all"], "featured": false, "tint": Color(0.92, 0.77, 0.49)},
	{"product_id": "cos_hair_silver_crown", "name": "Silver-Crest Appearance Style", "description": "Distinctive silver-ivory hair & hood trim.", "category": "Hairstyles and Appearance", "slot": "hair", "currency": "ether_gems", "price": 90, "classes": ["all"], "featured": false, "tint": Color(0.88, 0.90, 0.96)},
	{"product_id": "cos_wardrobe_slot", "name": "Extra Wardrobe Preset Slot", "description": "Unlocks an additional saved appearance preset.", "category": "Wardrobe", "slot": "wardrobe_slot", "currency": "ether_gems", "price": 100, "classes": ["all"], "featured": false, "tint": Color(0.70, 0.60, 0.92)},
	{"product_id": "cos_bundle_echoes", "name": "Echoes Pioneer Bundle", "description": "Includes Starlight Regalia + Dawnforged Weapon Illusion. Purely cosmetic.", "category": "Bundles", "slot": "outfit", "currency": "ether_gems", "price": 400, "classes": ["all"], "featured": true, "tint": Color(0.95, 0.80, 0.40)},
	{"product_id": "sup_bronze", "name": "Bronze Supporter", "description": "Voluntary developer support. Grants cosmetic 'Bronze Patron' title & badge. Zero combat advantage.", "category": "Support the Developer", "rarity": "Uncommon", "slot": "supporter_title", "currency": "ether_gems", "price": 60, "classes": ["all"], "featured": false, "tint": Color(0.80, 0.56, 0.34)},
	{"product_id": "sup_silver", "name": "Silver Supporter", "description": "Voluntary developer support. Grants cosmetic 'Silver Patron' title & subtle silver aura. Zero combat advantage.", "category": "Support the Developer", "rarity": "Rare", "slot": "supporter_title", "currency": "ether_gems", "price": 130, "classes": ["all"], "featured": false, "tint": Color(0.82, 0.86, 0.94)},
	{"product_id": "sup_gold", "name": "Gold Supporter", "description": "Voluntary developer support. Grants cosmetic 'Gold Patron' title & golden starlight aura. Zero combat advantage.", "category": "Support the Developer", "rarity": "Epic", "slot": "supporter_title", "currency": "ether_gems", "price": 350, "classes": ["all"], "featured": true, "tint": Color(0.98, 0.82, 0.32)},
	{"product_id": "sup_founder", "name": "Founder Supporter", "description": "Voluntary developer support. Grants cosmetic 'Founder of Etheria' title, crest & aura. Zero combat advantage.", "category": "Support the Developer", "rarity": "Legendary", "slot": "supporter_title", "currency": "ether_gems", "price": 750, "classes": ["all"], "featured": true, "tint": Color(0.95, 0.76, 1.0)},
]

const SEASON_TIERS: Array[Dictionary] = [
	{"level": 1, "xp_required": 0, "free": "100 Ether Coins", "premium": "Sapphire Veil Aura"},
	{"level": 2, "xp_required": 300, "free": "Guardian's Salute Emote", "premium": "Dawnforged Weapon Illusion"},
	{"level": 3, "xp_required": 700, "free": "25 Etherian Marks", "premium": "Ethereal Wisp Companion"},
	{"level": 4, "xp_required": 1200, "free": "250 Ether Coins", "premium": "Starlight Vanguard Regalia"},
]


static func get_product(product_id: String) -> Dictionary:
	for p in PRODUCTS:
		if str(p["product_id"]) == product_id:
			return p
	return {}


static func is_class_compatible(prod: Dictionary, class_id: String) -> bool:
	var cls_list: Array = prod.get("classes", ["all"])
	return cls_list.is_empty() or cls_list.has("all") or cls_list.has(class_id.to_lower())
