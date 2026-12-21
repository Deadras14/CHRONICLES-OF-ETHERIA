class_name MainMenuHubModal
extends Control
## Complete 6-Category In-World MMORPG Main Menu Hub.
## Categories: Character, Progression, Social, Adventure, Economy, System.

signal feature_selected(feature_id: String)
signal panel_closed()

const CATEGORIES: Array[Dictionary] = [
	{"id": "character", "label": "CHARACTER", "items": [
		{"id": "character_profile", "name": "Character Profile", "desc": "View class, level, EXP, stats, appearance & Battle Power."},
		{"id": "stat_allocation", "name": "Stat Allocation", "desc": "Allocate STR, AGI, VIT, INT, DEX, and LUK stat points."},
		{"id": "equipment", "name": "Equipment", "desc": "Inspect equipped gear, rarity, +10 enhancement & stats."},
		{"id": "inventory", "name": "Inventory", "desc": "Manage equipment, HP/MP potions, materials & quest items."},
	]},
	{"id": "progression", "label": "PROGRESSION", "items": [
		{"id": "skills", "name": "Skills & Skill Tree", "desc": "Learn and rank up class skills (3 Skill Points per level)."},
		{"id": "quests", "name": "Quests", "desc": "Main story, side quests, daily quests & auto-navigation."},
		{"id": "achievements", "name": "Achievements", "desc": "Track milestones, titles, and progression rewards."},
		{"id": "job_progression", "name": "Job & Class Progression", "desc": "Advance Job 1 & Job 2 (Job 3 & Job 4 locked future content)."},
	]},
	{"id": "social", "label": "SOCIAL", "items": [
		{"id": "guild", "name": "Guild", "desc": "Guild roster, ranks, announcements, chat & 5v5 battles."},
		{"id": "party", "name": "Party", "desc": "Create parties, invite players & enter dungeons together."},
		{"id": "friends", "name": "Friends", "desc": "Manage friends list, requests & online status."},
		{"id": "chat", "name": "Chat Channels", "desc": "Focus Global, Local, Party, Guild & Whisper chat."},
	]},
	{"id": "adventure", "label": "ADVENTURE", "items": [
		{"id": "world_map", "name": "World Map", "desc": "Explore Asteria, hunting zones, portals & locked regions."},
		{"id": "dungeon_finder", "name": "Dungeon Finder & Raids", "desc": "Enter instanced Forgotten Catacombs (Solo/Party) & World Boss Raids."},
		{"id": "pets", "name": "Pets", "desc": "Hatch eggs, manage pet companions, skills & active pet."},
		{"id": "mounts", "name": "Mounts", "desc": "Browse Mount Collection, set active mount & summon."},
		{"id": "monster_codex", "name": "Monster Codex & Achievements", "desc": "View discovered monsters & milestone records."},
	]},
	{"id": "economy", "label": "ECONOMY", "items": [
		{"id": "marketplace", "name": "Player Marketplace", "desc": "Browse, search, sell & purchase eligible items with Gold."},
		{"id": "gathering_crafting", "name": "Gathering & Crafting", "desc": "Mining, Herbalism, professions & crafting recipes."},
		{"id": "enhancement", "name": "Equipment Enhancement", "desc": "Enhance gear from +0 to +10 with materials & protection."},
		{"id": "shop_rewards", "name": "Shop, Daily Rewards & Support", "desc": "Free daily rewards & optional cosmetic developer support."},
	]},
	{"id": "system", "label": "SYSTEM", "items": [
		{"id": "settings", "name": "Settings", "desc": "Graphics (Low/Med/High), Audio, Camera & Controls."},
		{"id": "return_char_select", "name": "Return to Character Selection", "desc": "Save location & return to your character roster."},
		{"id": "logout", "name": "Logout", "desc": "Save progress & log out to the Login screen."},
	]},
]

var _selected_cat: String = "character"
var _content_vbox: VBoxContainer
var _summary_lbl: Label
var _char_summary: Dictionary = {}


func _ready() -> void:
	visible = false
	add_to_group("blocking_ui_modals")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func set_character_summary(summary: Dictionary) -> void:
	_char_summary = summary.duplicate(true)
	_refresh_summary()


func open_hub(initial_category: String = "character") -> void:
	_selected_cat = initial_category if not initial_category.is_empty() else "character"
	_refresh_category()
	_refresh_summary()
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func get_selected_category() -> String:
	return _selected_cat


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 520)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "CHRONICLES OF ETHERIA — MAIN MENU"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(96, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		visible = false
		panel_closed.emit()
	)
	hdr.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	# Left Sidebar (6 Categories)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(170, 0)
	sidebar.add_theme_constant_override("separation", 6)
	body.add_child(sidebar)
	for cdef in CATEGORIES:
		var cb := Button.new()
		cb.text = str(cdef["label"])
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.custom_minimum_size = Vector2(165, 38)
		EtheriaAuthTheme.style_secondary_button(cb)
		var cid := str(cdef["id"])
		cb.pressed.connect(func() -> void:
			_selected_cat = cid
			_refresh_category()
		)
		sidebar.add_child(cb)

	# Center Content (Selected Category Features)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_content_vbox)

	# Right Summary Area (Real Character Data)
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(210, 0)
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.04, 0.06, 0.11, 0.85)
	rsb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	rsb.set_border_width_all(1)
	rsb.set_corner_radius_all(8)
	rsb.set_content_margin_all(10)
	right_panel.add_theme_stylebox_override("panel", rsb)
	body.add_child(right_panel)

	_summary_lbl = Label.new()
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	_summary_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	right_panel.add_child(_summary_lbl)

	_refresh_category()
	_refresh_summary()


func _refresh_category() -> void:
	if _content_vbox == null:
		return
	for ch in _content_vbox.get_children():
		_content_vbox.remove_child(ch)
		ch.queue_free()

	for cdef in CATEGORIES:
		if str(cdef["id"]) != _selected_cat:
			continue
		for item in cdef["items"]:
			var card := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.055, 0.075, 0.145, 0.88)
			sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(6)
			sb.set_content_margin_all(10)
			card.add_theme_stylebox_override("panel", sb)
			_content_vbox.add_child(card)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)

			var n_lbl := Label.new()
			n_lbl.text = str(item["name"])
			n_lbl.add_theme_font_size_override("font_size", 14)
			n_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
			info.add_child(n_lbl)

			var d_lbl := Label.new()
			d_lbl.text = str(item["desc"])
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.add_theme_font_size_override("font_size", 12)
			d_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
			info.add_child(d_lbl)

			var open_btn := Button.new()
			open_btn.text = "OPEN"
			open_btn.custom_minimum_size = Vector2(86, 32)
			EtheriaAuthTheme.style_primary_button(open_btn)
			var fid := str(item["id"])
			open_btn.pressed.connect(func() -> void:
				visible = false
				feature_selected.emit(fid)
			)
			row.add_child(open_btn)


func _refresh_summary() -> void:
	if _summary_lbl == null:
		return
	if _char_summary.is_empty():
		_summary_lbl.text = "CHARACTER SUMMARY\n\nEnter world to load live character data."
		return
	_summary_lbl.text = "CHARACTER SUMMARY\n\nName: %s\nClass: %s\nLevel: %d\nGold: %d\nActive Mount: %s\n\nFree-to-Play MMORPG\nZero Pay-to-Win" % [
		str(_char_summary.get("name", "—")),
		str(_char_summary.get("class_id", "—")).capitalize(),
		int(_char_summary.get("level", 1)),
		int(_char_summary.get("gold", 0)),
		str(_char_summary.get("active_mount", "None")),
	]
