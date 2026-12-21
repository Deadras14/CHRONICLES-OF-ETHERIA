class_name SkillTreeCatalog
extends RefCounted
## Complete 100-Skill Class Progression Catalog (20 skills per class: 5 Basic, 8 First Job, 7 Second Job).
## Preserves all existing SkillController skills while expanding each class to 20 functional active/passive skills.

static var _cache: Dictionary = {}


static func get_tree_for_class(class_id: String) -> Array[SkillData]:
	var cid := class_id.to_lower()
	if _cache.has(cid):
		return _cache[cid]

	var existing := ClassSkillRegistry.get_skills_for_class(cid)
	var by_id: Dictionary = {}
	for s in existing:
		by_id[s.skill_id] = s

	var defs := _get_tree_defs(cid)
	var out: Array[SkillData] = []
	for d in defs:
		var sid := str(d["skill_id"])
		if by_id.has(sid):
			var ex: SkillData = by_id[sid]
			ex.job_tier = str(d.get("job_tier", "basic"))
			ex.prereq_skill_id = str(d.get("prereq_skill_id", ""))
			ex.max_rank = int(d.get("max_rank", 10 if ex.job_tier == "basic" else 5))
			var unique_p := "res://assets/ui/skill_icons/%s/%s.png" % [cid, sid]
			if ex.icon_path.is_empty() and ResourceLoader.exists(unique_p):
				ex.icon_path = unique_p
			out.append(ex)
		else:
			if not d.has("max_rank"):
				d["max_rank"] = 10 if str(d.get("job_tier", "basic")) == "basic" else 5
			var unique_path := "res://assets/ui/skill_icons/%s/%s.png" % [cid, sid]
			if ResourceLoader.exists(unique_path):
				d["icon_path"] = unique_path
			elif d.get("icon_path", "").is_empty():
				d["icon_path"] = _fallback_icon(cid)
			out.append(SkillData.create_entry(d))

	_cache[cid] = out
	return out


static func _fallback_icon(cid: String) -> String:
	match cid:
		"warrior": return "res://assets/ui/skill_icons/warrior/power_strike.png"
		"mage": return "res://assets/ui/skill_icons/mage/magic_bolt.png"
		"archer": return "res://assets/ui/skill_icons/archer/quick_shot.png"
		"thief": return "res://assets/ui/skill_icons/thief/dagger_strike.png"
		"cleric": return "res://assets/ui/skill_icons/cleric/divine_light.png"
	return ""


static func _get_tree_defs(cid: String) -> Array[Dictionary]:
	match cid:
		"warrior":
			return [
				_p("warrior_sword_mastery", "warrior", "Sword Mastery", "basic", "", "attack", 4, "Passive: Increases physical attack power."),
				{"skill_id": "warrior_basic", "job_tier": "basic", "prereq_skill_id": ""},
				{"skill_id": "warrior_power_strike", "job_tier": "basic", "prereq_skill_id": "warrior_basic"},
				{"skill_id": "warrior_shield_guard", "job_tier": "basic", "prereq_skill_id": "warrior_sword_mastery"},
				_p("warrior_iron_will", "warrior", "Iron Will", "basic", "warrior_shield_guard", "defense", 4, "Passive: Increases physical defense."),
				{"skill_id": "warrior_whirlwind", "job_tier": "first", "prereq_skill_id": "warrior_power_strike"},
				_a("warrior_heavy_slash", "warrior", "Heavy Slash", "first", "warrior_power_strike", "melee", 38, 16, 2.8, "Heavy overhead strike.", "1H_Melee_Attack_Chop", Color(1.0, 0.45, 0.18)),
				_a("warrior_shield_bash", "warrior", "Shield Bash", "first", "warrior_shield_guard", "melee", 26, 14, 3.0, "Concussive shield blow.", "1H_Melee_Attack_Chop", Color(1.0, 0.72, 0.25)),
				_a("warrior_charge", "warrior", "Vanguard Charge", "first", "warrior_heavy_slash", "dash", 24, 15, 5.5, "Dash forward into melee range.", "Running_A", Color(1.0, 0.60, 0.20)),
				_b("warrior_battle_cry", "warrior", "Battle Cry", "first", "warrior_iron_will", 18, 10.0, 8.0, "Inspires nearby allies with courage.", Color(1.0, 0.78, 0.24)),
				_a("warrior_armor_break", "warrior", "Armor Break", "first", "warrior_heavy_slash", "melee", 34, 18, 3.2, "Shatters enemy guard.", "1H_Melee_Attack_Chop", Color(0.95, 0.35, 0.22)),
				_a("warrior_cleave", "warrior", "Crimson Cleave", "first", "warrior_whirlwind", "aoe_melee", 42, 20, 3.6, "Wide frontal sweeping arc.", "2H_Melee_Attack_Spin", Color(0.95, 0.28, 0.22)),
				_p("warrior_weapon_mastery", "warrior", "Weapon Mastery", "first", "warrior_sword_mastery", "crit_rate", 2, "Passive: Increases critical strike rate."),
				_a("warrior_earth_shatter", "warrior", "Earth Shatter", "second", "warrior_cleave", "nova", 65, 28, 6.0, "Slams the ground to shockwave foes.", "2H_Melee_Attack_Spin", Color(1.0, 0.50, 0.15)),
				_a("warrior_blade_storm", "warrior", "Blade Storm", "second", "warrior_whirlwind", "nova", 72, 32, 6.5, "Relentless spinning tempest.", "2H_Melee_Attack_Spin", Color(1.0, 0.30, 0.20)),
				_b("warrior_guardians_resolve", "warrior", "Guardian's Resolve", "second", "warrior_shield_bash", 24, 12.0, 6.0, "Fortifies armor against heavy strikes.", Color(1.0, 0.85, 0.35)),
				_b("warrior_lionheart", "warrior", "Lionheart", "second", "warrior_battle_cry", 26, 15.0, 10.0, "Unleashes inner warlord fury.", Color(1.0, 0.65, 0.20)),
				_a("warrior_meteor_slash", "warrior", "Meteor Slash", "second", "warrior_earth_shatter", "aoe_melee", 85, 35, 7.5, "Blazing downward cleave.", "1H_Melee_Attack_Chop", Color(1.0, 0.42, 0.12)),
				_p("warrior_unbreakable", "warrior", "Unbreakable Fortress", "second", "warrior_guardians_resolve", "hp", 25, "Passive: Increases maximum HP."),
				_a("warrior_judgment", "warrior", "Warlord's Judgment", "second", "warrior_meteor_slash", "nova", 110, 45, 10.0, "Signature Warrior ultimate shockwave.", "2H_Melee_Attack_Spin", Color(1.0, 0.78, 0.20)),
			]
		"mage":
			return [
				_p("mage_staff_mastery", "mage", "Staff Mastery", "basic", "", "magic_attack", 4, "Passive: Increases magic attack."),
				{"skill_id": "mage_bolt", "job_tier": "basic", "prereq_skill_id": ""},
				{"skill_id": "mage_fireball", "job_tier": "basic", "prereq_skill_id": "mage_bolt"},
				_b("mage_arcane_shield", "mage", "Arcane Shield", "basic", "mage_staff_mastery", 18, 8.0, 6.0, "Surrounds caster in arcane barrier.", Color(0.40, 0.68, 1.0)),
				_p("mage_mana_control", "mage", "Mana Control", "basic", "mage_staff_mastery", "sp", 15, "Passive: Increases maximum Mana."),
				{"skill_id": "mage_frost_nova", "job_tier": "first", "prereq_skill_id": "mage_bolt"},
				{"skill_id": "mage_arcane_burst", "job_tier": "first", "prereq_skill_id": "mage_fireball"},
				_a("mage_lightning_arc", "mage", "Lightning Arc", "first", "mage_bolt", "projectile", 44, 18, 2.2, "High-velocity storm bolt.", "Spellcast_Shoot", Color(0.45, 0.85, 1.0)),
				_a("mage_flame_wave", "mage", "Flame Wave", "first", "mage_fireball", "aoe_melee", 48, 22, 3.5, "Sweeping wave of fire.", "Spellcast_Long", Color(1.0, 0.48, 0.18)),
				_a("mage_ice_spear", "mage", "Ice Spear", "first", "mage_frost_nova", "projectile", 46, 20, 2.6, "Piercing glacial lance.", "Spellcast_Shoot", Color(0.55, 0.90, 1.0)),
				_p("mage_mana_recovery", "mage", "Mana Recovery", "first", "mage_mana_control", "sp", 20, "Passive: Expands arcane reservoir."),
				_p("mage_elemental_mastery", "mage", "Elemental Mastery", "first", "mage_staff_mastery", "magic_attack", 5, "Passive: Amplifies elemental spells."),
				_b("mage_amplification", "mage", "Magic Amplification", "first", "mage_arcane_shield", 22, 12.0, 8.0, "Surges spell potency temporarily.", Color(0.68, 0.45, 1.0)),
				_a("mage_meteor_storm", "mage", "Meteor Storm", "second", "mage_flame_wave", "target_aoe", 82, 36, 7.0, "Calls down blazing meteors.", "Spellcast_Long", Color(1.0, 0.42, 0.14)),
				_a("mage_blizzard", "mage", "Blizzard", "second", "mage_ice_spear", "target_aoe", 76, 34, 6.5, "Freezing tempest at target area.", "Spellcast_Long", Color(0.45, 0.88, 1.0)),
				_a("mage_thunderstorm", "mage", "Thunderstorm", "second", "mage_lightning_arc", "nova", 78, 34, 6.5, "Arcing lightning storm.", "Spellcast_Long", Color(0.55, 0.78, 1.0)),
				_a("mage_arcane_prison", "mage", "Arcane Prison", "second", "mage_arcane_burst", "target_aoe", 70, 30, 6.0, "Seals foes in rune energy.", "Spellcast_Long", Color(0.65, 0.40, 1.0)),
				_a("mage_void_explosion", "mage", "Void Explosion", "second", "mage_arcane_prison", "nova", 92, 40, 8.5, "Detonates compressed Void energy.", "Spellcast_Long", Color(0.62, 0.25, 0.96)),
				_p("mage_elemental_overload", "mage", "Elemental Overload", "second", "mage_elemental_mastery", "crit_rate", 3, "Passive: Increases spell critical rate."),
				_a("mage_astral_cataclysm", "mage", "Astral Cataclysm", "second", "mage_meteor_storm", "target_aoe", 120, 48, 11.0, "Signature Mage astral ultimate.", "Spellcast_Long", Color(0.45, 0.75, 1.0)),
			]
		"archer":
			return _build_ranger_thief_cleric("archer")
		"thief":
			return _build_ranger_thief_cleric("thief")
		"cleric":
			return _build_ranger_thief_cleric("cleric")
	return []


static func _build_ranger_thief_cleric(cid: String) -> Array[Dictionary]:
	if cid == "archer":
		return [
			_p("archer_bow_mastery", "archer", "Bow Mastery", "basic", "", "attack", 4, "Passive: Increases bow attack power."),
			{"skill_id": "archer_quick_shot", "job_tier": "basic", "prereq_skill_id": ""},
			{"skill_id": "archer_piercing_arrow", "job_tier": "basic", "prereq_skill_id": "archer_quick_shot"},
			{"skill_id": "archer_evasive_step", "job_tier": "basic", "prereq_skill_id": ""},
			_p("archer_precision", "archer", "Precision Training", "basic", "archer_bow_mastery", "crit_rate", 2, "Passive: Increases critical rate."),
			{"skill_id": "archer_multi_shot", "job_tier": "first", "prereq_skill_id": "archer_quick_shot"},
			_a("archer_arrow_rain", "archer", "Arrow Rain", "first", "archer_multi_shot", "target_aoe", 46, 22, 4.0, "Showers arrows over an area.", "2H_Ranged_Shoot", Color(0.38, 0.88, 0.45)),
			_a("archer_poison_arrow", "archer", "Venom Arrow", "first", "archer_piercing_arrow", "projectile", 38, 16, 2.5, "Corrosive emerald arrow.", "2H_Ranged_Shoot", Color(0.35, 0.92, 0.38)),
			_a("archer_charged_shot", "archer", "Charged Shot", "first", "archer_piercing_arrow", "projectile", 52, 20, 3.2, "High-impact sniper shot.", "2H_Ranged_Shoot", Color(0.95, 0.82, 0.32)),
			_a("archer_trap", "archer", "Briar Snare", "first", "archer_evasive_step", "target_aoe", 34, 16, 4.5, "Deploys a thorny snare.", "2H_Ranged_Shoot", Color(0.42, 0.85, 0.48)),
			_a("archer_windstep", "archer", "Windstep", "first", "archer_evasive_step", "dash", 0, 12, 3.5, "Agile gale-assisted dash.", "Running_A", Color(0.55, 0.95, 0.72)),
			_p("archer_crit_aim", "archer", "Critical Aim", "first", "archer_precision", "crit_damage", 10, "Passive: Increases critical damage."),
			_b("archer_eagle_focus", "archer", "Eagle Focus", "first", "archer_bow_mastery", 18, 10.0, 8.0, "Sharpens ranged accuracy.", Color(0.88, 0.82, 0.32)),
			_a("archer_phantom_volley", "archer", "Phantom Volley", "second", "archer_arrow_rain", "multi_projectile", 68, 28, 5.5, "Fires a spectral fan of arrows.", "2H_Ranged_Shoot", Color(0.45, 0.95, 0.65)),
			_a("archer_explosive_arrow", "archer", "Explosive Arrow", "second", "archer_charged_shot", "target_aoe", 76, 32, 6.5, "Detonates on impact.", "2H_Ranged_Shoot", Color(1.0, 0.62, 0.22)),
			_a("archer_storm_arrows", "archer", "Storm of Arrows", "second", "archer_phantom_volley", "target_aoe", 84, 36, 7.5, "Relentless skyfall of arrows.", "2H_Ranged_Shoot", Color(0.42, 0.92, 0.55)),
			_b("archer_hunters_mark", "archer", "Hunter's Mark", "second", "archer_eagle_focus", 20, 12.0, 8.0, "Focuses lethal precision.", Color(0.96, 0.78, 0.28)),
			_a("archer_piercing_tempest", "archer", "Piercing Tempest", "second", "archer_explosive_arrow", "projectile", 90, 38, 8.0, "Gale-forged piercing lance.", "2H_Ranged_Shoot", Color(0.35, 0.96, 0.75)),
			_p("archer_windrunner", "archer", "Windrunner", "second", "archer_windstep", "move_speed", 1, "Passive: Increases movement speed."),
			_a("archer_celestial_barrage", "archer", "Celestial Barrage", "second", "archer_storm_arrows", "target_aoe", 115, 45, 10.5, "Signature Archer starlight barrage.", "2H_Ranged_Shoot", Color(0.45, 0.98, 0.72)),
		]
	if cid == "thief":
		return [
			_p("thief_dagger_mastery", "thief", "Dagger Mastery", "basic", "", "attack", 4, "Passive: Increases dagger attack."),
			{"skill_id": "thief_dagger_strike", "job_tier": "basic", "prereq_skill_id": ""},
			_a("thief_quick_step", "thief", "Quick Step", "basic", "", "dash", 0, 10, 3.0, "Rapid evasive sidestep.", "Running_A", Color(0.65, 0.45, 0.95)),
			_b("thief_concealment", "thief", "Shadow Concealment", "basic", "thief_quick_step", 16, 8.0, 6.0, "Cloaks presence in shadow.", Color(0.55, 0.35, 0.88)),
			_p("thief_crit_training", "thief", "Critical Training", "basic", "thief_dagger_mastery", "crit_rate", 3, "Passive: Increases critical rate."),
			{"skill_id": "thief_double_slash", "job_tier": "first", "prereq_skill_id": "thief_dagger_strike"},
			{"skill_id": "thief_shadow_dash", "job_tier": "first", "prereq_skill_id": "thief_quick_step"},
			{"skill_id": "thief_smoke_veil", "job_tier": "first", "prereq_skill_id": "thief_concealment"},
			_a("thief_poison_blade", "thief", "Venomous Edge", "first", "thief_dagger_strike", "melee", 36, 16, 2.4, "Coats daggers in toxin.", "1H_Melee_Attack_Chop", Color(0.45, 0.92, 0.48)),
			_a("thief_backstab", "thief", "Shadow Ambush", "first", "thief_double_slash", "melee", 54, 22, 3.6, "High-crit ambush slash.", "1H_Melee_Attack_Chop", Color(0.72, 0.38, 0.98)),
			_b("thief_evasive_counter", "thief", "Evasive Counter", "first", "thief_smoke_veil", 18, 10.0, 5.0, "Heightens dodge reflexes.", Color(0.62, 0.42, 0.95)),
			_a("thief_bleeding_strike", "thief", "Rending Cut", "first", "thief_double_slash", "melee", 42, 18, 3.0, "Deep lacerating strike.", "1H_Melee_Attack_Chop", Color(0.92, 0.25, 0.42)),
			_p("thief_assassin_focus", "thief", "Assassin Focus", "first", "thief_crit_training", "crit_damage", 12, "Passive: Increases critical damage."),
			_a("thief_phantom_exec", "thief", "Phantom Execution", "second", "thief_backstab", "melee", 78, 30, 5.5, "Lethal shadow finisher.", "1H_Melee_Attack_Chop", Color(0.78, 0.32, 1.0)),
			_a("thief_shadow_clone", "thief", "Shadow Mirage", "second", "thief_shadow_dash", "aoe_melee", 66, 28, 5.5, "Strikes from two angles.", "2H_Melee_Attack_Spin", Color(0.55, 0.30, 0.95)),
			_a("thief_death_blossom", "thief", "Death Blossom", "second", "thief_bleeding_strike", "nova", 82, 34, 6.5, "Spinning storm of daggers.", "2H_Melee_Attack_Spin", Color(0.88, 0.25, 0.55)),
			_a("thief_void_step", "thief", "Void Step", "second", "thief_shadow_dash", "dash", 30, 20, 4.5, "Blink through the Veil.", "Running_A", Color(0.65, 0.28, 0.98)),
			_a("thief_crimson_dance", "thief", "Crimson Dance", "second", "thief_death_blossom", "aoe_melee", 92, 38, 7.5, "Rapid multi-hit flurry.", "2H_Melee_Attack_Spin", Color(0.96, 0.22, 0.38)),
			_p("thief_silent_predator", "thief", "Silent Predator", "second", "thief_assassin_focus", "move_speed", 1, "Passive: Increases movement speed."),
			_a("thief_nightfall", "thief", "Nightfall Execution", "second", "thief_phantom_exec", "nova", 118, 46, 10.5, "Signature Thief shadow ultimate.", "2H_Melee_Attack_Spin", Color(0.68, 0.22, 1.0)),
		]
	# Cleric (20 skills including existing Heal, Divine Light, Holy Protection, Blessing, Resurrection)
	return [
		_p("cleric_mace_mastery", "cleric", "Sacred Mastery", "basic", "", "magic_attack", 4, "Passive: Increases holy potency."),
		{"skill_id": "cleric_heal", "job_tier": "basic", "prereq_skill_id": ""},
		{"skill_id": "cleric_blessing", "job_tier": "basic", "prereq_skill_id": "cleric_heal"},
		_a("cleric_holy_light", "cleric", "Holy Bolt", "basic", "", "projectile", 26, 12, 1.5, "Light-infused bolt.", "Spellcast_Shoot", Color(1.0, 0.92, 0.52)),
		_p("cleric_divine_prot", "cleric", "Divine Protection", "basic", "cleric_mace_mastery", "magic_defense", 4, "Passive: Increases magic defense."),
		{"skill_id": "cleric_divine_light", "job_tier": "first", "prereq_skill_id": "cleric_holy_light"},
		{"skill_id": "cleric_holy_protection", "job_tier": "first", "prereq_skill_id": "cleric_blessing"},
		_a("cleric_purification", "cleric", "Purification", "first", "cleric_heal", "heal", 45, 20, 4.0, "Cleanses and restores HP.", "Spellcast_Long", Color(0.85, 0.98, 0.65), 45),
		_a("cleric_sanctuary", "cleric", "Sanctuary", "first", "cleric_holy_protection", "target_aoe", 42, 24, 5.5, "Consecrates ground against foes.", "Spellcast_Long", Color(1.0, 0.88, 0.42)),
		_a("cleric_holy_strike", "cleric", "Holy Strike", "first", "cleric_divine_light", "melee", 38, 16, 2.6, "Radiant melee smite.", "1H_Melee_Attack_Chop", Color(1.0, 0.90, 0.40)),
		_p("cleric_mana_restoration", "cleric", "Mana Restoration", "first", "cleric_mace_mastery", "sp", 20, "Passive: Expands sacred Mana pool."),
		_b("cleric_angelus", "cleric", "Angelus", "first", "cleric_divine_prot", 20, 12.0, 8.0, "Raises party resilience.", Color(1.0, 0.95, 0.65)),
		_b("cleric_kyrie", "cleric", "Kyrie Eleison", "first", "cleric_holy_protection", 22, 10.0, 8.0, "Sacred barrier of light.", Color(0.95, 0.92, 0.72)),
		{"skill_id": "cleric_resurrection", "job_tier": "second", "prereq_skill_id": "cleric_purification"},
		_a("cleric_seraphic_heal", "cleric", "Seraphic Healing", "second", "cleric_purification", "heal", 0, 28, 5.0, "Massive divine restoration.", "Spellcast_Long", Color(1.0, 0.94, 0.52), 95),
		_a("cleric_divine_judgment", "cleric", "Divine Judgment", "second", "cleric_holy_strike", "target_aoe", 82, 34, 6.5, "Calls down pillars of light.", "Spellcast_Long", Color(1.0, 0.86, 0.35)),
		_b("cleric_celestial_prot", "cleric", "Celestial Protection", "second", "cleric_kyrie", 28, 14.0, 10.0, "Advanced heavenly ward.", Color(1.0, 0.98, 0.80)),
		_a("cleric_radiant_nova", "cleric", "Radiant Nova", "second", "cleric_divine_judgment", "nova", 88, 36, 7.5, "Expands a blinding halo.", "Spellcast_Long", Color(1.0, 0.92, 0.55)),
		_p("cleric_sacred_revival", "cleric", "Sacred Revival", "second", "cleric_resurrection", "hp", 25, "Passive: Increases maximum HP."),
		_a("cleric_heavens_grace", "cleric", "Heaven's Grace", "second", "cleric_seraphic_heal", "heal", 0, 42, 10.0, "Signature Cleric divine renewal.", "Spellcast_Long", Color(1.0, 0.96, 0.72), 140),
	]


static func _p(sid: String, cid: String, sname: String, tier: String, pre: String, stat: String, bonus: int, desc: String) -> Dictionary:
	return {
		"skill_id": sid, "class_id": cid, "skill_name": sname, "job_tier": tier, "prereq_skill_id": pre,
		"is_passive": true, "passive_stat": stat, "passive_bonus_per_rank": bonus, "kind": "passive",
		"targeting_type": "passive", "mana_cost": 0, "cooldown": 0.0, "description": desc, "max_rank": 5,
	}


static func _a(sid: String, cid: String, sname: String, tier: String, pre: String, kind: String, dmg: int, mana: int, cd: float, desc: String, anim: String, col: Color, heal_amt: int = 0) -> Dictionary:
	var r_dist := 14.0 if kind in ["projectile", "multi_projectile", "target_aoe"] else (4.2 if kind == "aoe_melee" else 3.5)
	var aoe_rad := 4.8 if kind == "nova" else (4.6 if kind == "target_aoe" else (4.0 if kind == "aoe_melee" else 2.2))
	var cone_deg := 160.0 if kind == "aoe_melee" else 110.0
	return {
		"skill_id": sid, "class_id": cid, "skill_name": sname, "job_tier": tier, "prereq_skill_id": pre,
		"kind": kind, "damage": dmg, "heal_amount": heal_amt, "mana_cost": mana, "cooldown": cd,
		"range_dist": r_dist, "radius": aoe_rad, "attack_angle_deg": cone_deg,
		"description": desc, "animation_name": anim, "accent_color": col, "secondary_color": Color.WHITE, "sfx_id": "class_" + cid, "max_rank": 5,
	}


static func _b(sid: String, cid: String, sname: String, tier: String, pre: String, mana: int, dur: float, cd: float, desc: String, col: Color) -> Dictionary:
	return {
		"skill_id": sid, "class_id": cid, "skill_name": sname, "job_tier": tier, "prereq_skill_id": pre,
		"kind": "buff", "mana_cost": mana, "buff_duration": dur, "cooldown": cd,
		"description": desc, "animation_name": "Spellcast_Long", "accent_color": col, "secondary_color": Color.WHITE, "sfx_id": "class_" + cid, "max_rank": 5,
	}
