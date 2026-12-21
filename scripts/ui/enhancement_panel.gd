class_name EnhancementPanel
extends Control

## Blacksmith Doran's Equipment Enhancement & Refinement Interface (+0 to +10).


var _inv: InventoryManager
var _quest: QuestManager

var _selected_is_equip: bool = true
var _selected_equip_slot: String = ""
var _selected_bag_slot: int = -1

var _target_list: VBoxContainer
var _item_icon: TextureRect
var _item_name_lbl: Label
var _tier_lbl: Label
var _stat_compare_lbl: Label
var _cost_lbl: Label
var _chance_lbl: Label
var _policy_lbl: Label
var _protect_cb: CheckBox
var _lucky_cb: CheckBox
var _enhance_btn: Button
var _feedback_lbl: Label
var _mat_summary_lbl: Label


func bind_managers(inv: InventoryManager, quest: QuestManager = null) -> void:
	_inv = inv
	_quest = quest
	if _inv != null:
		if not _inv.inventory_changed.is_connected(refresh):
			_inv.inventory_changed.connect(refresh)
		if not _inv.equipment_changed.is_connected(refresh):
			_inv.equipment_changed.connect(refresh)
		if not _inv.enhancement_finished.is_connected(_on_enhancement_finished):
			_inv.enhancement_finished.connect(_on_enhancement_finished)
	refresh()


func _on_enhancement_finished(succeeded: bool, _item_id: String, _new_level: int, message: String) -> void:
	if _feedback_lbl != null:
		_feedback_lbl.text = message
		_feedback_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if succeeded else Color(1.0, 0.55, 0.45))
	if _inv != null:
		refresh()


func select_bag_slot(slot_idx: int) -> void:
	if slot_idx >= 0:
		_selected_is_equip = false
		_selected_bag_slot = slot_idx
		_selected_equip_slot = ""
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 560)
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

	# Header
	var hdr := HBoxContainer.new()
	main_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "BLACKSMITH DORAN'S ANVIL — ENHANCEMENT (+1 to +10)"
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_mat_summary_lbl = Label.new()
	if f_body != null:
		_mat_summary_lbl.add_theme_font_override("font", f_body)
	_mat_summary_lbl.add_theme_font_size_override("font_size", 13)
	_mat_summary_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	hdr.add_child(_mat_summary_lbl)

	var close_btn := Button.new()
	close_btn.text = "X"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Body Split
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	main_vbox.add_child(body)

	# Left: Eligible Gear List
	var left_box := VBoxContainer.new()
	left_box.custom_minimum_size = Vector2(290, 0)
	left_box.add_theme_constant_override("separation", 8)
	body.add_child(left_box)

	var left_hdr := Label.new()
	left_hdr.text = "SELECT EQUIPMENT"
	if f_title != null:
		left_hdr.add_theme_font_override("font", f_title)
	left_hdr.add_theme_font_size_override("font_size", 14)
	left_hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	left_box.add_child(left_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_box.add_child(scroll)

	_target_list = VBoxContainer.new()
	_target_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_target_list)

	# Right: Anvil Workspace
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color(0.04, 0.06, 0.11, 0.90)
	r_sb.border_color = EtheriaAuthTheme.COL_GOLD
	r_sb.set_border_width_all(1)
	r_sb.set_corner_radius_all(8)
	right_panel.add_theme_stylebox_override("panel", r_sb)
	body.add_child(right_panel)

	var r_margin := MarginContainer.new()
	r_margin.add_theme_constant_override("margin_left", 20)
	r_margin.add_theme_constant_override("margin_right", 20)
	r_margin.add_theme_constant_override("margin_top", 18)
	r_margin.add_theme_constant_override("margin_bottom", 18)
	right_panel.add_child(r_margin)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 10)
	r_margin.add_child(r_vbox)

	# Item Header Row
	var item_hdr := HBoxContainer.new()
	item_hdr.add_theme_constant_override("separation", 14)
	r_vbox.add_child(item_hdr)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(72, 72)
	var ib_sb := StyleBoxFlat.new()
	ib_sb.bg_color = Color(0.07, 0.09, 0.16, 1.0)
	ib_sb.border_color = EtheriaAuthTheme.COL_GOLD
	ib_sb.set_border_width_all(2)
	ib_sb.set_corner_radius_all(8)
	icon_box.add_theme_stylebox_override("panel", ib_sb)
	item_hdr.add_child(icon_box)

	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(_item_icon)

	var item_title_col := VBoxContainer.new()
	item_title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	item_hdr.add_child(item_title_col)

	_item_name_lbl = Label.new()
	if f_title != null:
		_item_name_lbl.add_theme_font_override("font", f_title)
	_item_name_lbl.add_theme_font_size_override("font_size", 20)
	item_title_col.add_child(_item_name_lbl)

	_tier_lbl = Label.new()
	if f_body != null:
		_tier_lbl.add_theme_font_override("font", f_body)
	_tier_lbl.add_theme_font_size_override("font_size", 13)
	item_title_col.add_child(_tier_lbl)

	# Stats Comparison
	_stat_compare_lbl = Label.new()
	if f_body != null:
		_stat_compare_lbl.add_theme_font_override("font", f_body)
	_stat_compare_lbl.add_theme_font_size_override("font_size", 14)
	_stat_compare_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	r_vbox.add_child(_stat_compare_lbl)

	var sep := HSeparator.new()
	r_vbox.add_child(sep)

	_cost_lbl = Label.new()
	if f_body != null:
		_cost_lbl.add_theme_font_override("font", f_body)
	_cost_lbl.add_theme_font_size_override("font_size", 14)
	_cost_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	r_vbox.add_child(_cost_lbl)

	_chance_lbl = Label.new()
	if f_body != null:
		_chance_lbl.add_theme_font_override("font", f_body)
	_chance_lbl.add_theme_font_size_override("font_size", 14)
	r_vbox.add_child(_chance_lbl)

	_policy_lbl = Label.new()
	if f_body != null:
		_policy_lbl.add_theme_font_override("font", f_body)
	_policy_lbl.add_theme_font_size_override("font_size", 12)
	_policy_lbl.add_theme_color_override("font_color", Color(0.85, 0.72, 0.55))
	r_vbox.add_child(_policy_lbl)

	# Protection & Lucky Charm Toggles
	var opt_box := VBoxContainer.new()
	opt_box.add_theme_constant_override("separation", 4)
	r_vbox.add_child(opt_box)

	_protect_cb = CheckBox.new()
	_protect_cb.text = "Use Enhancement Protection Stone (Prevents -1 downgrade on fail)"
	_protect_cb.toggled.connect(func(_v: bool) -> void: _refresh_workspace())
	opt_box.add_child(_protect_cb)

	_lucky_cb = CheckBox.new()
	_lucky_cb.text = "Use Lucky Enhancement Charm (+15% Success Rate)"
	_lucky_cb.toggled.connect(func(_v: bool) -> void: _refresh_workspace())
	opt_box.add_child(_lucky_cb)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_vbox.add_child(spacer)

	_enhance_btn = Button.new()
	_enhance_btn.text = "FORGE ENHANCEMENT"
	EtheriaAuthTheme.style_primary_button(_enhance_btn)
	_enhance_btn.custom_minimum_size = Vector2(0, 44)
	_enhance_btn.pressed.connect(_on_enhance_pressed)
	r_vbox.add_child(_enhance_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_lbl.add_theme_font_override("font", f_body)
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	main_vbox.add_child(_feedback_lbl)


func refresh() -> void:
	if _inv == null or _target_list == null:
		return

	var stones := _inv.get_item_count("mat_enhance_stone")
	var prots := _inv.get_item_count("mat_protect_stone")
	var lucks := _inv.get_item_count("mat_lucky_charm")
	var gold := _quest.get_gold() if _quest != null else 0
	_mat_summary_lbl.text = "Stones: %d  •  Protect: %d  •  Lucky: %d  •  Gold: %d" % [stones, prots, lucks, gold]

	for c in _target_list.get_children():
		c.queue_free()

	var first_equip := ""
	var eq := _inv.get_equipped()
	for slot_def in ItemCatalog.EQUIP_SLOTS:
		var sid := str(slot_def["id"])
		var eq_val: Variant = eq.get(sid, null)
		if not (eq_val is Dictionary):
			continue
		var iid := str((eq_val as Dictionary).get("item_id", ""))
		var item := ItemCatalog.get_item(iid)
		if item == null:
			continue
		if first_equip.is_empty():
			first_equip = sid
		var enh := int((eq_val as Dictionary).get("enhancement_level", 0))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.text = "[EQ] %s%s" % [item.item_name, (" +%d" % enh) if enh > 0 else ""]
		btn.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
		var s_copy := sid
		btn.pressed.connect(func() -> void:
			_selected_is_equip = true
			_selected_equip_slot = s_copy
			_selected_bag_slot = -1
			_refresh_workspace()
		)
		_target_list.add_child(btn)

	for i in _inv.capacity:
		var entry := _inv.get_slot(i)
		if entry.is_empty():
			continue
		var item := ItemCatalog.get_item(str(entry.get("item_id", "")))
		if item == null or item.equip_slot.is_empty():
			continue
		var enh := int(entry.get("enhancement_level", 0))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.text = "[BAG] %s%s" % [item.item_name, (" +%d" % enh) if enh > 0 else ""]
		btn.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
		var idx := i
		btn.pressed.connect(func() -> void:
			_selected_is_equip = false
			_selected_bag_slot = idx
			_selected_equip_slot = ""
			_refresh_workspace()
		)
		_target_list.add_child(btn)

	if _selected_is_equip and _selected_equip_slot.is_empty() and not first_equip.is_empty():
		_selected_equip_slot = first_equip

	_refresh_workspace()


func _get_selected_entry() -> Dictionary:
	if _inv == null:
		return {}
	if _selected_is_equip and not _selected_equip_slot.is_empty():
		var eq := _inv.get_equipped()
		var val: Variant = eq.get(_selected_equip_slot, null)
		return val as Dictionary if val is Dictionary else {}
	if not _selected_is_equip and _selected_bag_slot >= 0:
		return _inv.get_slot(_selected_bag_slot)
	return {}


func _refresh_workspace() -> void:
	var entry := _get_selected_entry()
	var item := ItemCatalog.get_item(str(entry.get("item_id", ""))) if not entry.is_empty() else null
	if item == null:
		_item_icon.texture = null
		_item_name_lbl.text = "Select Equipment to Enhance"
		_tier_lbl.text = ""
		_stat_compare_lbl.text = "Equip an item or select gear from your bag."
		_cost_lbl.text = ""
		_chance_lbl.text = ""
		_policy_lbl.text = ""
		_enhance_btn.disabled = true
		return

	var enh := int(entry.get("enhancement_level", 0))
	var tier := EnhancementRules.get_visual_tier(enh)
	_item_icon.texture = load(item.icon_path) as Texture2D if ResourceLoader.exists(item.icon_path) else null
	_item_name_lbl.text = "%s%s  (%s)" % [item.item_name, (" +%d" % enh) if enh > 0 else "", ItemCatalog.get_rarity_label(item.rarity)]
	_item_name_lbl.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
	_tier_lbl.text = "Visual Tier: %s" % str(tier.get("name", "Standard"))
	_tier_lbl.add_theme_color_override("font_color", tier.get("color", Color.WHITE))

	if enh >= EnhancementRules.MAX_ENHANCEMENT:
		var max_stats := EnhancementRules.compute_enhanced_stats(item.stats, enh)
		var lines: Array[String] = ["MAXIMUM ENHANCEMENT REACHED (+10)"]
		for k in max_stats.keys():
			lines.append("%s: +%d" % [str(k).to_upper(), int(max_stats[k])])
		_stat_compare_lbl.text = "\n".join(lines)
		_cost_lbl.text = "Refinement Complete"
		_chance_lbl.text = ""
		_policy_lbl.text = ""
		_enhance_btn.disabled = true
		return

	var next_tier := EnhancementRules.get_next_tier(enh)
	var cur_stats := EnhancementRules.compute_enhanced_stats(item.stats, enh)
	var nxt_stats := EnhancementRules.compute_enhanced_stats(item.stats, enh + 1)
	var slines: Array[String] = ["Enhancement: +%d  ->  +%d" % [enh, enh + 1]]
	for k in cur_stats.keys():
		var cval := int(cur_stats[k])
		var nval := int(nxt_stats.get(k, cval))
		slines.append("%s: +%d  ->  +%d  (+%d)" % [str(k).to_upper(), cval, nval, nval - cval])
	_stat_compare_lbl.text = "\n".join(slines)

	var req_stones := int(next_tier["stones"])
	var req_gold := int(next_tier["gold"])
	var have_stones := _inv.get_item_count("mat_enhance_stone")
	var have_gold := _quest.get_gold() if _quest != null else 999999
	_cost_lbl.text = "Cost: %d Enhancement Stone(s) (Have %d)  •  %d Gold" % [req_stones, have_stones, req_gold]

	var base_rate := int(next_tier["success_pct"])
	var bonus := EnhancementRules.LUCKY_CHARM_BONUS_PCT if _lucky_cb.button_pressed else 0
	var total_rate := mini(100, base_rate + bonus)
	_chance_lbl.text = "Success Rate: %d%%%s" % [total_rate, (" (includes +%d%% Lucky Charm)" % bonus) if bonus > 0 else ""]
	_chance_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if total_rate >= 70 else EtheriaAuthTheme.COL_GOLD_BRIGHT)

	var can_downgrade := bool(next_tier["downgrade_on_fail"])
	if not can_downgrade:
		_policy_lbl.text = "Failure Policy: Safe tier (+0 to +3). Item will NOT downgrade or break."
	elif _protect_cb.button_pressed:
		_policy_lbl.text = "Failure Policy: Protected by Protection Stone. Item will NOT downgrade or break."
	else:
		_policy_lbl.text = "Failure Policy: On fail, enhancement drops by -1 (Destruction disabled)."

	var prot_ok := (not _protect_cb.button_pressed) or _inv.get_item_count("mat_protect_stone") > 0
	var lucky_ok := (not _lucky_cb.button_pressed) or _inv.get_item_count("mat_lucky_charm") > 0
	_enhance_btn.disabled = not (have_stones >= req_stones and have_gold >= req_gold and prot_ok and lucky_ok)


func _on_enhance_pressed() -> void:
	if _inv == null:
		return
	var res := _inv.enhance_item(
		-1 if _selected_is_equip else _selected_bag_slot,
		_selected_equip_slot if _selected_is_equip else "",
		_protect_cb.button_pressed,
		_lucky_cb.button_pressed,
		_quest
	)
	if bool(res.get("pending", false)):
		if _feedback_lbl != null:
			_feedback_lbl.text = str(res.get("message", "Enhancement request sent to server."))
		_enhance_btn.disabled = true
		return
	var ok := bool(res.get("succeeded", false))
	var msg := str(res.get("message", ""))
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if ok else Color(1.0, 0.55, 0.45))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create" if ok else "click")
	refresh()
