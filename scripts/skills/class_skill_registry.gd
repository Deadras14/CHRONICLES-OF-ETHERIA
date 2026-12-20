class_name ClassSkillRegistry
extends RefCounted

## Central registry of practice & showcase skills for all five playable classes.

const ICON_SWORD := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/sword.png"
const ICON_SHIELD := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/shield.png"
const ICON_FIRE := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/fire.png"
const ICON_FROST := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/frost.png"
const ICON_GEM := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/gem.png"
const ICON_HELMET := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/helmet.png"
const ICON_POTION := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/potion_red.png"
const ICON_RING := "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/ring.png"

static var _cache: Dictionary = {}


static func get_skills_for_class(class_id: String) -> Array[SkillData]:
	var cid := class_id.to_lower()
	if _cache.has(cid):
		return _cache[cid]

	var defs := _get_class_skill_defs(cid)
	var list: Array[SkillData] = []
	for d in defs:
		list.append(SkillData.create_entry(d))
	_cache[cid] = list
	return list


static func get_skill(class_id: String, skill_id: String) -> SkillData:
	for s in get_skills_for_class(class_id):
		if s.skill_id == skill_id:
			return s
	return null


static func _get_class_skill_defs(class_id: String) -> Array[Dictionary]:
	match class_id:
		"warrior":
			return [
				{
					"skill_id": "warrior_basic",
					"class_id": "warrior",
					"skill_name": "Basic Attack",
					"description": "Crisp melee slash against a target in front.",
					"icon_path": ICON_SWORD,
					"cooldown": 0.9,
					"range_dist": 3.0,
					"damage": 22,
					"kind": "melee",
					"animation_name": "1H_Melee_Attack_Chop",
					"accent_color": Color(1.0, 0.42, 0.16),
					"secondary_color": Color(0.95, 0.78, 0.30),
					"sfx_id": "class_warrior",
					"radius": 2.2,
				},
				{
					"skill_id": "warrior_power_strike",
					"class_id": "warrior",
					"skill_name": "Power Strike",
					"description": "Heavy overhead strike with ground shockwave.",
					"icon_path": ICON_FIRE,
					"cooldown": 3.2,
					"range_dist": 3.4,
					"damage": 48,
					"kind": "aoe_melee",
					"animation_name": "2H_Melee_Attack_Chop",
					"accent_color": Color(1.0, 0.28, 0.12),
					"secondary_color": Color(1.0, 0.80, 0.28),
					"sfx_id": "class_warrior",
					"radius": 2.8,
				},
				{
					"skill_id": "warrior_whirlwind",
					"class_id": "warrior",
					"skill_name": "Whirlwind",
					"description": "Spinning blade sweep hitting nearby targets.",
					"icon_path": ICON_HELMET,
					"cooldown": 4.5,
					"range_dist": 3.2,
					"damage": 38,
					"kind": "nova",
					"animation_name": "2H_Melee_Attack_Spin",
					"accent_color": Color(0.98, 0.56, 0.18),
					"secondary_color": Color(1.0, 0.88, 0.42),
					"sfx_id": "class_warrior",
					"radius": 3.5,
				},
				{
					"skill_id": "warrior_shield_guard",
					"class_id": "warrior",
					"skill_name": "Shield Guard",
					"description": "Defensive stance granting a temporary ward.",
					"icon_path": ICON_SHIELD,
					"cooldown": 5.0,
					"buff_duration": 4.0,
					"kind": "buff",
					"animation_name": "Block",
					"accent_color": Color(0.96, 0.78, 0.28),
					"secondary_color": Color(0.35, 0.68, 1.0),
					"sfx_id": "select",
					"radius": 1.6,
				},
			]
		"mage":
			return [
				{
					"skill_id": "mage_bolt",
					"class_id": "mage",
					"skill_name": "Magic Bolt",
					"description": "Fires a sapphire arcane bolt at range.",
					"icon_path": ICON_GEM,
					"cooldown": 0.9,
					"range_dist": 18.0,
					"damage": 24,
					"kind": "projectile",
					"animation_name": "Spellcast_Shoot",
					"accent_color": Color(0.28, 0.74, 1.0),
					"secondary_color": Color(0.62, 0.42, 1.0),
					"sfx_id": "class_mage",
					"speed": 22.0,
					"radius": 0.55,
				},
				{
					"skill_id": "mage_fireball",
					"class_id": "mage",
					"skill_name": "Fireball",
					"description": "Launches a blazing orb that explodes on impact.",
					"icon_path": ICON_FIRE,
					"cooldown": 3.0,
					"range_dist": 18.0,
					"damage": 46,
					"kind": "projectile",
					"animation_name": "Spellcast_Shoot",
					"accent_color": Color(1.0, 0.44, 0.14),
					"secondary_color": Color(1.0, 0.82, 0.28),
					"sfx_id": "class_mage",
					"speed": 17.0,
					"radius": 2.4,
				},
				{
					"skill_id": "mage_arcane_burst",
					"class_id": "mage",
					"skill_name": "Arcane Burst",
					"description": "Detonates violet arcane runes around the target.",
					"icon_path": ICON_RING,
					"cooldown": 4.2,
					"range_dist": 12.0,
					"damage": 42,
					"kind": "target_aoe",
					"animation_name": "Spellcast_Raise",
					"accent_color": Color(0.66, 0.36, 1.0),
					"secondary_color": Color(0.26, 0.88, 1.0),
					"sfx_id": "class_mage",
					"radius": 3.4,
				},
				{
					"skill_id": "mage_frost_nova",
					"class_id": "mage",
					"skill_name": "Frost Nova",
					"description": "Releases a freezing cyan ring around the caster.",
					"icon_path": ICON_FROST,
					"cooldown": 5.0,
					"range_dist": 4.0,
					"damage": 32,
					"kind": "nova",
					"animation_name": "Spellcast_Long",
					"accent_color": Color(0.32, 0.90, 1.0),
					"secondary_color": Color(0.84, 0.97, 1.0),
					"sfx_id": "class_mage",
					"radius": 4.2,
				},
			]
		"archer":
			return [
				{
					"skill_id": "archer_quick_shot",
					"class_id": "archer",
					"skill_name": "Quick Shot",
					"description": "Looses a swift emerald-tipped arrow.",
					"icon_path": ICON_SWORD,
					"cooldown": 0.85,
					"range_dist": 20.0,
					"damage": 22,
					"kind": "projectile",
					"animation_name": "2H_Ranged_Shoot",
					"accent_color": Color(0.25, 0.92, 0.56),
					"secondary_color": Color(0.95, 0.84, 0.35),
					"sfx_id": "class_archer",
					"speed": 28.0,
					"radius": 0.45,
				},
				{
					"skill_id": "archer_piercing_arrow",
					"class_id": "archer",
					"skill_name": "Piercing Arrow",
					"description": "Charged high-velocity shot with golden trail.",
					"icon_path": ICON_FIRE,
					"cooldown": 3.0,
					"range_dist": 22.0,
					"damage": 48,
					"kind": "projectile",
					"animation_name": "2H_Ranged_Aiming",
					"accent_color": Color(0.95, 0.82, 0.28),
					"secondary_color": Color(0.28, 0.94, 0.58),
					"sfx_id": "class_archer",
					"speed": 34.0,
					"radius": 0.65,
				},
				{
					"skill_id": "archer_multi_shot",
					"class_id": "archer",
					"skill_name": "Multi Shot",
					"description": "Fires a three-arrow fan across the range.",
					"icon_path": ICON_GEM,
					"cooldown": 4.0,
					"range_dist": 18.0,
					"damage": 26,
					"kind": "multi_projectile",
					"animation_name": "1H_Ranged_Shoot",
					"accent_color": Color(0.30, 0.94, 0.64),
					"secondary_color": Color(0.98, 0.86, 0.38),
					"sfx_id": "class_archer",
					"speed": 26.0,
					"radius": 0.50,
				},
				{
					"skill_id": "archer_evasive_step",
					"class_id": "archer",
					"skill_name": "Evasive Step",
					"description": "Agile wind-assisted backward leap.",
					"icon_path": ICON_RING,
					"cooldown": 3.5,
					"buff_duration": 2.0,
					"kind": "dash",
					"animation_name": "Dodge_Backward",
					"accent_color": Color(0.42, 0.95, 0.70),
					"secondary_color": Color(0.95, 0.88, 0.45),
					"sfx_id": "class_archer",
					"radius": 1.8,
				},
			]
		"thief":
			return [
				{
					"skill_id": "thief_dagger_strike",
					"class_id": "thief",
					"skill_name": "Dagger Strike",
					"description": "Fast close-quarters twin-blade cut.",
					"icon_path": ICON_SWORD,
					"cooldown": 0.75,
					"range_dist": 2.8,
					"damage": 21,
					"kind": "melee",
					"animation_name": "Dualwield_Melee_Attack_Slice",
					"accent_color": Color(0.68, 0.32, 1.0),
					"secondary_color": Color(0.36, 0.48, 0.98),
					"sfx_id": "class_thief",
					"radius": 2.0,
				},
				{
					"skill_id": "thief_shadow_dash",
					"class_id": "thief",
					"skill_name": "Shadow Dash",
					"description": "Surges forward through a violet shadow burst.",
					"icon_path": ICON_GEM,
					"cooldown": 3.0,
					"range_dist": 5.5,
					"damage": 28,
					"kind": "dash",
					"animation_name": "Dodge_Forward",
					"accent_color": Color(0.58, 0.24, 0.96),
					"secondary_color": Color(0.24, 0.36, 0.92),
					"sfx_id": "class_thief",
					"radius": 2.2,
				},
				{
					"skill_id": "thief_double_slash",
					"class_id": "thief",
					"skill_name": "Double Slash",
					"description": "Twin-dagger flurry dealing heavy burst damage.",
					"icon_path": ICON_FIRE,
					"cooldown": 3.5,
					"range_dist": 3.0,
					"damage": 44,
					"kind": "aoe_melee",
					"animation_name": "Dualwield_Melee_Attack_Chop",
					"accent_color": Color(0.76, 0.34, 1.0),
					"secondary_color": Color(0.95, 0.42, 0.78),
					"sfx_id": "class_thief",
					"radius": 2.4,
				},
				{
					"skill_id": "thief_smoke_veil",
					"class_id": "thief",
					"skill_name": "Smoke Veil",
					"description": "Shrouds the thief in dark stealth mist.",
					"icon_path": ICON_RING,
					"cooldown": 5.0,
					"buff_duration": 4.0,
					"kind": "buff",
					"animation_name": "Cheer",
					"accent_color": Color(0.46, 0.26, 0.85),
					"secondary_color": Color(0.22, 0.28, 0.65),
					"sfx_id": "class_thief",
					"radius": 2.2,
				},
			]
		"cleric":
			return [
				{
					"skill_id": "cleric_heal",
					"class_id": "cleric",
					"skill_name": "Heal",
					"description": "Restores practice health with golden light.",
					"icon_path": ICON_POTION,
					"cooldown": 2.5,
					"heal_amount": 35,
					"kind": "heal",
					"animation_name": "Spellcast_Long",
					"accent_color": Color(1.0, 0.88, 0.38),
					"secondary_color": Color(1.0, 0.98, 0.82),
					"sfx_id": "class_cleric",
					"radius": 2.0,
				},
				{
					"skill_id": "cleric_divine_light",
					"class_id": "cleric",
					"skill_name": "Divine Light",
					"description": "Sends a radiant bolt that smites the target.",
					"icon_path": ICON_FIRE,
					"cooldown": 1.6,
					"range_dist": 16.0,
					"damage": 32,
					"kind": "projectile",
					"animation_name": "Spellcast_Shoot",
					"accent_color": Color(1.0, 0.90, 0.44),
					"secondary_color": Color(1.0, 0.98, 0.85),
					"sfx_id": "class_cleric",
					"speed": 20.0,
					"radius": 1.4,
				},
				{
					"skill_id": "cleric_holy_protection",
					"class_id": "cleric",
					"skill_name": "Holy Protection",
					"description": "Conjures a protective golden sanctuary dome.",
					"icon_path": ICON_SHIELD,
					"cooldown": 5.0,
					"buff_duration": 5.0,
					"kind": "buff",
					"animation_name": "Spellcast_Raise",
					"accent_color": Color(1.0, 0.86, 0.36),
					"secondary_color": Color(0.95, 0.98, 1.0),
					"sfx_id": "class_cleric",
					"radius": 2.2,
				},
				{
					"skill_id": "cleric_blessing",
					"class_id": "cleric",
					"skill_name": "Blessing",
					"description": "Channels an uplifting blessing aura.",
					"icon_path": ICON_RING,
					"cooldown": 5.5,
					"heal_amount": 18,
					"buff_duration": 6.0,
					"kind": "buff",
					"animation_name": "Cheer",
					"accent_color": Color(1.0, 0.92, 0.55),
					"secondary_color": Color(0.45, 0.82, 1.0),
					"sfx_id": "class_cleric",
					"radius": 2.4,
				},
			]
		_:
			return []
