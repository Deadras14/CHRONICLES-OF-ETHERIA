class_name F2PPolicy
extends RefCounted
## Centralized Free-to-Play & Strict No-Pay-to-Win Policy (Client Reference).
## Core gameplay is 100% free; optional developer support & cosmetics never grant
## combat stats, XP boosts, drop boosts, stat/skill points, or mount speed advantages.

const CORE_FREE_TO_PLAY: bool = true
const NO_PAY_TO_WIN: bool = true

const ALLOWED_COSMETIC_SLOTS: Array[String] = [
	"outfit", "weapon_skin", "armor_skin", "aura", "wings",
	"mount", "pet", "emote", "hair", "wardrobe_slot", "supporter_title",
]

const SUPPORTER_TIERS: Array[String] = [
	"sup_bronze", "sup_silver", "sup_gold", "sup_founder",
]


static func validate_no_p2w_product(prod: Dictionary) -> bool:
	var slot := str(prod.get("slot", "")).to_lower().strip_edges()
	if not (slot in ALLOWED_COSMETIC_SLOTS):
		return false
	if prod.has("stats") and prod["stats"] is Dictionary and not (prod["stats"] as Dictionary).is_empty():
		return false
	if float(prod.get("xp_boost", 0.0)) > 0.0 or float(prod.get("drop_boost", 0.0)) > 0.0:
		return false
	if float(prod.get("speed_bonus", 0.0)) > 0.0:
		return false
	return true
