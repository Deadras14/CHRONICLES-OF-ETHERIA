class_name NpcDialogueModal
extends Control
## Interactive FIELDWARD-styled NPC Dialogue & Story Choice modal.

signal choice_selected(choice_id: String, option_id: String)
signal dialogue_closed()

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _speaker_lbl: Label
var _role_lbl: Label
var _body_lbl: RichTextLabel
var _choices_box: VBoxContainer
var _close_btn: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -310
	anchor.offset_bottom = -90
	anchor.offset_left = 140
	anchor.offset_right = -140
	add_child(anchor)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	anchor.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	_speaker_lbl = Label.new()
	if f_title != null:
		_speaker_lbl.add_theme_font_override("font", f_title)
	_speaker_lbl.add_theme_font_size_override("font_size", 18)
	_speaker_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(_speaker_lbl)

	_role_lbl = Label.new()
	_role_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		_role_lbl.add_theme_font_override("font", f_body)
	_role_lbl.add_theme_font_size_override("font_size", 13)
	_role_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	hdr.add_child(_role_lbl)

	_close_btn = Button.new()
	_close_btn.text = "CONTINUE"
	EtheriaAuthTheme.style_secondary_button(_close_btn)
	_close_btn.custom_minimum_size = Vector2(120, 32)
	_close_btn.pressed.connect(func() -> void:
		visible = false
		dialogue_closed.emit()
	)
	hdr.add_child(_close_btn)

	_body_lbl = RichTextLabel.new()
	_body_lbl.fit_content = true
	_body_lbl.scroll_active = true
	_body_lbl.custom_minimum_size = Vector2(0, 72)
	if f_body != null:
		_body_lbl.add_theme_font_override("normal_font", f_body)
	_body_lbl.add_theme_font_size_override("normal_font_size", 14)
	_body_lbl.add_theme_color_override("default_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	vbox.add_child(_body_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_choices_box)


func show_dialogue(dlg: Dictionary, choice_id: String = "", choice_def: Dictionary = {}) -> void:
	if _speaker_lbl == null:
		_build_ui()
	_speaker_lbl.text = str(dlg.get("speaker", "NPC"))
	_role_lbl.text = "  —  %s" % str(dlg.get("role", ""))

	var lines: Array = dlg.get("lines", [])
	var clean: Array[String] = []
	for l in lines:
		var s := str(l).strip_edges()
		if not s.is_empty():
			clean.append(s)
	_body_lbl.text = "\n\n".join(clean)

	for ch in _choices_box.get_children():
		ch.queue_free()

	if not choice_id.is_empty() and not choice_def.is_empty():
		var prompt_lbl := Label.new()
		prompt_lbl.text = str(choice_def.get("prompt", ""))
		prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prompt_lbl.add_theme_font_size_override("font_size", 13)
		prompt_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		_choices_box.add_child(prompt_lbl)

		for opt in choice_def.get("options", []):
			var oid := str(opt.get("id", ""))
			var btn := Button.new()
			btn.text = "%s  (%s)" % [str(opt.get("label", oid)), str(opt.get("consequence", ""))]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 36)
			EtheriaAuthTheme.style_primary_button(btn)
			btn.pressed.connect(func() -> void:
				visible = false
				choice_selected.emit(choice_id, oid)
			)
			_choices_box.add_child(btn)

	visible = true
