class_name AntiCheatAdminPanel
extends Control
## Authorized Administrator Anti-Cheat & Enforcement Review Dashboard.
## Displays risk assessments (NORMAL..CRITICAL), evidence timelines, temporary
## suspensions, permanent bans (developer-only approval), and ban appeals.
## Strictly role-gated; never exposed to ordinary players.

signal panel_closed
signal enforcement_requested(payload: Dictionary)

var _role: String = "player"
var _assessments: Array[Dictionary] = []
var _enforcements: Array[Dictionary] = []
var _appeals: Array[Dictionary] = []

var _bg: ColorRect
var _summary_lbl: Label
var _list_vbox: VBoxContainer
var _reason_edit: LineEdit
var _target_spin: SpinBox
var _action_opt: OptionButton
var _status_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func set_admin_role(role: String) -> void:
	_role = role.to_lower().strip_edges()
	if not is_authorized():
		visible = false


func is_authorized() -> bool:
	return _role == "developer" or _role == "game_master"


func open_dashboard(assessments: Array[Dictionary] = [], enforcements: Array[Dictionary] = [], appeals: Array[Dictionary] = []) -> bool:
	if not is_authorized():
		visible = false
		return false
	_assessments = assessments.duplicate(true)
	_enforcements = enforcements.duplicate(true)
	_appeals = appeals.duplicate(true)
	visible = true
	_refresh_ui()
	return true


func close_dashboard() -> void:
	visible = false
	panel_closed.emit()


func _refresh_ui() -> void:
	if _summary_lbl == null:
		return
	_summary_lbl.text = "Role: %s  |  Risk Assessments: %d  |  Active Enforcements: %d  |  Pending Appeals: %d" % [
		_role.to_upper(), _assessments.size(), _enforcements.size(), _appeals.size()
	]
	for ch in _list_vbox.get_children():
		ch.queue_free()
	if _assessments.is_empty() and _enforcements.is_empty():
		var empty := Label.new()
		empty.text = "No suspicious telemetry or active enforcements recorded."
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color(0.70, 0.78, 0.90))
		_list_vbox.add_child(empty)
		return
	for a in _assessments.slice(0, 8):
		var row := Label.new()
		row.text = "[%s] Acc#%d (%s) — Score %d (Conf %.0f%%) | %s | Rec: %s" % [
			str(a.get("risk_level", "NORMAL")), int(a.get("account_id", 0)),
			str(a.get("category", "composite")), int(a.get("risk_score", 0)),
			float(a.get("confidence", 0.0)) * 100.0,
			str(a.get("reason", "")), str(a.get("recommended_action", "none"))
		]
		row.add_theme_font_size_override("font_size", 11)
		var lvl := str(a.get("risk_level", "NORMAL"))
		var col := Color(1.0, 0.30, 0.30) if lvl == "CRITICAL" else (Color(1.0, 0.72, 0.25) if lvl == "HIGH" else Color(0.84, 0.90, 1.0))
		row.add_theme_color_override("font_color", col)
		_list_vbox.add_child(row)


func _on_apply_enforcement() -> void:
	if not is_authorized():
		return
	var actions := ["warning", "temp_suspension", "permanent_ban", "reverse"]
	var act: String = actions[_action_opt.selected]
	if act == "permanent_ban" and _role != "developer":
		_status_lbl.text = "Blocked: Permanent Ban requires DEVELOPER authorization."
		return
	var reason := _reason_edit.text.strip_edges()
	if reason.is_empty():
		_status_lbl.text = "Blocked: Recorded administrative explanation is required."
		return
	var payload := {
		"target_account_id": int(_target_spin.value),
		"action_type": act,
		"reason": reason,
		"evidence_ref": "admin_dashboard_review",
	}
	_status_lbl.text = "Submitted %s for Account #%d (logged to admin_review_logs)." % [act.to_upper(), int(_target_spin.value)]
	enforcement_requested.emit(payload)


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.03, 0.06, 0.82)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -390
	frame.offset_right = 390
	frame.offset_top = -230
	frame.offset_bottom = 230
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.11, 0.97)
	sb.border_color = Color(0.90, 0.28, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel", sb)
	_bg.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	frame.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "ADMIN ANTI-CHEAT & ENFORCEMENT DASHBOARD"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(close_dashboard)
	hdr.add_child(close_btn)

	_summary_lbl = Label.new()
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	_summary_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.42))
	vb.add_child(_summary_lbl)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_list_vbox)

	var form := HBoxContainer.new()
	form.add_theme_constant_override("separation", 6)
	vb.add_child(form)
	_target_spin = SpinBox.new()
	_target_spin.min_value = 1
	_target_spin.max_value = 999999
	_target_spin.prefix = "Acc#"
	form.add_child(_target_spin)

	_action_opt = OptionButton.new()
	_action_opt.add_item("Warning", 0)
	_action_opt.add_item("Temp Suspension (24h)", 1)
	_action_opt.add_item("Permanent Ban (Dev)", 2)
	_action_opt.add_item("Reverse Enforcement", 3)
	form.add_child(_action_opt)

	_reason_edit = LineEdit.new()
	_reason_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reason_edit.placeholder_text = "Verified evidence & explanation (required)..."
	form.add_child(_reason_edit)

	var apply_btn := Button.new()
	apply_btn.text = "APPLY"
	apply_btn.pressed.connect(_on_apply_enforcement)
	form.add_child(apply_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.60, 0.90, 1.0))
	vb.add_child(_status_lbl)
