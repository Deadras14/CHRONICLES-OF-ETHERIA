class_name NpcDialogueModal
extends Control
## Interactive FIELDWARD-styled NPC Dialogue & Story Choice modal.

signal choice_selected(choice_id: String, option_id: String)
signal dialogue_closed()
signal quest_accepted(quest_id: String)
signal quest_claimed(quest_id: String)


var _speaker_lbl: Label
var _role_lbl: Label
var _body_lbl: RichTextLabel
var _choices_box: VBoxContainer
var _close_btn: Button
var _quest_manager: QuestManager = null
var _last_dlg: Dictionary = {}
var _last_choice_id: String = ""
var _last_choice_def: Dictionary = {}
var _last_npc_name: String = ""


func _ready() -> void:
	visible = false
	add_to_group("blocking_ui_modals")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func bind_quest_manager(qm: QuestManager) -> void:
	_quest_manager = qm


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -360
	anchor.offset_bottom = -90
	anchor.offset_left = 140
	anchor.offset_right = -140
	add_child(anchor)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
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
	_close_btn.text = "CLOSE"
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


func show_dialogue(dlg: Dictionary, choice_id: String = "", choice_def: Dictionary = {}, npc_name: String = "") -> void:
	if _speaker_lbl == null:
		_build_ui()
	_last_dlg = dlg
	_last_choice_id = choice_id
	_last_choice_def = choice_def
	_last_npc_name = npc_name if not npc_name.is_empty() else str(dlg.get("speaker", ""))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
		_choices_box.remove_child(ch)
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

	if _quest_manager != null and not _last_npc_name.is_empty():
		_populate_npc_quests(_last_npc_name)

	visible = true


func _populate_npc_quests(npc_name: String) -> void:
	var all_quests: Array[QuestData] = QuestCatalog.get_all_quests()
	var turnin_quests: Array[QuestData] = []
	var available_quests: Array[QuestData] = []
	var active_quests: Array[QuestData] = []

	for q in all_quests:
		if q == null or not q.implemented:
			continue
		var st := _quest_manager.get_quest_status(q.quest_id)
		var is_giver := (q.quest_giver == npc_name)
		var is_turnin_npc := is_giver
		if not is_turnin_npc and st == "completed":
			for obj in q.objectives:
				if str(obj.get("target", "")) == npc_name and str(obj.get("type", "")) in ["return_npc", "talk_npc", "deliver_item"]:
					is_turnin_npc = true
					break
		if st == "completed" and is_turnin_npc:
			turnin_quests.append(q)
		elif st == "active" and is_giver:
			active_quests.append(q)
		elif is_giver:
			var chk := _quest_manager.can_accept_quest(q)
			if bool(chk.get("ok", false)):
				available_quests.append(q)

	for q in turnin_quests:
		_add_quest_row(q, "completed")
	for q in available_quests:
		_add_quest_row(q, "available")
	for q in active_quests:
		_add_quest_row(q, "active")


func _add_quest_row(q: QuestData, state_kind: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_choices_box.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var title_lbl := Label.new()
	var tag := "[READY]" if state_kind == "completed" else ("[IN PROGRESS]" if state_kind == "active" else "[QUEST]")
	title_lbl.text = "%s %s  (+%d Base XP, +%d Job XP, +%d Gold)" % [tag, q.title, q.xp_reward, q.job_xp_reward, q.gold_reward]
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if state_kind != "active" else EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	info.add_child(title_lbl)

	if state_kind == "available" and not q.description.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = q.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		info.add_child(desc_lbl)

	if state_kind == "completed":
		var btn := Button.new()
		btn.text = "CLAIM REWARD"
		btn.custom_minimum_size = Vector2(150, 34)
		EtheriaAuthTheme.style_primary_button(btn)
		var qid := q.quest_id
		btn.pressed.connect(func() -> void:
			if _quest_manager != null and _quest_manager.claim_quest(qid):
				quest_claimed.emit(qid)
				show_dialogue(_last_dlg, _last_choice_id, _last_choice_def, _last_npc_name)
		)
		row.add_child(btn)
	elif state_kind == "available":
		var btn := Button.new()
		btn.text = "ACCEPT QUEST"
		btn.custom_minimum_size = Vector2(150, 34)
		EtheriaAuthTheme.style_primary_button(btn)
		var qid := q.quest_id
		btn.pressed.connect(func() -> void:
			if _quest_manager != null and _quest_manager.accept_quest(qid):
				quest_accepted.emit(qid)
				show_dialogue(_last_dlg, _last_choice_id, _last_choice_def, _last_npc_name)
		)
		row.add_child(btn)
	else:
		var status_lbl := Label.new()
		status_lbl.text = "In Progress"
		status_lbl.custom_minimum_size = Vector2(150, 34)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status_lbl.add_theme_font_size_override("font_size", 12)
		status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
		row.add_child(status_lbl)
