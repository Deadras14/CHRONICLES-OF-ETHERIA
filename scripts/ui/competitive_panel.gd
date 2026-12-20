class_name CompetitivePanel
extends Control

## Classic Dark Fantasy Competitive Hub:
## Tabs: PvP Arena (1v1/3v3), 5v5 Guild Battle (Crystal Conquest),
## Top 10 Leaderboards (Individual & Guild), Mail Inbox, and Redeem Reward Code.

const CLASSIC_THEME_PATH := "res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/godot_theme/classic_rpg_theme.tres"
const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

signal queue_join_requested(mode: String)
signal queue_leave_requested()
signal mail_claim_requested(mail_id: int)
signal redeem_code_requested(code: String)

var _panel: PanelContainer
var _content_box: VBoxContainer
var _status_lbl: Label
var _active_tab: String = "arena"
var _indiv_entries: Array = []
var _guild_entries: Array = []
var _mail_messages: Array = []
var _queue_count: int = 0
var _queued_mode: String = ""


func _ready() -> void:
	if ResourceLoader.exists(CLASSIC_THEME_PATH):
		theme = load(CLASSIC_THEME_PATH) as Theme
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_tab(tab_id: String = "arena") -> void:
	_active_tab = tab_id
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(940, 580), get_viewport_rect().size)
	_render_tab()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func set_leaderboards(indiv: Array, guilds: Array) -> void:
	_indiv_entries = indiv
	_guild_entries = guilds
	if visible and _active_tab == "leaderboard":
		_render_tab()


func set_mail_inbox(messages: Array) -> void:
	_mail_messages = messages
	if visible and _active_tab == "mail":
		_render_tab()


func set_queue_status(mode: String, count: int) -> void:
	_queued_mode = mode
	_queue_count = count
	if visible and _active_tab == "arena":
		_render_tab()


func set_status_message(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(940, 580)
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
	title.text = "CHRONICLES OF ETHERIA — COMPETITIVE ARENA, GUILD 5V5, MAIL & REDEEM"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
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
		{"id": "arena", "lbl": "PVP ARENA (1V1 / 3V3)"},
		{"id": "guild5v5", "lbl": "5V5 GUILD BATTLE"},
		{"id": "leaderboard", "lbl": "TOP 10 LEADERBOARDS"},
		{"id": "mail", "lbl": "MAIL INBOX"},
		{"id": "redeem", "lbl": "REDEEM CODE"},
	]:
		var b := Button.new()
		b.text = td["lbl"]
		b.custom_minimum_size = Vector2(158, 32)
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
	_status_lbl.text = "Season 1 (S1_2026_12) • Fair Ranked Ruleset: Normalized Lv.50 • Zero Pay-to-Win • No GM Advantages"
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_status_lbl)


func _render_tab() -> void:
	if _content_box == null:
		return
	for c in _content_box.get_children():
		c.queue_free()
	match _active_tab:
		"arena": _render_arena()
		"guild5v5": _render_guild5v5()
		"leaderboard": _render_leaderboard()
		"mail": _render_mail()
		"redeem": _render_redeem()


func _render_arena() -> void:
	var info := Label.new()
	info.text = "Individual Ranked PvP — Divisions: Bronze → Silver → Gold → Platinum → Diamond → Master → Grandmaster → Ethereal\nTruthful Queue Status: %d player(s) currently queued (zero fake bots)" % _queue_count
	info.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var b1 := Button.new()
	b1.text = "QUEUE 1V1 RANKED"
	EtheriaAuthTheme.style_primary_button(b1)
	b1.pressed.connect(func() -> void: queue_join_requested.emit("1v1"))
	row.add_child(b1)

	var b3 := Button.new()
	b3.text = "QUEUE 3V3 ARENA"
	EtheriaAuthTheme.style_primary_button(b3)
	b3.pressed.connect(func() -> void: queue_join_requested.emit("3v3"))
	row.add_child(b3)

	var bq := Button.new()
	bq.text = "LEAVE QUEUE"
	EtheriaAuthTheme.style_secondary_button(bq)
	bq.pressed.connect(func() -> void: queue_leave_requested.emit())
	row.add_child(bq)
	_content_box.add_child(row)


func _render_guild5v5() -> void:
	var hdr := Label.new()
	hdr.text = "5v5 Guild Battle — Mode A: Crystal Conquest (Active)\nProtect your Ether Crystal and shatter the opposing Guild's crystal!\n(Mode B: Domination & Mode C: Elimination — Planned Future Content)"
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(hdr)

	var rules := Label.new()
	rules.text = "Roster Rules:\n• Exactly 5 registered members of the same Guild.\n• A character cannot represent multiple Guilds in the same season.\n• Roster locks during active matches; Guild Rating is separate from Individual Rating."
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(rules)


func _render_leaderboard() -> void:
	var h1 := Label.new()
	h1.text = "INDIVIDUAL TOP 10 LEADERBOARD (Season 1)"
	h1.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(h1)
	if _indiv_entries.is_empty():
		var e := Label.new()
		e.text = "No ranked matches finalized yet this season."
		_content_box.add_child(e)
	else:
		for ent in _indiv_entries:
			var l := Label.new()
			l.text = "#%d [%s] %s (%s) — %d Elo (%s) • %dW-%dL" % [
				int(ent.get("rank", 1)), str(ent.get("title", "")), str(ent.get("name", "")),
				str(ent.get("class_id", "")).capitalize(), int(ent.get("rating", 1000)),
				str(ent.get("division", "Bronze")), int(ent.get("wins", 0)), int(ent.get("losses", 0))
			]
			_content_box.add_child(l)

	var h2 := Label.new()
	h2.text = "\nGUILD 5V5 TOP 10 LEADERBOARD (Season 1)"
	h2.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(h2)
	if _guild_entries.is_empty():
		var e2 := Label.new()
		e2.text = "No guild 5v5 matches finalized yet this season."
		_content_box.add_child(e2)
	else:
		for g in _guild_entries:
			var l2 := Label.new()
			l2.text = "#%d [%s] %s — %d Guild Elo (%s) • %dW-%dL" % [
				int(g.get("rank", 1)), str(g.get("title", "")), str(g.get("name", "")),
				int(g.get("rating", 1000)), str(g.get("division", "Bronze")),
				int(g.get("wins", 0)), int(g.get("losses", 0))
			]
			_content_box.add_child(l2)


func _render_mail() -> void:
	var h := Label.new()
	h.text = "IN-GAME MAIL INBOX (Season Rewards, Redeem Codes & System Mail)"
	h.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(h)
	if _mail_messages.is_empty():
		var e := Label.new()
		e.text = "Your inbox is empty."
		_content_box.add_child(e)
		return
	for m in _mail_messages:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var att: Dictionary = m.get("attachments", {})
		lbl.text = "[%s] %s — %s (Gold: %d, Treats: %d)" % [
			str(m.get("mail_type", "system")).to_upper(), str(m.get("subject", "")),
			str(m.get("body", "")), int(att.get("gold", 0)), int(att.get("treats", 0))
		]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		var btn := Button.new()
		var claimed := bool(m.get("claimed", false))
		btn.text = "CLAIMED" if claimed else "CLAIM"
		btn.disabled = claimed
		EtheriaAuthTheme.style_primary_button(btn)
		var mid := int(m.get("id", 0))
		btn.pressed.connect(func() -> void: mail_claim_requested.emit(mid))
		row.add_child(btn)
		_content_box.add_child(row)


func _render_redeem() -> void:
	var h := Label.new()
	h.text = "REDEEM REWARD CODE"
	h.add_theme_font_size_override("font_size", 16)
	h.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_content_box.add_child(h)

	var sub := Label.new()
	sub.text = "Enter an official event, launch, or community reward code. Validated rewards are delivered safely to your Mail Inbox."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var inp := LineEdit.new()
	inp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EtheriaAuthTheme.style_line_edit(inp, "Enter your reward code...")
	row.add_child(inp)

	var btn := Button.new()
	btn.text = "REDEEM"
	btn.custom_minimum_size = Vector2(120, 36)
	EtheriaAuthTheme.style_primary_button(btn)
	btn.pressed.connect(func() -> void:
		var code := inp.text.strip_edges()
		if not code.is_empty():
			redeem_code_requested.emit(code)
	)
	row.add_child(btn)
	_content_box.add_child(row)
