class_name ChatPanel
extends PanelContainer

## FIELDWARD-styled MMORPG Multi-Channel Chat Window (Local, Global, Party, Whisper, System).

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _social: SocialManager
var _channel_opt: OptionButton
var _target_input: LineEdit
var _log: RichTextLabel
var _msg_input: LineEdit
var _collapse_btn: Button
var _body_box: VBoxContainer
var _collapsed: bool = false


func bind_manager(sm: SocialManager) -> void:
	_social = sm
	if _social != null and not _social.chat_message_received.is_connected(_on_message):
		_social.chat_message_received.connect(_on_message)
		for m in _social.get_chat_history():
			_on_message(m)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 18
	offset_right = 380
	offset_top = -295
	offset_bottom = -95
	add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	_build_ui()


func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var clbl := Label.new()
	clbl.text = "CHAT"
	clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clbl.add_theme_font_size_override("font_size", 11)
	clbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(clbl)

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
	_log.add_theme_font_size_override("normal_font_size", 12)
	_body_box.add_child(_log)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_body_box.add_child(row)

	_channel_opt = OptionButton.new()
	_channel_opt.add_item("Global", 0)
	_channel_opt.add_item("Local", 1)
	_channel_opt.add_item("Party", 2)
	_channel_opt.add_item("Whisper", 3)
	_channel_opt.custom_minimum_size = Vector2(82, 30)
	_channel_opt.item_selected.connect(func(idx: int) -> void:
		if _target_input != null:
			_target_input.visible = (idx == 3)
	)
	row.add_child(_channel_opt)

	_target_input = LineEdit.new()
	_target_input.visible = false
	_target_input.custom_minimum_size = Vector2(85, 30)
	EtheriaAuthTheme.style_line_edit(_target_input, "To...")
	row.add_child(_target_input)

	_msg_input = LineEdit.new()
	_msg_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EtheriaAuthTheme.style_line_edit(_msg_input, "Type message...")
	_msg_input.text_submitted.connect(func(_t: String) -> void: _send())
	row.add_child(_msg_input)

	var send_btn := Button.new()
	send_btn.text = "SEND"
	EtheriaAuthTheme.style_secondary_button(send_btn)
	send_btn.custom_minimum_size = Vector2(62, 30)
	send_btn.pressed.connect(_send)
	row.add_child(send_btn)


func toggle_collapse() -> void:
	set_collapsed(not _collapsed)


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if _body_box != null:
		_body_box.visible = not _collapsed
	if _collapse_btn != null:
		_collapse_btn.text = "+" if _collapsed else "–"
	offset_top = -54 if _collapsed else -280


func is_collapsed() -> bool:
	return _collapsed


func focus_input() -> void:
	if _collapsed:
		set_collapsed(false)
	visible = true
	if _msg_input != null:
		_msg_input.grab_focus()


func get_log_text() -> String:
	return _log.get_parsed_text() if _log != null else ""


func _send() -> void:
	if _social == null or _msg_input == null:
		return
	var txt := _msg_input.text.strip_edges()
	if txt.is_empty():
		return
	var channels: Array[String] = ["global", "local", "party", "whisper"]
	var ch: String = channels[_channel_opt.selected] if _channel_opt.selected >= 0 and _channel_opt.selected < channels.size() else "global"
	var target := _target_input.text.strip_edges() if ch == "whisper" else ""
	_social.send_chat(ch, txt, target)
	_msg_input.text = ""


func _on_message(msg: Dictionary) -> void:
	if _log == null:
		return
	var ch := str(msg.get("channel", "global")).to_upper()
	var ts := str(msg.get("timestamp", ""))
	var sname := str(msg.get("sender_name", "Adventurer"))
	var content := str(msg.get("content", ""))
	var col := "#E6ECFF"
	match ch:
		"PARTY":
			col = "#56D4FF"
		"WHISPER":
			col = "#E088FF"
		"SYSTEM":
			col = "#FFD45A"
		"LOCAL":
			col = "#B8F2B0"
	_log.append_text("[color=%s][%s] [%s] %s: %s[/color]\n" % [col, ts, ch, sname, content])
