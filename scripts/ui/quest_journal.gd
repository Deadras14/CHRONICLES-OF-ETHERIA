class_name QuestJournalPanel
extends Control

## Tabbed FIELDWARD Quest Journal organized by category (Main Story, Side,
## Daily, Repeatable, Dungeon, Boss) with live objective progress and claim flow.


const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "main_story", "label": "Main Story"},
	{"id": "side", "label": "Side"},
	{"id": "daily", "label": "Daily"},
	{"id": "dungeon", "label": "Dungeon"},
	{"id": "boss", "label": "Boss"},
	{"id": "chapters", "label": "Chapters"},
	{"id": "characters", "label": "Characters"},
	{"id": "lore", "label": "Lore"},
]

var _qm: QuestManager
var _nav: QuestAutoNavigator
var _panel: PanelContainer
var _active_cat: String = "all"
var _list_vbox: VBoxContainer
var _cat_buttons: Dictionary = {}


func bind_navigator(nav: QuestAutoNavigator) -> void:
	_nav = nav
	refresh()


func bind_manager(qm: QuestManager) -> void:
	_qm = qm
	if _qm != null:
		if not _qm.quests_updated.is_connected(refresh):
			_qm.quests_updated.connect(refresh)
		if not _qm.story_updated.is_connected(refresh):
			_qm.story_updated.connect(refresh)
	refresh()


func select_tab(tab_id: String) -> void:
	_active_cat = tab_id
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_apply_responsive_size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		call_deferred("_apply_responsive_size")


func open_journal() -> void:
	_apply_responsive_size()
	refresh()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func _apply_responsive_size() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(920, 640), get_viewport_rect().size)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(920, 640), get_viewport_rect().size)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var f_title := EtheriaAuthTheme.font_title()
	var title := Label.new()
	title.text = "QUEST JOURNAL (CAMPAIGN LV. 1–100)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (J)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(110, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Category filter bar
	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size.y = 38
	cat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(cat_scroll)
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	cat_scroll.add_child(cat_row)

	for cat in CATEGORIES:
		var cid := str(cat["id"])
		var btn := Button.new()
		btn.text = str(cat["label"])
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.custom_minimum_size = Vector2(86, 32)
		btn.pressed.connect(func() -> void:
			_active_cat = cid
			refresh()
		)
		cat_row.add_child(btn)
		_cat_buttons[cid] = btn

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)


func refresh() -> void:
	if _list_vbox == null:
		return
	for c in _list_vbox.get_children():
		c.queue_free()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for btn in _cat_buttons.values():
		pass
	if _active_cat == "chapters":
		_render_chapters(f_title, f_body)
		return
	if _active_cat == "characters":
		_render_characters(f_title, f_body)
		return
	if _active_cat == "lore":
		_render_lore(f_title, f_body)
		return

	for q in QuestCatalog.get_all_quests():
		if _active_cat != "all" and q.category != _active_cat:
			continue
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.16, 0.90) if q.implemented else Color(0.05, 0.06, 0.10, 0.65)
		sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM if q.implemented else Color(0.3, 0.35, 0.45, 0.4)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", sb)
		_list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		row.add_child(info)

		var qtitle := Label.new()
		qtitle.text = "[%s | Lv. %d–%s] %s" % [q.category.to_upper(), q.min_level, q.bracket, q.title]
		if f_title != null:
			qtitle.add_theme_font_override("font", f_title)
		qtitle.add_theme_font_size_override("font_size", 14)
		qtitle.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD if q.implemented else EtheriaAuthTheme.COL_TEXT_MUTED)
		info.add_child(qtitle)

		var qdesc := Label.new()
		var ctx_line := ("\n\"%s\"" % q.story_context) if not q.story_context.is_empty() else ""
		qdesc.text = "%s%s\nGiver: %s  •  Region: %s  •  Reward: %d XP, %d Gold" % [
			q.description, ctx_line, q.quest_giver, q.region_name, q.xp_reward, q.gold_reward
		]
		qdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if f_body != null:
			qdesc.add_theme_font_override("font", f_body)
		qdesc.add_theme_font_size_override("font_size", 12)
		qdesc.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
		info.add_child(qdesc)

		if _qm != null:
			var status := _qm.get_quest_status(q.quest_id)
			for obj in q.objectives:
				var oid := str(obj.get("id", ""))
				var qty := int(obj.get("quantity", 1))
				var cur := _qm.get_objective_progress(q.quest_id, oid) if status != "claimed" else qty
				var olbl := Label.new()
				olbl.text = "  • %s: %d / %d" % [str(obj.get("label", "")), cur, qty]
				if f_body != null:
					olbl.add_theme_font_override("font", f_body)
				olbl.add_theme_font_size_override("font_size", 12)
				olbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
				info.add_child(olbl)

			var action_btn := Button.new()
			action_btn.custom_minimum_size = Vector2(130, 38)
			action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			EtheriaAuthTheme.style_secondary_button(action_btn)
			if not q.implemented:
				action_btn.text = "FUTURE REGION"
				action_btn.disabled = true
			elif status == "completed":
				action_btn.text = "CLAIM REWARD"
				EtheriaAuthTheme.style_primary_button(action_btn)
				var qid := q.quest_id
				action_btn.pressed.connect(func() -> void: _qm.claim_quest(qid))
			elif status == "active":
				var is_tracked := _qm.get_tracked_quest_id() == q.quest_id
				action_btn.text = "TRACKED ★" if is_tracked else "TRACK QUEST"
				var qid := q.quest_id
				action_btn.pressed.connect(func() -> void: _qm.set_tracked_quest(qid))
			elif status == "claimed" and not q.repeatable:
				action_btn.text = "CLAIMED"
				action_btn.disabled = true
			else:
				var chk := _qm.can_accept_quest(q)
				if bool(chk.get("ok", false)):
					action_btn.text = "ACCEPT QUEST"
					var qid := q.quest_id
					action_btn.pressed.connect(func() -> void: _qm.accept_quest(qid))
				else:
					action_btn.text = str(chk.get("reason", "LOCKED"))
					action_btn.disabled = true
			row.add_child(action_btn)
			if status == "active" or status == "completed":
				var nav_btn := Button.new()
				nav_btn.custom_minimum_size = Vector2(126, 38)
				nav_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				EtheriaAuthTheme.style_primary_button(nav_btn)
				nav_btn.text = "AUTO-NAVIGATE"
				var nqid := q.quest_id
				nav_btn.pressed.connect(func() -> void:
					_qm.set_tracked_quest(nqid)
					if _nav != null:
						_nav.start_navigation(true)
					visible = false
				)
				row.add_child(nav_btn)


func _add_info_card(title_text: String, body_text: String, f_title: Font, f_body: Font, highlight: bool) -> void:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.16, 0.90) if highlight else Color(0.05, 0.06, 0.10, 0.70)
	sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM if highlight else Color(0.3, 0.35, 0.45, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	_list_vbox.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var tl := Label.new()
	tl.text = title_text
	if f_title != null:
		tl.add_theme_font_override("font", f_title)
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD if highlight else EtheriaAuthTheme.COL_TEXT_MUTED)
	v.add_child(tl)

	var bl := Label.new()
	bl.text = body_text
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		bl.add_theme_font_override("font", f_body)
	bl.add_theme_font_size_override("font_size", 12)
	bl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	v.add_child(bl)


func _render_chapters(f_title: Font, f_body: Font) -> void:
	var rep := _qm.get_faction_reputation() if _qm != null else {"dawn_concord": 0, "veiled_watch": 0}
	var titles := _qm.get_unlocked_titles() if _qm != null else []
	_add_info_card(
		"CAMPAIGN: THE ECHOES OF ETHERIA",
		"Dawn Concord Rep: %d  •  Veiled Watch Rep: %d  •  Titles: %s" % [
			int(rep.get("dawn_concord", 0)), int(rep.get("veiled_watch", 0)), ", ".join(titles) if not titles.is_empty() else "None yet"
		], f_title, f_body, true
	)
	for ch in StoryCatalog.CHAPTERS:
		var impl := bool(ch.get("implemented", false))
		var tag := "PLAYABLE" if impl else "FUTURE CHAPTER"
		_add_info_card(
			"Chapter %d: %s  [Lv. %s • %s]" % [int(ch["chapter"]), str(ch["title"]), str(ch["bracket"]), tag],
			"Region: %s\n%s" % [str(ch["region"]), str(ch["summary"])],
			f_title, f_body, impl
		)


func _render_characters(f_title: Font, f_body: Font) -> void:
	for p in StoryCatalog.CHARACTER_PROFILES:
		_add_info_card("%s — %s" % [str(p["name"]), str(p["role"])], str(p["bio"]), f_title, f_body, true)


func _render_lore(f_title: Font, f_body: Font) -> void:
	for l in StoryCatalog.LORE_ENTRIES:
		var lid := str(l["id"])
		var unlocked := _qm != null and _qm.is_lore_unlocked(lid)
		var t := "[%s] %s" % [str(l["category"]), str(l["title"])] if unlocked else "[UNDISCOVERED] ???"
		var b := str(l["text"]) if unlocked else "Explore Asteria, the First Frontier, and the Forgotten Catacombs to uncover this memory."
		_add_info_card(t, b, f_title, f_body, unlocked)
