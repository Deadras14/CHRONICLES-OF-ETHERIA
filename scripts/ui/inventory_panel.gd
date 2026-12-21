class_name InventoryPanel
extends Control

## FIELDWARD-styled MMORPG Inventory, Equipment, Stat Summary & Comparison UI.


signal enhance_requested(slot_idx: int, equip_slot: String)

var _inv: InventoryManager
var _gold: int = 0
var _selected_slot: int = -1
var _filter_cat: String = "all"
var _search_text: String = ""
var _panel: PanelContainer
var _preview_root: Node3D
var _preview_class: String = ""
var _search_edit: LineEdit

var _equip_grid: VBoxContainer
var _stats_label: Label
var _gold_label: Label
var _cap_label: Label
var _inv_grid: GridContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_desc: Label
var _detail_compare: Label
var _action_btn: Button
var _enhance_btn: Button
var _feedback_label: Label


func bind_manager(inv: InventoryManager, gold: int = 0) -> void:
	_inv = inv
	_gold = gold
	if _inv != null:
		if not _inv.inventory_changed.is_connected(refresh):
			_inv.inventory_changed.connect(refresh)
		if not _inv.equipment_changed.is_connected(refresh):
			_inv.equipment_changed.connect(refresh)
		if not _inv.inventory_feedback.is_connected(_on_feedback):
			_inv.inventory_feedback.connect(_on_feedback)
	refresh()


func set_gold(g: int) -> void:
	_gold = g
	if _gold_label != null:
		_gold_label.text = "Gold: %d" % _gold


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	KenneyUIBridge.apply_theme(self)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1000, 580), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD))
	center.add_child(_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(main_vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	main_vbox.add_child(hdr)

	var title := Label.new()
	title.text = "INVENTORY & EQUIPMENT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0"
	if f_title != null:
		_gold_label.add_theme_font_override("font", f_title)
	_gold_label.add_theme_font_size_override("font_size", 14)
	_gold_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_gold_label)

	var sort_btn := Button.new()
	sort_btn.text = "SORT"
	EtheriaAuthTheme.style_secondary_button(sort_btn)
	sort_btn.custom_minimum_size = Vector2(88, 34)
	sort_btn.pressed.connect(func() -> void:
		if _inv != null:
			_inv.sort_inventory()
	)
	hdr.add_child(sort_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (I)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(105, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	main_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# 3-Column Content
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main_vbox.add_child(cols)

	# LEFT: 3D Character Preview + Equipment + Stats
	var eq_col := VBoxContainer.new()
	eq_col.custom_minimum_size = Vector2(275, 0)
	eq_col.add_theme_constant_override("separation", 6)
	cols.add_child(eq_col)

	var pvc := SubViewportContainer.new()
	pvc.custom_minimum_size = Vector2(265, 145)
	pvc.stretch = true
	eq_col.add_child(pvc)

	var svp := SubViewport.new()
	svp.size = Vector2i(265, 145)
	svp.own_world_3d = true
	svp.transparent_bg = true
	svp.msaa_3d = Viewport.MSAA_2X
	pvc.add_child(svp)

	var pcam := Camera3D.new()
	svp.add_child(pcam)
	pcam.look_at_from_position(Vector3(0.0, 1.05, 2.75), Vector3(0.0, 0.9, 0.0), Vector3.UP)

	var plight := DirectionalLight3D.new()
	plight.rotation_degrees = Vector3(-35, 35, 0)
	plight.light_energy = 1.6
	svp.add_child(plight)

	_preview_root = Node3D.new()
	svp.add_child(_preview_root)

	var eq_scroll := ScrollContainer.new()
	eq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eq_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	eq_col.add_child(eq_scroll)

	_equip_grid = VBoxContainer.new()
	_equip_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_grid.add_theme_constant_override("separation", 4)
	eq_scroll.add_child(_equip_grid)

	_stats_label = Label.new()
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_stats_label.add_theme_font_override("font", f_body)
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	eq_col.add_child(_stats_label)

	# CENTER: 24-slot Inventory Grid
	var bag_col := VBoxContainer.new()
	bag_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_col.add_theme_constant_override("separation", 6)
	cols.add_child(bag_col)

	_cap_label = Label.new()
	_cap_label.text = "BAG (0 / 24)"
	if f_title != null:
		_cap_label.add_theme_font_override("font", f_title)
	_cap_label.add_theme_font_size_override("font_size", 12)
	_cap_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	bag_col.add_child(_cap_label)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	bag_col.add_child(filter_row)
	for fdef in [
		{"id": "all", "label": "All"},
		{"id": "weapon", "label": "Wpn"},
		{"id": "armor", "label": "Armor"},
		{"id": "accessory", "label": "Acc"},
		{"id": "consumable", "label": "Use"},
		{"id": "material", "label": "Mat"},
	]:
		var fid := str(fdef["id"])
		var fbtn := Button.new()
		fbtn.text = str(fdef["label"])
		fbtn.custom_minimum_size = Vector2(52, 26)
		EtheriaAuthTheme.style_secondary_button(fbtn)
		fbtn.pressed.connect(func() -> void: set_filter_category(fid))
		filter_row.add_child(fbtn)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search items..."
	_search_edit.custom_minimum_size = Vector2(120, 26)
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(txt: String) -> void:
		_search_text = txt.strip_edges().to_lower()
		refresh()
	)
	filter_row.add_child(_search_edit)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 6
	_inv_grid.add_theme_constant_override("h_separation", 6)
	_inv_grid.add_theme_constant_override("v_separation", 6)
	bag_col.add_child(_inv_grid)

	# RIGHT: Item Detail + Comparison
	var det_panel := PanelContainer.new()
	det_panel.custom_minimum_size = Vector2(265, 0)
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color(0.06, 0.08, 0.14, 0.85)
	d_sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	d_sb.set_border_width_all(1)
	d_sb.set_corner_radius_all(6)
	d_sb.set_content_margin_all(10)
	det_panel.add_theme_stylebox_override("panel", d_sb)
	cols.add_child(det_panel)

	var det_vbox := VBoxContainer.new()
	det_vbox.add_theme_constant_override("separation", 6)
	det_panel.add_child(det_vbox)

	_detail_name = Label.new()
	_detail_name.text = "Select an Item"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		_detail_name.add_theme_font_override("font", f_title)
	_detail_name.add_theme_font_size_override("font_size", 14)
	_detail_name.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	det_vbox.add_child(_detail_name)

	_detail_meta = Label.new()
	_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_detail_meta.add_theme_font_override("font", f_body)
	_detail_meta.add_theme_font_size_override("font_size", 12)
	_detail_meta.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	det_vbox.add_child(_detail_meta)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_detail_desc.add_theme_font_override("font", f_body)
	_detail_desc.add_theme_font_size_override("font_size", 12)
	det_vbox.add_child(_detail_desc)

	_detail_compare = Label.new()
	_detail_compare.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_detail_compare.add_theme_font_override("font", f_body)
	_detail_compare.add_theme_font_size_override("font_size", 12)
	_detail_compare.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	det_vbox.add_child(_detail_compare)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_vbox.add_child(spacer)

	_action_btn = Button.new()
	_action_btn.text = "EQUIP / USE"
	_action_btn.visible = false
	EtheriaAuthTheme.style_primary_button(_action_btn)
	_action_btn.custom_minimum_size = Vector2(0, 40)
	_action_btn.pressed.connect(_on_action_pressed)
	det_vbox.add_child(_action_btn)

	_enhance_btn = Button.new()
	_enhance_btn.text = "ENHANCE FORGE (K)"
	_enhance_btn.visible = false
	EtheriaAuthTheme.style_secondary_button(_enhance_btn)
	_enhance_btn.custom_minimum_size = Vector2(0, 36)
	_enhance_btn.pressed.connect(func() -> void: enhance_requested.emit(_selected_slot, ""))
	det_vbox.add_child(_enhance_btn)

	_feedback_label = Label.new()
	_feedback_label.text = ""
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_label.add_theme_font_override("font", f_body)
	_feedback_label.add_theme_font_size_override("font_size", 13)
	_feedback_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	main_vbox.add_child(_feedback_label)


func refresh() -> void:
	if _inv == null or _equip_grid == null or _inv_grid == null:
		return

	# 1. Equipment Slots
	for c in _equip_grid.get_children():
		c.queue_free()
	var eq := _inv.get_equipped()
	for slot_def in ItemCatalog.EQUIP_SLOTS:
		var sid := str(slot_def["id"])
		var label := str(slot_def["label"])
		var eq_val: Variant = eq.get(sid, null)
		var iid := str(eq_val.get("item_id", "")) if eq_val is Dictionary else (str(eq_val) if eq_val != null else "")
		var enh_lvl := int(eq_val.get("enhancement_level", 0)) if eq_val is Dictionary else 0
		var item := ItemCatalog.get_item(iid) if not iid.is_empty() else null
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 32)
		EtheriaAuthTheme.style_secondary_button(btn)
		if item != null:
			var enh_suffix := (" +%d" % enh_lvl) if enh_lvl > 0 else ""
			btn.text = "%s: %s%s" % [label, item.item_name, enh_suffix]
			btn.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
			if ResourceLoader.exists(item.icon_path):
				btn.icon = load(item.icon_path) as Texture2D
				btn.expand_icon = true
			var s_copy := sid
			btn.pressed.connect(func() -> void: _inv.unequip_slot(s_copy))
		else:
			btn.text = "%s: [Empty]" % label
			btn.disabled = true
		_equip_grid.add_child(btn)

	# 2. Stats
	var stats := _inv.get_computed_stats()
	var tot: Dictionary = stats["total"]
	var bon: Dictionary = stats["bonus"]
	_stats_label.text = (
		"HP: %d (+%d)  •  SP: %d (+%d)\n"
		+ "ATK: %d (+%d)  •  DEF: %d (+%d)\n"
		+ "MATK: %d (+%d)  •  MDEF: %d (+%d)\n"
		+ "CRIT: %d%%  •  SPD: %d"
	) % [
		tot["hp"], bon["hp"], tot["sp"], bon["sp"],
		tot["attack"], bon["attack"], tot["defense"], bon["defense"],
		tot["magic_attack"], bon["magic_attack"], tot["magic_defense"], bon["magic_defense"],
		tot["crit_rate"], tot["move_speed"]
	]

	# 3. Inventory Grid
	for c in _inv_grid.get_children():
		c.queue_free()
	_cap_label.text = "BAG (%d / %d)" % [_inv.get_used_slot_count(), _inv.capacity]

	for i in _inv.capacity:
		var entry := _inv.get_slot(i)
		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(64, 64)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.07, 0.13, 0.92)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)

		var item := ItemCatalog.get_item(str(entry.get("item_id", ""))) if not entry.is_empty() else null
		if item != null:
			if _filter_cat != "all" and item.category.to_lower() != _filter_cat:
				continue
			if not _search_text.is_empty() and not item.item_name.to_lower().contains(_search_text):
				continue
			sb.border_color = EtheriaAuthTheme.COL_GOLD_BRIGHT if i == _selected_slot else ItemCatalog.get_rarity_color(item.rarity)
		else:
			if _filter_cat != "all" or not _search_text.is_empty():
				continue
			sb.border_color = Color(0.22, 0.28, 0.40, 0.55)
		slot_panel.add_theme_stylebox_override("panel", sb)
		_inv_grid.add_child(slot_panel)

		if item != null:
			var icon := TextureRect.new()
			icon.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if ResourceLoader.exists(item.icon_path):
				icon.texture = load(item.icon_path) as Texture2D
			slot_panel.add_child(icon)

			var qty := int(entry.get("quantity", 1))
			if qty > 1:
				var qlbl := Label.new()
				qlbl.text = str(qty)
				qlbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
				qlbl.offset_left = -24
				qlbl.offset_top = -18
				qlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				qlbl.add_theme_font_size_override("font_size", 12)
				qlbl.add_theme_color_override("font_outline_color", Color.BLACK)
				qlbl.add_theme_constant_override("outline_size", 3)
				slot_panel.add_child(qlbl)

			var enh_bag := int(entry.get("enhancement_level", 0))
			if enh_bag > 0:
				var elbl := Label.new()
				elbl.text = "+%d" % enh_bag
				elbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
				elbl.offset_left = 4
				elbl.offset_top = 2
				elbl.add_theme_font_size_override("font_size", 11)
				elbl.add_theme_color_override("font_color", EnhancementRules.get_visual_tier(enh_bag).get("color", EtheriaAuthTheme.COL_GOLD_BRIGHT))
				elbl.add_theme_color_override("font_outline_color", Color.BLACK)
				elbl.add_theme_constant_override("outline_size", 3)
				slot_panel.add_child(elbl)

			var btn := Button.new()
			btn.flat = true
			btn.set_anchors_preset(Control.PRESET_FULL_RECT)
			var idx := i
			btn.pressed.connect(func() -> void:
				_selected_slot = idx
				refresh()
			)
			slot_panel.add_child(btn)

	_refresh_detail()


func _refresh_detail() -> void:
	var entry := _inv.get_slot(_selected_slot) if _inv != null and _selected_slot >= 0 else {}
	var item := ItemCatalog.get_item(str(entry.get("item_id", ""))) if not entry.is_empty() else null
	if item == null:
		_detail_name.text = "Select an Item"
		_detail_meta.text = ""
		_detail_desc.text = "Click an inventory item to inspect details, compare stats, equip, or use."
		_detail_compare.text = ""
		_action_btn.visible = false
		return

	var enh_lvl := int(entry.get("enhancement_level", 0))
	_detail_name.text = item.item_name + ((" +%d" % enh_lvl) if enh_lvl > 0 else "")
	_detail_name.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
	var cls_txt := "All Classes" if item.allowed_classes.is_empty() else ", ".join(item.allowed_classes).capitalize()
	_detail_meta.text = "%s %s  •  Lv. %d+\nClasses: %s" % [ItemCatalog.get_rarity_label(item.rarity), item.category.capitalize(), item.min_level, cls_txt]
	_detail_desc.text = item.description

	if not item.equip_slot.is_empty():
		var eq := _inv.get_equipped()
		var cur_val_entry: Variant = eq.get(item.equip_slot, null)
		var cur_id := str(cur_val_entry.get("item_id", "")) if cur_val_entry is Dictionary else (str(cur_val_entry) if cur_val_entry != null else "")
		var cur_enh := int(cur_val_entry.get("enhancement_level", 0)) if cur_val_entry is Dictionary else 0
		var cur_item := ItemCatalog.get_item(cur_id) if not cur_id.is_empty() else null
		var eff_stats := EnhancementRules.compute_enhanced_stats(item.stats, enh_lvl)
		var cur_eff_stats := EnhancementRules.compute_enhanced_stats(cur_item.stats, cur_enh) if cur_item != null else {}
		var lines: Array[String] = ["Slot: %s" % item.equip_slot.replace("_", " ").capitalize()]
		for k in eff_stats.keys():
			var val := int(eff_stats[k])
			var cur_val := int(cur_eff_stats.get(k, 0)) if cur_item != null else 0
			var diff := val - cur_val
			var dstr := (" (+%d)" % diff) if diff > 0 else ((" (%d)" % diff) if diff < 0 else " (±0)")
			lines.append("%s: +%d%s" % [str(k).to_upper(), val, dstr if cur_item != null else ""])
		_detail_compare.text = "\n".join(lines)
		_action_btn.text = "EQUIP"
		_action_btn.visible = true
		if _enhance_btn != null:
			_enhance_btn.visible = true
	elif item.category == "consumable":
		_detail_compare.text = ""
		_action_btn.text = "USE"
		_action_btn.visible = true
		if _enhance_btn != null:
			_enhance_btn.visible = false
	else:
		_detail_compare.text = ""
		_action_btn.visible = false
		if _enhance_btn != null:
			_enhance_btn.visible = false


func _on_action_pressed() -> void:
	if _inv == null or _selected_slot < 0:
		return
	var entry := _inv.get_slot(_selected_slot)
	var item := ItemCatalog.get_item(str(entry.get("item_id", ""))) if not entry.is_empty() else null
	if item == null:
		return
	if not item.equip_slot.is_empty():
		_inv.equip_from_slot(_selected_slot)
	elif item.category == "consumable":
		_inv.use_consumable(_selected_slot)


func _on_feedback(msg: String, is_err: bool) -> void:
	if _feedback_label != null:
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_err else EtheriaAuthTheme.COL_GOLD_BRIGHT)


func set_filter_category(cat: String) -> void:
	_filter_cat = cat.to_lower()
	refresh()


func open_panel() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1000, 580), get_viewport_rect().size)
	if _inv != null and _preview_root != null and _preview_root.get_child_count() > 0:
		var inst := _preview_root.get_child(0) as Node3D
		if inst != null:
			EquipmentAppearanceManager.apply_equipped_appearance(inst, _inv.get_equipped())
	refresh()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func set_preview_class(class_id: String) -> void:
	var cid := class_id.to_lower()
	if _preview_root == null or cid == _preview_class:
		return
	_preview_class = cid
	for c in _preview_root.get_children():
		c.queue_free()
	var mpath := ClassCatalog.get_model_path(cid)
	if mpath.is_empty() or not ResourceLoader.exists(mpath):
		return
	var scn := load(mpath) as PackedScene
	if scn == null:
		return
	var inst := scn.instantiate() as Node3D
	if inst == null:
		return
	inst.rotation.y = deg_to_rad(18.0)
	_preview_root.add_child(inst)
	if _inv != null:
		EquipmentAppearanceManager.apply_equipped_appearance(inst, _inv.get_equipped())
	var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap != null and ap.has_animation("Idle"):
		var anim := ap.get_animation("Idle")
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")
