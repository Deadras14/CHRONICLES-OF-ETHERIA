class_name ChatPanel
extends PanelContainer

## Classic Dark Fantasy MMORPG Multi-Channel Chat Window
## Supports Global, Local, Party, Guild, Whisper (/r reply), System announcements,
## clickable player context actions, unread badge, resize, collapse, and notification SFX.

const CLASSIC_THEME_PATH := "res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/godot_theme/classic_rpg_theme.tres"
const PANEL_TEX_PATH := "res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/png/windows_panels/panel_iron_dark.png"
const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const CHANNELS: Array[String] = ["global", "local", "party", "guild", "whisper"]
const MAX_RENDERED_LINES := 120

var _social: SocialManager
var _hdr_lbl: Label
var _channel_opt: OptionButton
var _target_input: LineEdit
var _log: RichTextLabel
var _msg_input: LineEdit
var _collapse_btn: Button
var _size_btn: Button
var _sfx_btn: Button
var _body_box: VBoxContainer
var _ctx_menu: PopupMenu
var _ctx_target_name: String = ""
var _collapsed: bool = false
var _unread_count: int = 0
var _size_mode: int = 1 # 0=Small, 1=Medium, 2=Large
var _notify_sfx: bool = true
var _muted_names: Dictionary = {}
var _line_count: int = 0


func bind_manager(sm: SocialManager) -> void:
	_social = sm
	if _social != null and not _social.chat_message_received.is_connected(_on_message):
		_social.chat_message_received.connect(_on_message)
		for m in _social.get_chat_history():
			_on_message(m)


func _ready() -> void:
	if ResourceLoader.exists(CLASSIC_THEME_PATH):
		theme = load(CLASSIC_THEME_PATH) as Theme
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_apply_size_offsets()
	_apply_panel_style()
	_build_ui()


func _apply_panel_style() -> void:
	if ResourceLoader.exists(PANEL_TEX_PATH):
		var tex := load(PANEL_TEX_PATH) as Texture2D
		if tex != null:
			var sb := StyleBoxTexture.new()
			sb.texture = tex
			sb.texture_margin_left = 18
			sb.texture_margin_top = 18
			sb.texture_margin_right = 18
			sb.texture_margin_bottom = 18
			sb.content_margin_left = 12
			sb.content_margin_top = 10
			sb.content_margin_right = 12
			sb.content_margin_bottom = 10
			sb.modulate_color = Color(1.0, 1.0, 1.0, 0.94)
			add_theme_stylebox_override("panel", sb)
			return
	add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())


func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vbox.add_child(hdr)

	_hdr_lbl = Label.new()
	_hdr_lbl.text = "CHAT"
	_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_lbl.add_theme_font_size_override("font_size", 12)
	_hdr_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_hdr_lbl)

	_sfx_btn = Button.new()
	_sfx_btn.text = "SFX"
	_sfx_btn.tooltip_text = "Toggle Chat Notification Audio"
	_sfx_btn.custom_minimum_size = Vector2(36, 22)
	EtheriaAuthTheme.style_secondary_button(_sfx_btn)
	_sfx_btn.pressed.connect(toggle_sfx)
	hdr.add_child(_sfx_btn)

	_size_btn = Button.new()
	_size_btn.text = "M"
	_size_btn.tooltip_text = "Resize Chat (S / M / L)"
	_size_btn.custom_minimum_size = Vector2(26, 22)
	EtheriaAuthTheme.style_secondary_button(_size_btn)
	_size_btn.pressed.connect(cycle_size)
	hdr.add_child(_size_btn)

	_collapse_btn = Button.new()
	_collapse_btn.text = "–"
	_collapse_btn.custom_minimum_size = Vector2(26, 22)
	EtheriaAuthTheme.style_secondary_button(_collapse_btn)
	_collapse_btn.pressed.connect(toggle_collapse)
	hdr.add_child(_collapse_btn)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_body_box)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.meta_clicked.connect(_on_meta_clicked)
	_body_box.add_child(_log)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_body_box.add_child(row)

	_channel_opt = OptionButton.new()
	_channel_opt.add_item("Global", 0)
	_channel_opt.add_item("Local", 1)
	_channel_opt.add_item("Party", 2)
	_channel_opt.add_item("Guild", 3)
	_channel_opt.add_item("Whisper", 4)
	_channel_opt.custom_minimum_size = Vector2(88, 30)
	_channel_opt.item_selected.connect(func(idx: int) -> void:
		if _target_input != null:
			_target_input.visible = (idx == 4)
	)
	row.add_child(_channel_opt)

	_target_input = LineEdit.new()
	_target_input.visible = false
	_target_input.custom_minimum_size = Vector2(85, 30)
	EtheriaAuthTheme.style_line_edit(_target_input, "To...")
	row.add_child(_target_input)

	_msg_input = LineEdit.new()
	_msg_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EtheriaAuthTheme.style_line_edit(_msg_input, "Type message (/r to reply)...")
	_msg_input.text_submitted.connect(func(_t: String) -> void: _send())
	row.add_child(_msg_input)

	var send_btn := Button.new()
	send_btn.text = "SEND"
	EtheriaAuthTheme.style_primary_button(send_btn)
	send_btn.custom_minimum_size = Vector2(64, 30)
	send_btn.pressed.connect(_send)
	row.add_child(send_btn)

	_ctx_menu = PopupMenu.new()
	_ctx_menu.add_item("View Character", 5)
	_ctx_menu.add_item("Whisper", 0)
	_ctx_menu.add_item("Add Friend", 1)
	_ctx_menu.add_item("Invite to Party", 2)
	_ctx_menu.add_item("Mute / Unmute", 3)
	_ctx_menu.add_item("Report Player", 4)
	_ctx_menu.id_pressed.connect(_on_ctx_action)
	add_child(_ctx_menu)


func toggle_sfx() -> void:
	_notify_sfx = not _notify_sfx
	if _sfx_btn != null:
		_sfx_btn.text = "SFX" if _notify_sfx else "MUTE"


func is_sfx_enabled() -> bool:
	return _notify_sfx


func cycle_size() -> void:
	_size_mode = (_size_mode + 1) % 3
	if _size_btn != null:
		_size_btn.text = ["S", "M", "L"][_size_mode]
	_apply_size_offsets()


func _apply_size_offsets() -> void:
	offset_left = 18
	offset_bottom = -92
	if _collapsed:
		offset_right = 360
		offset_top = -142
		return
	match _size_mode:
		0:
			offset_right = 340
			offset_top = -245
		2:
			offset_right = 460
			offset_top = -360
		_:
			offset_right = 400
			offset_top = -295


func toggle_collapse() -> void:
	set_collapsed(not _collapsed)


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if _body_box != null:
		_body_box.visible = not _collapsed
	if _collapse_btn != null:
		_collapse_btn.text = "+" if _collapsed else "–"
	if not _collapsed:
		_unread_count = 0
		_update_header_label()
	_apply_size_offsets()


func is_collapsed() -> bool:
	return _collapsed


func select_channel(channel_name: String, whisper_target: String = "") -> void:
	var idx := CHANNELS.find(channel_name.to_lower())
	if idx >= 0 and _channel_opt != null:
		_channel_opt.select(idx)
		if _target_input != null:
			_target_input.visible = (idx == 4)
			if not whisper_target.is_empty():
				_target_input.text = whisper_target


func focus_input() -> void:
	if _collapsed:
		set_collapsed(false)
	visible = true
	if _msg_input != null:
		_msg_input.grab_focus()


func get_log_text() -> String:
	return _log.get_parsed_text() if _log != null else ""


func get_unread_count() -> int:
	return _unread_count


func _send() -> void:
	if _social == null or _msg_input == null:
		return
	var txt := _msg_input.text.strip_edges()
	if txt.is_empty():
		return
	if txt.begins_with("/r "):
		var last_w := _social.get_last_whisper_sender()
		if not last_w.is_empty():
			select_channel("whisper", last_w)
			txt = txt.substr(3).strip_edges()
	var ch: String = CHANNELS[_channel_opt.selected] if _channel_opt.selected >= 0 and _channel_opt.selected < CHANNELS.size() else "global"
	var target := _target_input.text.strip_edges() if ch == "whisper" else ""
	_social.send_chat(ch, txt, target)
	_msg_input.text = ""


func _on_message(msg: Dictionary) -> void:
	if _log == null:
		return
	var sname := str(msg.get("sender_name", "Adventurer"))
	if _muted_names.has(sname.to_lower()):
		return
	var ch := str(msg.get("channel", "global")).to_upper()
	var ts := str(msg.get("timestamp", ""))
	var content := str(msg.get("content", ""))
	var col := "#E6ECFF"
	match ch:
		"PARTY":
			col = "#56D4FF"
		"GUILD":
			col = "#7CE88C"
		"WHISPER":
			col = "#E088FF"
		"SYSTEM":
			col = "#FFD45A"
		"LOCAL":
			col = "#B8F2B0"
	if _line_count >= MAX_RENDERED_LINES:
		_log.clear()
		_line_count = 0
	_line_count += 1
	if ch == "SYSTEM":
		_log.append_text("[color=%s][%s] [SYSTEM] %s[/color]\n" % [col, ts, content])
	else:
		_log.append_text("[color=%s][%s] [%s] [url=player:%s]%s[/url]: %s[/color]\n" % [col, ts, ch, sname, sname, content])

	if _collapsed:
		_unread_count += 1
		_update_header_label()
	if _notify_sfx and ch in ["WHISPER", "PARTY", "GUILD", "SYSTEM"]:
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx("select")


func _update_header_label() -> void:
	if _hdr_lbl != null:
		_hdr_lbl.text = ("CHAT (%d NEW)" % _unread_count) if (_collapsed and _unread_count > 0) else "CHAT"


func _on_meta_clicked(meta: Variant) -> void:
	var s := str(meta)
	if s.begins_with("player:"):
		_ctx_target_name = s.trim_prefix("player:")
		if _ctx_menu != null:
			_ctx_menu.position = Vector2i(get_viewport().get_mouse_position())
			_ctx_menu.popup()


func _on_ctx_action(id: int) -> void:
	if _ctx_target_name.is_empty():
		return
	match id:
		0: # Whisper
			select_channel("whisper", _ctx_target_name)
			focus_input()
		1: # Add Friend
			if _social != null:
				_social.send_friend_request(_ctx_target_name)
		2: # Invite to Party
			if _social != null:
				var p := _social.find_player_by_name(_ctx_target_name)
				if not p.is_empty():
					_social.invite_to_party(int(p["character_id"]))
		3: # Mute / Unmute
			var k := _ctx_target_name.to_lower()
			if _muted_names.has(k):
				_muted_names.erase(k)
			else:
				_muted_names[k] = true
		4: # Report
			if _social != null:
				_social.report_player(_ctx_target_name, "Chat report")
		5: # View Character
			if _social != null:
				var p := _social.find_player_by_name(_ctx_target_name)
				if not p.is_empty():
					_social.emit_system_message("%s • Lv.%d %s" % [str(p.get("name", _ctx_target_name)), int(p.get("level", 1)), str(p.get("class_id", "Adventurer")).capitalize()])
				else:
					_social.emit_system_message("Player '%s' is offline." % _ctx_target_name)
