class_name QuestJournalPanel
extends Control

## Tabbed FIELDWARD Quest Journal organized by category (Main Story, Side,
## Daily, Repeatable, Dungeon, Boss) with live objective progress and claim flow.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "main_story", "label": "Main Story"},
	{"id": "side", "label": "Side"},
	{"id": "daily", "label": "Daily"},
	{"id": "repeatable", "label": "Repeatable"},
	{"id": "dungeon", "label": "Dungeon"},
	{"id": "boss", "label": "Boss"},
]

var _qm: QuestManager
var _active_cat: String = "all"
var _list_vbox: VBoxContainer
var _cat_buttons: Dictionary = {}


func bind_manager(qm: QuestManager) -> void:
	_qm = qm
	if _qm != null and not _qm.quests_updated.is_connected(refresh):
		_qm.quests_updated.connect(refresh)
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 520)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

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
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	vbox.add_child(cat_row)

	for cat in CATEGORIES:
		var cid := str(cat["id"])
		var btn := Button.new()
		btn.text = str(cat["label"])
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.custom_minimum_size = Vector2(92, 32)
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
		qdesc.text = "%s\nGiver: %s  •  Region: %s  •  Reward: %d XP, %d Gold" % [
			q.description, q.quest_giver, q.region_name, q.xp_reward, q.gold_reward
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
				action_btn.text = "IN PROGRESS"
				action_btn.disabled = true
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
