class_name SocialPanel
extends Control

## FIELDWARD-styled MMORPG Social Window with 4 tabs:
## Friends, Party, Requests, and Nearby Players.


var _social: SocialManager
var _tab: String = "friends"
var _list_vbox: VBoxContainer
var _add_input: LineEdit
var _feedback_lbl: Label
var _tab_btns: Dictionary = {}


func bind_manager(sm: SocialManager) -> void:
	_social = sm
	if _social != null:
		if not _social.social_updated.is_connected(refresh):
			_social.social_updated.connect(refresh)
		if not _social.social_feedback.is_connected(_on_feedback):
			_social.social_feedback.connect(_on_feedback)
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 540)
	panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(main_vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := HBoxContainer.new()
	main_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "SOCIAL — FRIENDS, PARTY & ADVENTURERS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Tabs Row
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	main_vbox.add_child(tabs)
	for tdef in [
		{"id": "friends", "label": "FRIENDS"},
		{"id": "party", "label": "PARTY"},
		{"id": "guild", "label": "GUILD"},
		{"id": "requests", "label": "REQUESTS"},
		{"id": "nearby", "label": "NEARBY PLAYERS"},
	]:
		var tid := str(tdef["id"])
		var tb := Button.new()
		tb.text = str(tdef["label"])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 36)
		EtheriaAuthTheme.style_secondary_button(tb)
		tb.pressed.connect(func() -> void:
			_tab = tid
			refresh()
		)
		tabs.add_child(tb)
		_tab_btns[tid] = tb

	# Add Friend Bar
	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(add_row)
	_add_input = LineEdit.new()
	_add_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EtheriaAuthTheme.style_line_edit(_add_input, "Enter character name to add friend...")
	add_row.add_child(_add_input)

	var add_btn := Button.new()
	add_btn.text = "ADD FRIEND"
	EtheriaAuthTheme.style_primary_button(add_btn)
	add_btn.custom_minimum_size = Vector2(140, 36)
	add_btn.pressed.connect(func() -> void:
		if _social != null and not _add_input.text.strip_edges().is_empty():
			_social.send_friend_request(_add_input.text.strip_edges())
			_add_input.text = ""
	)
	add_row.add_child(add_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_lbl.add_theme_font_override("font", f_body)
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	main_vbox.add_child(_feedback_lbl)


func refresh() -> void:
	if _list_vbox == null or _social == null:
		return
	for c in _list_vbox.get_children():
		c.queue_free()

	match _tab:
		"friends":
			var friends := _social.get_friends_list()
			if friends.is_empty():
				_add_empty_label("No friends yet. Enter a character name above to send a friend request.")
			for f in friends:
				_add_player_row(f, "friend")
		"party":
			var invites := _social.get_incoming_party_invites()
			for invite in invites:
				var invite_row := HBoxContainer.new()
				invite_row.add_theme_constant_override("separation", 8)
				_list_vbox.add_child(invite_row)
				var invite_lbl := Label.new()
				invite_lbl.text = "Party invite from %s" % str(invite.get("inviter_name", "Adventurer"))
				invite_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				invite_row.add_child(invite_lbl)
				var accept_btn := Button.new()
				accept_btn.text = "ACCEPT"
				EtheriaAuthTheme.style_primary_button(accept_btn)
				var invite_id := str(invite.get("invite_id", ""))
				accept_btn.pressed.connect(func() -> void: _social.accept_party_invite(invite_id))
				invite_row.add_child(accept_btn)
				var decline_btn := Button.new()
				decline_btn.text = "DECLINE"
				EtheriaAuthTheme.style_secondary_button(decline_btn)
				decline_btn.pressed.connect(func() -> void: _social.decline_party_invite(invite_id))
				invite_row.add_child(decline_btn)
			var pty := _social.get_party_for_character()
			if pty.is_empty():
				var cbtn := Button.new()
				cbtn.text = "CREATE PARTY (MAX 5)"
				EtheriaAuthTheme.style_primary_button(cbtn)
				cbtn.custom_minimum_size = Vector2(240, 42)
				cbtn.pressed.connect(func() -> void: _social.create_party())
				_list_vbox.add_child(cbtn)
			else:
				var lid := int(pty["leader_id"])
				var my_id := _social.get_self_id()
				for mid in pty["members"]:
					var p := _social.get_player_identity(int(mid))
					if not p.is_empty():
						_add_party_row(p, int(mid) == lid, my_id == lid)
				var act_row := HBoxContainer.new()
				act_row.add_theme_constant_override("separation", 10)
				_list_vbox.add_child(act_row)
				var lbtn := Button.new()
				lbtn.text = "LEAVE PARTY"
				EtheriaAuthTheme.style_secondary_button(lbtn)
				lbtn.pressed.connect(func() -> void: _social.leave_party())
				act_row.add_child(lbtn)
				if my_id == lid:
					var dbtn := Button.new()
					dbtn.text = "DISBAND PARTY"
					EtheriaAuthTheme.style_secondary_button(dbtn)
					dbtn.pressed.connect(func() -> void: _social.disband_party())
					act_row.add_child(dbtn)
		"guild":
			for invite in _social.get_incoming_guild_invites():
				var invite_row := HBoxContainer.new()
				invite_row.add_theme_constant_override("separation", 8)
				_list_vbox.add_child(invite_row)
				var invite_lbl := Label.new()
				invite_lbl.text = "Guild invitation: %s — from %s" % [str(invite.get("guild_name", "Guild")), str(invite.get("inviter_name", "Adventurer"))]
				invite_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				invite_row.add_child(invite_lbl)
				var invite_id := int(invite.get("invite_id", 0))
				var accept_invite := Button.new()
				accept_invite.text = "ACCEPT"
				EtheriaAuthTheme.style_primary_button(accept_invite)
				accept_invite.pressed.connect(func() -> void: _social.respond_guild_invite(invite_id, true))
				invite_row.add_child(accept_invite)
				var decline_invite := Button.new()
				decline_invite.text = "DECLINE"
				EtheriaAuthTheme.style_secondary_button(decline_invite)
				decline_invite.pressed.connect(func() -> void: _social.respond_guild_invite(invite_id, false))
				invite_row.add_child(decline_invite)
			var guild_id := _social.get_guild_id()
			if guild_id.is_empty():
				_add_empty_label("Your character is not in a guild. Create a guild to unlock guild chat and the guild roster.")
				var create_row := HBoxContainer.new()
				create_row.add_theme_constant_override("separation", 8)
				_list_vbox.add_child(create_row)
				var guild_name := LineEdit.new()
				guild_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				EtheriaAuthTheme.style_line_edit(guild_name, "Guild name (3–36 characters)")
				create_row.add_child(guild_name)
				var create_btn := Button.new()
				create_btn.text = "CREATE GUILD"
				EtheriaAuthTheme.style_primary_button(create_btn)
				create_btn.pressed.connect(func() -> void: _social.create_guild(guild_name.text))
				create_row.add_child(create_btn)
			else:
				var guild_title := Label.new()
				guild_title.text = "%s — %s (%s)" % [_social.get_guild_name(), guild_id, _social.get_guild_role().capitalize()]
				guild_title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
				_list_vbox.add_child(guild_title)
				for member in _social.get_guild_members():
					var member_row := HBoxContainer.new()
					member_row.add_theme_constant_override("separation", 8)
					_list_vbox.add_child(member_row)
					var member_lbl := Label.new()
					member_lbl.text = "[%s] %s • Lv.%d %s • %s" % [str(member.get("role", "member")).to_upper(), str(member.get("name", "Adventurer")), int(member.get("level", 1)), str(member.get("class_id", "warrior")).capitalize(), "ONLINE" if bool(member.get("online", false)) else "OFFLINE"]
					member_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
					member_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					member_row.add_child(member_lbl)
					if _social.get_guild_role() == "leader" and str(member.get("role", "member")) != "leader":
						var transfer_btn := Button.new()
						transfer_btn.text = "MAKE LEADER"
						EtheriaAuthTheme.style_secondary_button(transfer_btn)
						var target_id := int(member.get("character_id", 0))
						transfer_btn.pressed.connect(func() -> void: _social.transfer_guild_leadership(target_id))
						member_row.add_child(transfer_btn)
				if _social.get_guild_role() in ["leader", "officer"]:
					var invite_row := HBoxContainer.new()
					invite_row.add_theme_constant_override("separation", 8)
					_list_vbox.add_child(invite_row)
					var target_name := LineEdit.new()
					target_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					EtheriaAuthTheme.style_line_edit(target_name, "Character name to invite")
					invite_row.add_child(target_name)
					var invite_btn := Button.new()
					invite_btn.text = "INVITE"
					EtheriaAuthTheme.style_primary_button(invite_btn)
					invite_btn.pressed.connect(func() -> void: _social.invite_to_guild(target_name.text))
					invite_row.add_child(invite_btn)
				var leave_btn := Button.new()
				leave_btn.text = "LEAVE GUILD"
				EtheriaAuthTheme.style_secondary_button(leave_btn)
				leave_btn.pressed.connect(func() -> void: _social.leave_guild())
				_list_vbox.add_child(leave_btn)
				var guild_chat_hint := Label.new()
				guild_chat_hint.text = "Guild chat is available from the chat panel's GUILD channel."
				guild_chat_hint.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
				_list_vbox.add_child(guild_chat_hint)
		"requests":
			var reqs := _social.get_incoming_friend_requests()
			if reqs.is_empty():
				_add_empty_label("No pending incoming friend requests.")
			for r in reqs:
				var sender := _social.get_player_identity(int(r["sender_id"]))
				_add_request_row(int(r["id"]), sender)
		"nearby":
			var near := _social.get_nearby_players()
			if near.is_empty():
				_add_empty_label("No nearby adventurers in range.")
			for np in near:
				_add_player_row(np, "nearby")


func _add_empty_label(txt: String) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	_list_vbox.add_child(lbl)


func _add_player_row(p: Dictionary, mode: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_list_vbox.add_child(row)

	var lbl := Label.new()
	var online_str := "ONLINE" if bool(p.get("online", false)) else "OFFLINE"
	lbl.text = "[%s] %s  •  Lv.%d %s  •  %s" % [
		online_str, str(p.get("name", "Adventurer")), int(p.get("level", 1)), str(p.get("class_id", "warrior")).capitalize(), str(p.get("region", p.get("current_region", "Asteria")))
	]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if bool(p.get("online", false)) else Color(0.6, 0.65, 0.72))
	row.add_child(lbl)

	var cid := int(p["character_id"])
	var inv_btn := Button.new()
	inv_btn.text = "PARTY INVITE"
	EtheriaAuthTheme.style_secondary_button(inv_btn)
	inv_btn.pressed.connect(func() -> void: _social.invite_to_party(cid))
	row.add_child(inv_btn)

	if mode == "friend":
		var rem_btn := Button.new()
		rem_btn.text = "REMOVE"
		EtheriaAuthTheme.style_secondary_button(rem_btn)
		rem_btn.pressed.connect(func() -> void: _social.remove_friend(cid))
		row.add_child(rem_btn)
	else:
		var fr_btn := Button.new()
		fr_btn.text = "ADD FRIEND"
		EtheriaAuthTheme.style_secondary_button(fr_btn)
		fr_btn.pressed.connect(func() -> void: _social.send_friend_request(str(p["name"])))
		row.add_child(fr_btn)


func _add_party_row(p: Dictionary, is_leader: bool, i_am_leader: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_list_vbox.add_child(row)

	var lbl := Label.new()
	lbl.text = "%s%s  •  Lv.%d %s  •  %s" % [
		"[LEADER] " if is_leader else "", str(p.get("name", "Adventurer")), int(p.get("level", 1)), str(p.get("class_id", "warrior")).capitalize(), str(p.get("region", p.get("current_region", "Asteria")))
	]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if is_leader else EtheriaAuthTheme.COL_TEXT_PRIMARY)
	row.add_child(lbl)

	var cid := int(p["character_id"])
	if i_am_leader and not is_leader:
		var pbtn := Button.new()
		pbtn.text = "PROMOTE"
		EtheriaAuthTheme.style_secondary_button(pbtn)
		pbtn.pressed.connect(func() -> void: _social.transfer_leader(cid))
		row.add_child(pbtn)

		var kbtn := Button.new()
		kbtn.text = "KICK"
		EtheriaAuthTheme.style_secondary_button(kbtn)
		kbtn.pressed.connect(func() -> void: _social.kick_member(cid))
		row.add_child(kbtn)


func _add_request_row(req_id: int, sender: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_list_vbox.add_child(row)

	var lbl := Label.new()
	lbl.text = "Friend Request from %s (Lv.%d %s)" % [
		str(sender.get("name", "Adventurer")), int(sender.get("level", 1)), str(sender.get("class_id", "warrior")).capitalize()
	]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var abtn := Button.new()
	abtn.text = "ACCEPT"
	EtheriaAuthTheme.style_primary_button(abtn)
	abtn.pressed.connect(func() -> void: _social.respond_friend_request(req_id, true))
	row.add_child(abtn)

	var dbtn := Button.new()
	dbtn.text = "DECLINE"
	EtheriaAuthTheme.style_secondary_button(dbtn)
	dbtn.pressed.connect(func() -> void: _social.respond_friend_request(req_id, false))
	row.add_child(dbtn)


func _on_feedback(msg: String, is_err: bool) -> void:
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_err else EtheriaAuthTheme.COL_GOLD_BRIGHT)
