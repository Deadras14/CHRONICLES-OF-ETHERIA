class_name SkillTreePanel
extends Control
## Visual Class Skill Tree UI (Kenney UI Pack 2.0 Dark-Fantasy Theme) supporting
## Basic Job (5), First Job (8), and Second Job (7) tabs, prerequisite indicators,
## rank upgrades, 3 Free Skill Resets + Skill Reset Scroll confirmation flow, and detail panel.

signal skill_reset_completed(funding_source: String, free_remaining: int, scrolls_remaining: int)

const DEFAULT_FREE_SKILL_RESETS := 3

var _stm: SkillTreeManager
var _sc: SkillController
var _class_id: String = "warrior"
var _active_tier: String = "basic"
var _selected_skill: SkillData
var _free_skill_resets_remaining: int = DEFAULT_FREE_SKILL_RESETS
var _skill_reset_scroll_count: int = 0

var _panel: PanelContainer
var _pts_lbl: Label
var _reset_info_lbl: Label
var _grid: GridContainer
var _det_icon: TextureRect
var _det_name: Label
var _det_meta: Label
var _det_desc: Label
var _upg_btn: Button
var _feedback_lbl: Label
var _reset_dialog_bg: ColorRect
var _reset_dialog_body: Label
var _reset_dialog_ok: Button


func bind_managers(stm: SkillTreeManager, sc: SkillController, class_id: String) -> void:
	_stm = stm
	_sc = sc
	_class_id = class_id.to_lower()
	if _stm != null:
		if not _stm.skill_tree_updated.is_connected(refresh):
			_stm.skill_tree_updated.connect(refresh)
		if not _stm.skill_tree_feedback.is_connected(_on_feedback):
			_stm.skill_tree_feedback.connect(_on_feedback)
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	KenneyUIBridge.apply_theme(self)
	_build_ui()


func set_reset_state(free_remaining: int, scroll_count: int) -> void:
	_free_skill_resets_remaining = clampi(free_remaining, 0, DEFAULT_FREE_SKILL_RESETS)
	_skill_reset_scroll_count = maxi(0, scroll_count)
	_update_reset_label()


func get_free_skill_resets_remaining() -> int:
	return _free_skill_resets_remaining


func get_skill_reset_scroll_count() -> int:
	return _skill_reset_scroll_count


func execute_skill_reset() -> Dictionary:
	var funding := ""
	if _free_skill_resets_remaining > 0:
		funding = "free_reset"
		_free_skill_resets_remaining -= 1
	elif _skill_reset_scroll_count > 0:
		funding = "reset_scroll"
		_skill_reset_scroll_count -= 1
	else:
		_on_feedback("No free skill resets remaining and no Skill Reset Scroll owned.", true)
		if _reset_dialog_bg != null:
			_reset_dialog_bg.visible = false
		return {"ok": false, "reason": "No free skill resets or Skill Reset Scroll available."}

	if _stm != null:
		_stm.reset_skills()
	var gw := get_node_or_null("/root/AuthGateway") if is_inside_tree() else null
	if gw != null and gw.get("selected_character") is Dictionary:
		var ch: Dictionary = gw.get("selected_character")
		ch["free_skill_resets_remaining"] = _free_skill_resets_remaining
		ch["skill_reset_scroll_count"] = _skill_reset_scroll_count
	if _reset_dialog_bg != null:
		_reset_dialog_bg.visible = false
	_update_reset_label()
	_on_feedback("Skills reset via %s! Free resets left: %d/%d." % [
		"Free Skill Reset" if funding == "free_reset" else "Skill Reset Scroll",
		_free_skill_resets_remaining, DEFAULT_FREE_SKILL_RESETS
	], false)
	skill_reset_completed.emit(funding, _free_skill_resets_remaining, _skill_reset_scroll_count)
	return {
		"ok": true,
		"funding_source": funding,
		"free_skill_resets_remaining": _free_skill_resets_remaining,
		"skill_reset_scroll_count": _skill_reset_scroll_count,
	}


func _update_reset_label() -> void:
	if _reset_info_lbl != null:
		_reset_info_lbl.text = "Free Skill Resets Remaining: %d/%d  •  Skill Reset Scrolls: %d  (Earn via 25,000G, Dungeons, Quests, or Achievements)" % [
			_free_skill_resets_remaining, DEFAULT_FREE_SKILL_RESETS, _skill_reset_scroll_count
		]


func _open_reset_confirmation() -> void:
	if _reset_dialog_bg == null:
		return
	var lv := _stm.get_level() if _stm != null and _stm.has_method("get_level") else 1
	var cost_text := ""
	if _free_skill_resets_remaining > 0:
		cost_text = "Cost: 1 Free Skill Reset (%d/%d remaining before reset)" % [_free_skill_resets_remaining, DEFAULT_FREE_SKILL_RESETS]
	elif _skill_reset_scroll_count > 0:
		cost_text = "Cost: 1 Skill Reset Scroll (%d in inventory)" % _skill_reset_scroll_count
	else:
		cost_text = "No Free Skill Resets or Skill Reset Scrolls available!\nObtain Skill Reset Scrolls via earned Gold (25,000G), dungeons, quests, or achievements.\n(Direct payment checkout is unavailable until payment provider credentials are configured.)"
	_reset_dialog_body.text = "%s\n\nAll learned skill ranks will be reset and authoritative Skill Points refunded (3 SP per Base Level; Lv.%d).\nBase Level, Job Level, Primary Stats, Equipment, Inventory, Quests, Pets, and Mounts are preserved.\n\nWARNING: This action cannot be undone once confirmed." % [cost_text, lv]
	_reset_dialog_ok.disabled = (_free_skill_resets_remaining <= 0 and _skill_reset_scroll_count <= 0)
	_reset_dialog_bg.visible = true


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1020, 620), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "CLASS SKILL TREE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	_pts_lbl = Label.new()
	_pts_lbl.text = "Class: Warrior • Lv. 1 • Available Skill Points: 0"
	if f_title != null:
		_pts_lbl.add_theme_font_override("font", f_title)
	_pts_lbl.add_theme_font_size_override("font_size", 14)
	_pts_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_pts_lbl)

	var reset_btn := Button.new()
	reset_btn.text = "RESET SKILLS"
	KenneyUIBridge.style_button(reset_btn, "danger")
	reset_btn.custom_minimum_size = Vector2(124, 32)
	reset_btn.pressed.connect(_open_reset_confirmation)
	hdr.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (V)"
	KenneyUIBridge.style_button(close_btn, "default")
	close_btn.custom_minimum_size = Vector2(105, 32)
	close_btn.pressed.connect(func() -> void:
		if _reset_dialog_bg != null:
			_reset_dialog_bg.visible = false
		visible = false
	)
	hdr.add_child(close_btn)

	_reset_info_lbl = Label.new()
	_reset_info_lbl.add_theme_font_size_override("font_size", 11)
	_reset_info_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD)
	vbox.add_child(_reset_info_lbl)
	_update_reset_label()

	# Job Tier Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tab_row)
	for tdef in [
		{"id": "basic", "label": "Basic Job (5)"},
		{"id": "first", "label": "First Job (8)"},
		{"id": "second", "label": "Second Job (7 • Lv.40)"},
	]:
		var tid := str(tdef["id"])
		var tb := Button.new()
		tb.text = str(tdef["label"])
		tb.custom_minimum_size = Vector2(165, 32)
		KenneyUIBridge.style_button(tb, "violet")
		tb.pressed.connect(func() -> void: select_tier(tid))
		tab_row.add_child(tb)

	# Confirmation Dialog Overlay for Skill Reset
	_reset_dialog_bg = ColorRect.new()
	_reset_dialog_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reset_dialog_bg.color = Color(0.01, 0.02, 0.05, 0.80)
	_reset_dialog_bg.visible = false
	add_child(_reset_dialog_bg)
	var rdlg := PanelContainer.new()
	rdlg.set_anchors_preset(Control.PRESET_CENTER)
	rdlg.offset_left = -260
	rdlg.offset_right = 260
	rdlg.offset_top = -155
	rdlg.offset_bottom = 155
	rdlg.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD_BRIGHT))
	_reset_dialog_bg.add_child(rdlg)
	var rdv := VBoxContainer.new()
	rdv.add_theme_constant_override("separation", 12)
	rdlg.add_child(rdv)
	var rdt := Label.new()
	rdt.text = "CONFIRM SKILL RESET"
	rdt.add_theme_font_size_override("font_size", 18)
	rdt.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	rdv.add_child(rdt)
	_reset_dialog_body = Label.new()
	_reset_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset_dialog_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_reset_dialog_body.add_theme_font_size_override("font_size", 13)
	rdv.add_child(_reset_dialog_body)
	var rdbtns := HBoxContainer.new()
	rdbtns.alignment = BoxContainer.ALIGNMENT_END
	rdbtns.add_theme_constant_override("separation", 10)
	rdv.add_child(rdbtns)
	var rdcancel := Button.new()
	rdcancel.text = "CANCEL"
	KenneyUIBridge.style_button(rdcancel, "default")
	rdcancel.pressed.connect(func() -> void: _reset_dialog_bg.visible = false)
	rdbtns.add_child(rdcancel)
	_reset_dialog_ok = Button.new()
	_reset_dialog_ok.text = "CONFIRM RESET"
	KenneyUIBridge.style_button(_reset_dialog_ok, "danger")
	_reset_dialog_ok.pressed.connect(func() -> void: execute_skill_reset())
	rdbtns.add_child(_reset_dialog_ok)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Body: Skill Node Grid + Detail Panel
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	vbox.add_child(cols)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	# Detail Panel
	var det := PanelContainer.new()
	det.custom_minimum_size = Vector2(280, 0)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.05, 0.07, 0.14, 0.92)
	dsb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(8)
	dsb.set_content_margin_all(12)
	det.add_theme_stylebox_override("panel", dsb)
	cols.add_child(det)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	det.add_child(dv)

	_det_icon = TextureRect.new()
	_det_icon.custom_minimum_size = Vector2(64, 64)
	_det_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_det_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_det_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dv.add_child(_det_icon)

	_det_name = Label.new()
	_det_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_det_name.add_theme_font_override("font", f_title)
	_det_name.add_theme_font_size_override("font_size", 15)
	_det_name.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	dv.add_child(_det_name)

	_det_meta = Label.new()
	_det_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_det_meta.add_theme_font_override("font", f_body)
	_det_meta.add_theme_font_size_override("font_size", 12)
	_det_meta.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	dv.add_child(_det_meta)

	_det_desc = Label.new()
	_det_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_det_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if f_body != null:
		_det_desc.add_theme_font_override("font", f_body)
	_det_desc.add_theme_font_size_override("font_size", 12)
	dv.add_child(_det_desc)

	_upg_btn = Button.new()
	_upg_btn.text = "UPGRADE (1 SP)"
	_upg_btn.custom_minimum_size = Vector2(0, 38)
	EtheriaAuthTheme.style_primary_button(_upg_btn)
	_upg_btn.pressed.connect(func() -> void:
		if _stm != null and _selected_skill != null:
			_stm.upgrade_skill(_selected_skill.skill_id)
	)
	dv.add_child(_upg_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.add_theme_font_size_override("font_size", 12)
	_feedback_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	vbox.add_child(_feedback_lbl)


func open_panel(class_id: String = "") -> void:
	if not class_id.is_empty():
		_class_id = class_id.to_lower()
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1020, 600), get_viewport_rect().size)
	refresh()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func select_tier(tier: String) -> void:
	_active_tier = tier
	refresh()


func refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	if _stm != null and _pts_lbl != null:
		var cdef := ClassCatalog.get_class_def(_class_id)
		var cname := str(cdef.get("display_name", _class_id.capitalize()))
		_pts_lbl.text = "[%s]  •  Lv. %d  •  Skill Points: %d" % [cname.to_upper(), _stm.get_level(), _stm.get_unspent_points()]

	var first_in_tier: SkillData = null
	for sk in SkillTreeCatalog.get_tree_for_class(_class_id):
		if sk.job_tier != _active_tier:
			continue
		if first_in_tier == null:
			first_in_tier = sk
		var rank := _stm.get_rank(sk.skill_id) if _stm != null else 0
		var locked := sk.job_tier == "second" and (_stm == null or _stm.get_level() < 40)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.10, 0.19, 0.94) if rank > 0 else Color(0.045, 0.06, 0.12, 0.80)
		sb.border_color = EtheriaAuthTheme.COL_GOLD if rank > 0 else (Color(0.45, 0.25, 0.25, 0.5) if locked else EtheriaAuthTheme.COL_GOLD_DIM)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", sb)
		_grid.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(42, 42)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not sk.icon_path.is_empty() and ResourceLoader.exists(sk.icon_path):
			ico.texture = load(sk.icon_path) as Texture2D
		row.add_child(ico)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var nl := Label.new()
		nl.text = "%s  [%d/%d]" % [sk.skill_name, rank, sk.max_rank]
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if rank > 0 else EtheriaAuthTheme.COL_TEXT_PRIMARY)
		info.add_child(nl)

		var tag := "LOCKED (Lv.40)" if locked else ("PASSIVE" if sk.is_passive else "Mana: %d • %.1fs" % [sk.mana_cost, sk.cooldown])
		var pre_txt := (" • Req: %s" % sk.prereq_skill_id.replace("_", " ").capitalize()) if not sk.prereq_skill_id.is_empty() else ""
		var ml := Label.new()
		ml.text = tag + pre_txt
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
		info.add_child(ml)

		var sel := Button.new()
		sel.text = "SELECT"
		sel.custom_minimum_size = Vector2(72, 30)
		EtheriaAuthTheme.style_secondary_button(sel)
		var sk_ref := sk
		sel.pressed.connect(func() -> void: _select_skill(sk_ref))
		row.add_child(sel)

	if first_in_tier != null:
		_select_skill(first_in_tier)


func _select_skill(sk: SkillData) -> void:
	_selected_skill = sk
	if sk == null:
		return
	if not sk.icon_path.is_empty() and ResourceLoader.exists(sk.icon_path):
		_det_icon.texture = load(sk.icon_path) as Texture2D
	var rank := _stm.get_rank(sk.skill_id) if _stm != null else 0
	_det_name.text = "%s (Rank %d/%d)" % [sk.skill_name, rank, sk.max_rank]
	var req_lv := 40 if sk.job_tier == "second" else (10 if sk.job_tier == "first" else 1)
	var pre_txt := sk.prereq_skill_id.replace("_", " ").capitalize() if not sk.prereq_skill_id.is_empty() else "None"
	var lines: Array[String] = [
		"Job Tier: %s Job (Req. Lv.%d)" % [sk.job_tier.capitalize(), req_lv],
		"Prerequisite: %s" % pre_txt,
		"Type: %s" % ("Passive" if sk.is_passive else sk.kind.capitalize()),
	]
	if not sk.is_passive:
		lines.append("Mana Cost: %d  •  Cooldown: %.1fs" % [sk.mana_cost, sk.cooldown])
		if sk.damage > 0 and _stm != null:
			var cur_r := maxi(rank, 1)
			var cur_pct := _stm.get_rank_multiplier_pct(cur_r)
			var cur_dmg := _stm.get_rank_scaled_damage(sk, cur_r)
			if rank < sk.max_rank:
				var nxt_r := rank + 1
				var nxt_pct := _stm.get_rank_multiplier_pct(nxt_r)
				var nxt_dmg := _stm.get_rank_scaled_damage(sk, nxt_r)
				lines.append("Current Damage: %d%% (%d)  ->  Next Rank: %d%% (%d)" % [cur_pct, cur_dmg, nxt_pct, nxt_dmg])
			else:
				lines.append("Max Damage: %d%% (%d)" % [cur_pct, cur_dmg])
		if sk.heal_amount > 0 and _stm != null:
			var cur_h := _stm.get_rank_scaled_heal(sk, maxi(rank, 1))
			if rank < sk.max_rank:
				var nxt_h := _stm.get_rank_scaled_heal(sk, rank + 1)
				lines.append("Current Heal: +%d HP  ->  Next Rank: +%d HP" % [cur_h, nxt_h])
			else:
				lines.append("Max Heal: +%d HP" % cur_h)
		if sk.buff_duration > 0.0 and _stm != null:
			var cur_d := _stm.get_rank_scaled_duration(sk, maxi(rank, 1))
			if rank < sk.max_rank:
				lines.append("Duration: %.1fs  ->  Next Rank: %.1fs" % [cur_d, _stm.get_rank_scaled_duration(sk, rank + 1)])
	else:
		var cur_b := rank * sk.passive_bonus_per_rank
		var nxt_b := (rank + 1) * sk.passive_bonus_per_rank
		lines.append("Passive Bonus: +%d %s  ->  Next Rank: +%d" % [cur_b, sk.passive_stat.capitalize(), nxt_b])
	_det_meta.text = "\n".join(lines)
	_det_desc.text = sk.description
	if _stm != null:
		var chk := _stm.can_upgrade(sk)
		_upg_btn.disabled = not bool(chk.get("ok", false))
		_upg_btn.text = "UPGRADE (1 SP)" if not _upg_btn.disabled else str(chk.get("reason", "LOCKED"))


func _on_feedback(msg: String, is_err: bool) -> void:
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_err else EtheriaAuthTheme.COL_GOLD_BRIGHT)
