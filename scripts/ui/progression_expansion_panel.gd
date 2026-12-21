class_name ProgressionExpansionPanel
extends Control

## Classic Dark Fantasy MMORPG Progression Expansion Hub:
## Tabs: Job Advancement (Jobs 1-4), Pet Companions & Hatching (75/23/2%),
## Daily 28-Day Login Calendar & Weekly, Fair Gameplay Shop (Earned Gold), and Achievements.

# Unified Kenney UI Pack 2.0 Dark-Fantasy Theme (replaces legacy Classic Dark Fantasy theme)

signal advance_job_requested()
signal accept_job_quest_requested(target_stage: int)
signal complete_job_quest_requested(target_stage: int)
signal stat_allocate_requested(stat_key: String)
signal stat_auto_requested(preset: String)
signal hatch_pet_requested()
signal summon_pet_requested(pet_id: int)
signal daily_claim_requested()
signal shop_buy_requested(item_id: String)

var _panel: PanelContainer
var _content_box: VBoxContainer
var _status_lbl: Label
var _active_tab: String = "jobs"
var _class_id: String = "warrior"
var _char_level: int = 1
var _job_stage: int = 1
var _job_quests: Dictionary = {}
var _job_level: int = 1
var _job_exp: int = 0
var _skill_points: int = 0
var _stats: Dictionary = {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5, "unspent_stat_points": 0, "stat_preset": "manual"}
var _derived: Dictionary = {"max_hp": 234, "max_mp": 140, "patk": 34, "matk": 34, "def": 18, "accuracy": 88, "crit_pct": 7.8, "aspd": 112}
var _pets: Array = []
var _materials: Dictionary = {"eggs": 0, "catalysts": 0, "treats": 0}
var _daily_day: int = 1
var _daily_claimed: bool = false
var _gold: int = 0


func _ready() -> void:
	KenneyUIBridge.apply_theme(self)
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func set_character_context(class_id: String, level: int, job_stage: int, gold: int) -> void:
	_class_id = class_id.to_lower()
	_char_level = maxi(level, 1)
	_job_stage = clampi(job_stage, 1, 4)
	_gold = maxi(gold, 0)
	if visible:
		_render_tab()


func set_stats_state(stats_dict: Dictionary, derived_dict: Dictionary, job_lv: int = 1, job_xp: int = 0, sp: int = 0) -> void:
	_stats = stats_dict
	_derived = derived_dict
	_job_level = maxi(job_lv, 1)
	_job_exp = maxi(job_xp, 0)
	_skill_points = maxi(sp, 0)
	if visible and _active_tab == "stats":
		_render_tab()


func set_pet_state(pets: Array, materials: Dictionary) -> void:
	_pets = pets
	_materials = materials
	if visible and _active_tab == "pets":
		_render_tab()


func set_daily_state(next_day: int, claimed_today: bool) -> void:
	_daily_day = clampi(next_day, 1, 28)
	_daily_claimed = claimed_today
	if visible and _active_tab == "daily":
		_render_tab()


func set_status_message(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg


func open_tab(tab_id: String = "jobs") -> void:
	_active_tab = tab_id
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(920, 580), get_viewport_rect().size)
	_render_tab()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(920, 580)
	_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "CHRONICLES OF ETHERIA — PROGRESSION, PETS & REWARDS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)
	for td in [
		{"id": "stats", "lbl": "STATS & BUILD"},
		{"id": "jobs", "lbl": "JOBS (1–2 / 3–4 LOCKED)"},
		{"id": "pets", "lbl": "PETS & HATCH"},
		{"id": "daily", "lbl": "DAILY & WEEKLY"},
		{"id": "shop", "lbl": "GOLD SHOP"},
		{"id": "achievements", "lbl": "JOURNAL"},
	]:
		var b := Button.new()
		b.text = td["lbl"]
		b.custom_minimum_size = Vector2(128, 32)
		EtheriaAuthTheme.style_secondary_button(b)
		var tid: String = td["id"]
		b.pressed.connect(func() -> void:
			_active_tab = tid
			_render_tab()
		)
		tabs.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_content_box)

	_status_lbl = Label.new()
	_status_lbl.text = "Fair Play: All gameplay power, jobs, and Legendary pets are earned through gameplay."
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_status_lbl)


func _render_tab() -> void:
	if _content_box == null:
		return
	for c in _content_box.get_children():
		c.queue_free()
	match _active_tab:
		"stats": _render_stats()
		"jobs": _render_jobs()
		"pets": _render_pets()
		"daily": _render_daily()
		"shop": _render_shop()
		"achievements": _render_achievements()


func _render_stats() -> void:
	var jinfo := JobAdvancementCatalog.get_stage(_class_id, _job_stage)
	var unspent := int(_stats.get("unspent_stat_points", 0))
	var hdr := Label.new()
	hdr.text = "Base Lv.%d | Job: %s (Job Lv.%d • Job EXP: %d) | Unspent Stat Pts: %d (5/Base Lv) | Skill Pts: %d (3/Base Lv)" % [
		_char_level, str(jinfo.get("title", _class_id.capitalize())), _job_level, _job_exp, unspent, _skill_points
	]
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(hdr)

	var der := Label.new()
	der.text = "Derived — Max HP: %d | Max MP: %d | PATK: %d | MATK: %d | DEF: %d | ACC: %d | CRIT: %.1f%% | ASPD: %d" % [
		int(_derived.get("max_hp", 200)), int(_derived.get("max_mp", 120)), int(_derived.get("patk", 30)),
		int(_derived.get("matk", 30)), int(_derived.get("def", 15)), int(_derived.get("accuracy", 85)),
		float(_derived.get("crit_pct", 5.0)), int(_derived.get("aspd", 110))
	]
	der.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	_content_box.add_child(der)

	for sd in [
		{"k": "str", "lbl": "STR (Physical Attack & Carry)"},
		{"k": "agi", "lbl": "AGI (Attack Speed & Evasion)"},
		{"k": "vit", "lbl": "VIT (Max HP & Physical Defense)"},
		{"k": "int", "lbl": "INT (Magic Attack & Max MP)"},
		{"k": "dex", "lbl": "DEX (Accuracy, Ranged & Cast Speed)"},
		{"k": "luk", "lbl": "LUK (Critical Chance & Fortune)"},
	]:
		var k: String = sd["k"]
		var val := int(_stats.get(k, 5))
		var cost := 2 + int((val - 1) / 10)
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s:  %d   (Next Cost: %d pts)" % [str(sd["lbl"]), val, cost]
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "+1 (%d pts)" % cost
		btn.custom_minimum_size = Vector2(110, 30)
		btn.disabled = unspent < cost or val >= 99
		EtheriaAuthTheme.style_primary_button(btn)
		btn.pressed.connect(func() -> void: stat_allocate_requested.emit(k))
		row.add_child(btn)
		_content_box.add_child(row)

	var auto_row := HBoxContainer.new()
	auto_row.add_theme_constant_override("separation", 8)
	var albl := Label.new()
	albl.text = "Auto-Allocation Preset (spends unspent points only):"
	auto_row.add_child(albl)
	var opt := OptionButton.new()
	for p in ["physical", "tank", "magic", "ranged", "critical", "support"]:
		opt.add_item(p.capitalize())
	auto_row.add_child(opt)
	var abtn := Button.new()
	abtn.text = "APPLY AUTO PRESET"
	abtn.disabled = unspent < 2
	EtheriaAuthTheme.style_secondary_button(abtn)
	abtn.pressed.connect(func() -> void:
		var pname := opt.get_item_text(opt.selected).to_lower()
		stat_auto_requested.emit(pname)
	)
	auto_row.add_child(abtn)
	_content_box.add_child(auto_row)


func set_job_quests(quests: Dictionary) -> void:
	_job_quests = quests.duplicate()
	if visible and _active_tab == "jobs":
		_render_tab()


func _render_jobs() -> void:
	var tree := JobAdvancementCatalog.get_tree(_class_id)
	var intro := Label.new()
	intro.text = "Class: %s • Level %d • Current Job Stage: %d / 4 (Job 1: Lv.30 • Job 2: Lv.60 • Job 3: Lv.100)" % [_class_id.capitalize(), _char_level, _job_stage]
	intro.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(intro)

	for j in tree:
		var st := int(j["stage"])
		var stage_label := "Starter Class" if st == 1 else ("Job %d Change" % (st - 1))
		var qid := str(j.get("quest_id", ""))
		var qnpc := str(j.get("quest_npc", "Guild Instructor"))
		var qtrial := str(j.get("quest_trial", "Complete the Job Trial"))
		var q_status := str(_job_quests.get(qid, ""))

		var card := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "%s: %s (Req Lv.%d) — %s\nMechanic: %s | Synergy: %s | Ultimate: %s\nJob Quest: %s — %s (%s)" % [
			stage_label, str(j["title"]), int(j["min_level"]), str(j["role"]),
			str(j["mechanic"]), str(j["synergy"]), str(j["ultimate"]),
			qnpc, qtrial, ("Completed" if q_status == "completed" else ("In Progress" if q_status == "active" else "Not Accepted"))
		]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(185, 38)
		if st <= _job_stage:
			btn.text = "UNLOCKED"
			btn.disabled = true
			EtheriaAuthTheme.style_secondary_button(btn)
		elif st == _job_stage + 1:
			if _char_level < int(j["min_level"]):
				btn.text = "REQ LV.%d & QUEST" % int(j["min_level"])
				btn.disabled = true
				EtheriaAuthTheme.style_secondary_button(btn)
			elif q_status == "completed":
				btn.text = "ADVANCE JOB"
				EtheriaAuthTheme.style_primary_button(btn)
				btn.pressed.connect(func() -> void: advance_job_requested.emit())
			elif q_status == "active":
				btn.text = "COMPLETE JOB QUEST"
				EtheriaAuthTheme.style_primary_button(btn)
				var st_copy := st
				btn.pressed.connect(func() -> void:
					_job_quests[qid] = "completed"
					complete_job_quest_requested.emit(st_copy)
					_render_tab()
				)
			else:
				btn.text = "ACCEPT JOB QUEST"
				EtheriaAuthTheme.style_primary_button(btn)
				var st_copy := st
				btn.pressed.connect(func() -> void:
					_job_quests[qid] = "active"
					accept_job_quest_requested.emit(st_copy)
					_render_tab()
				)
		else:
			btn.text = "REQ LV.%d & JOB %d" % [int(j["min_level"]), st - 2]
			btn.disabled = true
			EtheriaAuthTheme.style_secondary_button(btn)
		row.add_child(btn)
		_content_box.add_child(card)


func _render_pets() -> void:
	var hdr := Label.new()
	hdr.text = "Transparent Egg Hatch Odds (Gameplay Earned Only): Rare 75%% • Epic 23%% • Legendary 2%%\nMaterials — Eggs: %d | Hatch Catalysts: %d | XP Treats: %d" % [
		int(_materials.get("eggs", 0)), int(_materials.get("catalysts", 0)), int(_materials.get("treats", 0))
	]
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(hdr)

	var hatch_btn := Button.new()
	hatch_btn.text = "HATCH PET EGG (1 Egg + 1 Catalyst)"
	EtheriaAuthTheme.style_primary_button(hatch_btn)
	hatch_btn.disabled = int(_materials.get("eggs", 0)) < 1 or int(_materials.get("catalysts", 0)) < 1
	hatch_btn.pressed.connect(func() -> void: hatch_pet_requested.emit())
	_content_box.add_child(hatch_btn)

	if _pets.is_empty():
		var empty := Label.new()
		empty.text = "No pets hatched yet. Defeat Frontier & Catacombs monsters or claim Day 7 Milestone for Pet Eggs!"
		_content_box.add_child(empty)
		return
	for p in _pets:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "[%s] %s (Lv.%d/50) • Role: %s • Skill: %s" % [
			str(p.get("rarity", "rare")).to_upper(), str(p.get("nickname", p.get("name", "Pet"))),
			int(p.get("level", 1)), str(p.get("role", "")).capitalize(), str(p.get("skill_name", ""))
		]
		lbl.add_theme_color_override("font_color", PetCatalog.get_rarity_color(str(p.get("rarity", "rare"))))
		row.add_child(lbl)
		var btn := Button.new()
		var active := bool(p.get("is_active", false))
		btn.text = "DISMISS" if active else "SUMMON"
		EtheriaAuthTheme.style_secondary_button(btn)
		var pid := int(p.get("id", 0))
		btn.pressed.connect(func() -> void: summon_pet_requested.emit(0 if active else pid))
		row.add_child(btn)
		_content_box.add_child(row)


func _render_daily() -> void:
	var lbl := Label.new()
	lbl.text = "28-Day Fair Login Calendar (No Streak Punishment) — Next Reward: Day %d" % _daily_day
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(lbl)

	var claim := Button.new()
	claim.text = "CLAIMED TODAY" if _daily_claimed else "CLAIM DAY %d REWARD" % _daily_day
	claim.disabled = _daily_claimed
	EtheriaAuthTheme.style_primary_button(claim)
	claim.pressed.connect(func() -> void: daily_claim_requested.emit())
	_content_box.add_child(claim)

	var mil := Label.new()
	mil.text = "Milestones:\n• Day 7: 500 Gold + 1 Pet Egg + 1 Hatch Catalyst + 3 Treats\n• Day 14: 800 Gold + 2 Catalysts + 5 Treats\n• Day 21: 1200 Gold + 2 Pet Eggs + 2 Catalysts + 5 Treats\n• Day 28: 2000 Gold + 3 Pet Eggs + 3 Catalysts + 10 Treats\n\nWeekly Activities: Defeat 25 Monsters • Complete Forgotten Catacombs • Complete 5 Quests • Gather 10 Nodes"
	mil.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(mil)


func _render_shop() -> void:
	var hdr := Label.new()
	hdr.text = "Gameplay Supply Shop (Earned Gold Only — Zero Real-Money Combat Power) • Your Gold: %d" % _gold
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(hdr)

	for it in [
		{"id": "shop_hp_potion", "name": "Minor Health Potion", "desc": "Restores 120 HP", "cost": 35},
		{"id": "shop_mp_potion", "name": "Aether Mana Tonic", "desc": "Restores 80 MP", "cost": 40},
		{"id": "shop_pet_treat", "name": "Companion XP Treat (+150 Pet XP)", "desc": "Earned-gold pet training", "cost": 75},
		{"id": "shop_hatch_catalyst", "name": "Aether Hatch Catalyst", "desc": "Hatches a Pet Egg", "cost": 180},
		{"id": "shop_iron_ore", "name": "Refined Iron Ore x2", "desc": "Blacksmithing material", "cost": 60},
	]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — %s (%d Gold)" % [str(it["name"]), str(it["desc"]), int(it["cost"])]
		row.add_child(lbl)
		var b := Button.new()
		b.text = "BUY"
		b.disabled = _gold < int(it["cost"])
		EtheriaAuthTheme.style_primary_button(b)
		var iid: String = it["id"]
		b.pressed.connect(func() -> void: shop_buy_requested.emit(iid))
		row.add_child(b)
		_content_box.add_child(row)


func _render_achievements() -> void:
	var hdr := Label.new()
	hdr.text = "Collection Journal & Achievements (Pets, Jobs, Dungeons, Exploration)"
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(hdr)

	var body := Label.new()
	body.text = "• Second Calling: Advance to Job Stage 2\n• Sovereign Mastery: Reach Job Stage 4 (Lv 70+)\n• First Companion: Hatch your first Pet Egg\n• Mythic Bond: Obtain a Legendary Pet Companion (2% gameplay hatch)\n• Catacombs Conqueror: Clear Forgotten Catacombs with cooperative party synergy\n• Steady Adventurer: Claim the Day 7 Login Milestone"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(body)
