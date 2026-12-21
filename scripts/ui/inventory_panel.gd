class_name InventoryPanel
extends Control
## Redesigned 4-Part MMORPG Inventory & Equipment Panel (Kenney UI Pack 2.0 Dark-Fantasy Theme).
## A. Left: 3D Character Preview (rotate + zoom) + 12 Equipment Slots with real icons & rarity borders
## B. Center: Square-slot Bag Grid + Search + Sort + 11 Category Filters
## C. Right: Rich Item Details + Context Actions (Equip, Unequip, Use, Enhance, Sell/Market)
## D. Bottom: Gold, Capacity, Selected Summary & Feedback

signal enhance_requested(slot_idx: int, equip_slot: String)
signal sell_requested(slot_idx: int, item_id: String)

const EQUIP_SLOTS := [
	{"id": "head", "label": "Head"},
	{"id": "chest", "label": "Chest"},
	{"id": "legs", "label": "Legs"},
	{"id": "hands", "label": "Hands"},
	{"id": "feet", "label": "Feet"},
	{"id": "belt", "label": "Belt"},
	{"id": "cape", "label": "Cape"},
	{"id": "main_hand", "label": "Main Hand"},
	{"id": "off_hand", "label": "Off Hand"},
	{"id": "necklace", "label": "Necklace"},
	{"id": "ring_1", "label": "Left Ring"},
	{"id": "ring_2", "label": "Right Ring"},
	{"id": "wings", "label": "Wings"},
]

const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "weapon", "label": "Weapons"},
	{"id": "armor", "label": "Armor"},
	{"id": "accessory", "label": "Accessories"},
	{"id": "consumable", "label": "Consumables"},
	{"id": "material", "label": "Materials"},
	{"id": "enhancement", "label": "Enhance"},
	{"id": "quest", "label": "Quest"},
	{"id": "pet", "label": "Pets"},
	{"id": "mount", "label": "Mounts"},
	{"id": "cosmetic", "label": "Cosmetics"},
]

var _inv: InventoryManager
var _gold: int = 0
var _selected_slot: int = -1
var _filter_cat: String = "all"
var _search_text: String = ""
var _panel: PanelContainer
var _preview_root: Node3D
var _preview_cam: Camera3D
var _preview_class: String = ""
var _preview_yaw: float = 0.25
var _preview_zoom: float = 2.85
var _search_edit: LineEdit

var _equip_grid: GridContainer
var _stats_label: Label
var _gold_label: Label
var _cap_label: Label
var _inv_grid: GridContainer
var _detail_icon: TextureRect
var _detail_name: Label
var _detail_meta: Label
var _detail_desc: Label
var _detail_compare: Label
var _action_btn: Button
var _enhance_btn: Button
var _sell_btn: Button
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
		_gold_label.text = "Gold: %d G" % _gold


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	KenneyUIBridge.apply_theme(self)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1080, 620), vp_sz)
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	center.add_child(_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(main_vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	main_vbox.add_child(hdr)

	var title := Label.new()
	title.text = "INVENTORY & EQUIPMENT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	_cap_label = Label.new()
	_cap_label.text = "Bag: 0 / 24"
	_cap_label.add_theme_font_size_override("font_size", 13)
	_cap_label.add_theme_color_override("font_color", KenneyUIBridge.COL_SAPPHIRE_MP)
	hdr.add_child(_cap_label)

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0 G"
	_gold_label.add_theme_font_size_override("font_size", 14)
	_gold_label.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	hdr.add_child(_gold_label)

	var sort_btn := Button.new()
	sort_btn.text = "SORT"
	KenneyUIBridge.style_button(sort_btn, "default")
	sort_btn.custom_minimum_size = Vector2(78, 30)
	sort_btn.pressed.connect(func() -> void:
		if _inv != null:
			_inv.sort_inventory()
	)
	hdr.add_child(sort_btn)

	var close_btn := Button.new()
	close_btn.text = "✕ CLOSE (I)"
	KenneyUIBridge.style_button(close_btn, "danger")
	close_btn.custom_minimum_size = Vector2(104, 30)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# 3-Column Body
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	main_vbox.add_child(cols)

	# A. LEFT SECTION — 3D Character Preview + 12 Equipment Slots
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(305, 0)
	left_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	cols.add_child(left_panel)

	var eq_col := VBoxContainer.new()
	eq_col.add_theme_constant_override("separation", 6)
	left_panel.add_child(eq_col)

	var pvc := SubViewportContainer.new()
	pvc.custom_minimum_size = Vector2(280, 185)
	pvc.stretch = true
	eq_col.add_child(pvc)

	var svp := SubViewport.new()
	svp.size = Vector2i(280, 185)
	svp.own_world_3d = true
	svp.transparent_bg = true
	svp.msaa_3d = Viewport.MSAA_2X
	pvc.add_child(svp)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.13, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 0.96)
	env.ambient_light_energy = 0.95
	env_node.environment = env
	svp.add_child(env_node)

	_preview_cam = Camera3D.new()
	svp.add_child(_preview_cam)
	_preview_cam.look_at_from_position(Vector3(0.0, 1.05, _preview_zoom), Vector3(0.0, 0.95, 0.0), Vector3.UP)

	var plight := DirectionalLight3D.new()
	plight.rotation_degrees = Vector3(-35, 35, 0)
	plight.light_energy = 1.45
	svp.add_child(plight)

	_preview_root = Node3D.new()
	svp.add_child(_preview_root)

	var cam_row := HBoxContainer.new()
	cam_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_row.add_theme_constant_override("separation", 6)
	eq_col.add_child(cam_row)
	for cd in [["⟲", -0.45, 0.0], ["⟳", 0.45, 0.0], ["+", 0.0, -0.30], ["-", 0.0, 0.30]]:
		var cb := Button.new()
		cb.text = str(cd[0])
		cb.custom_minimum_size = Vector2(36, 22)
		KenneyUIBridge.style_button(cb, "default")
		var dy: float = float(cd[1])
		var dz: float = float(cd[2])
		cb.pressed.connect(func() -> void: _adjust_preview(dy, dz))
		cam_row.add_child(cb)

	var eq_scroll := ScrollContainer.new()
	eq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eq_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	eq_col.add_child(eq_scroll)

	_equip_grid = GridContainer.new()
	_equip_grid.columns = 2
	_equip_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_grid.add_theme_constant_override("h_separation", 4)
	_equip_grid.add_theme_constant_override("v_separation", 4)
	eq_scroll.add_child(_equip_grid)

	_stats_label = Label.new()
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.add_theme_color_override("font_color", KenneyUIBridge.COL_TEXT_PRIMARY)
	eq_col.add_child(_stats_label)

	# B. CENTER SECTION — Category Filters + Search + Square-Slot Bag Grid
	var bag_col := VBoxContainer.new()
	bag_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_col.add_theme_constant_override("separation", 6)
	cols.add_child(bag_col)

	var filter_scroll := ScrollContainer.new()
	filter_scroll.custom_minimum_size = Vector2(0, 34)
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_col.add_child(filter_scroll)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	filter_scroll.add_child(filter_row)
	for fdef in CATEGORIES:
		var fid := str(fdef["id"])
		var fbtn := Button.new()
		fbtn.text = str(fdef["label"])
		fbtn.custom_minimum_size = Vector2(0, 26)
		fbtn.add_theme_font_size_override("font_size", 11)
		KenneyUIBridge.style_button(fbtn, "gold" if fid == _filter_cat else "default")
		fbtn.pressed.connect(func() -> void: set_filter_category(fid))
		filter_row.add_child(fbtn)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search items by name or category..."
	_search_edit.custom_minimum_size = Vector2(0, 28)
	_search_edit.text_changed.connect(func(txt: String) -> void:
		_search_text = txt.strip_edges().to_lower()
		refresh()
	)
	bag_col.add_child(_search_edit)

	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_col.add_child(bag_scroll)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 6
	_inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_grid.add_theme_constant_override("h_separation", 6)
	_inv_grid.add_theme_constant_override("v_separation", 6)
	bag_scroll.add_child(_inv_grid)

	# C. RIGHT SECTION — Detailed Item Inspector & Actions
	var det_panel := PanelContainer.new()
	det_panel.custom_minimum_size = Vector2(270, 0)
	det_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	cols.add_child(det_panel)

	var det_scroll := ScrollContainer.new()
	det_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	det_panel.add_child(det_scroll)

	var det_vbox := VBoxContainer.new()
	det_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_vbox.add_theme_constant_override("separation", 6)
	det_scroll.add_child(det_vbox)

	var det_hdr := HBoxContainer.new()
	det_hdr.add_theme_constant_override("separation", 8)
	det_vbox.add_child(det_hdr)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(72, 72)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	det_hdr.add_child(_detail_icon)

	_detail_name = Label.new()
	_detail_name.text = "Select an Item"
	_detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.add_theme_font_size_override("font_size", 14)
	_detail_name.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	det_hdr.add_child(_detail_name)

	_detail_meta = Label.new()
	_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_meta.add_theme_font_size_override("font_size", 11)
	_detail_meta.add_theme_color_override("font_color", KenneyUIBridge.COL_SAPPHIRE_MP)
	det_vbox.add_child(_detail_meta)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 12)
	_detail_desc.add_theme_color_override("font_color", KenneyUIBridge.COL_TEXT_PRIMARY)
	det_vbox.add_child(_detail_desc)

	_detail_compare = Label.new()
	_detail_compare.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_compare.add_theme_font_size_override("font_size", 11)
	_detail_compare.add_theme_color_override("font_color", KenneyUIBridge.COL_EMERALD_OK)
	det_vbox.add_child(_detail_compare)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	det_vbox.add_child(act_row)

	_action_btn = Button.new()
	_action_btn.text = "EQUIP"
	_action_btn.visible = false
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.custom_minimum_size = Vector2(0, 32)
	KenneyUIBridge.style_button(_action_btn, "confirm")
	_action_btn.pressed.connect(_on_action_pressed)
	act_row.add_child(_action_btn)

	_enhance_btn = Button.new()
	_enhance_btn.text = "ENHANCE"
	_enhance_btn.visible = false
	_enhance_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enhance_btn.custom_minimum_size = Vector2(0, 32)
	KenneyUIBridge.style_button(_enhance_btn, "gold")
	_enhance_btn.pressed.connect(func() -> void:
		if _selected_slot >= 0:
			enhance_requested.emit(_selected_slot, "")
	)
	act_row.add_child(_enhance_btn)

	_sell_btn = Button.new()
	_sell_btn.text = "LIST ON MARKETPLACE"
	_sell_btn.visible = false
	_sell_btn.custom_minimum_size = Vector2(0, 28)
	KenneyUIBridge.style_button(_sell_btn, "default")
	_sell_btn.pressed.connect(func() -> void:
		if _inv != null and _selected_slot >= 0:
			var entry := _inv.get_slot(_selected_slot)
			if not entry.is_empty():
				sell_requested.emit(_selected_slot, str(entry.get("item_id", "")))
	)
	det_vbox.add_child(_sell_btn)

	# D. BOTTOM SECTION — Feedback Strip
	_feedback_label = Label.new()
	_feedback_label.text = ""
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 12)
	_feedback_label.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	main_vbox.add_child(_feedback_label)


func _adjust_preview(dyaw: float, dzoom: float) -> void:
	_preview_yaw += dyaw
	_preview_zoom = clampf(_preview_zoom + dzoom, 1.8, 4.4)
	if _preview_root != null and _preview_root.get_child_count() > 0:
		var ch := _preview_root.get_child(0) as Node3D
		if ch != null:
			ch.rotation.y = _preview_yaw
	if _preview_cam != null:
		_preview_cam.look_at_from_position(Vector3(0.0, 1.05, _preview_zoom), Vector3(0.0, 0.95, 0.0), Vector3.UP)


func _item_matches_category(item: ItemData, cat: String) -> bool:
	if cat == "all":
		return true
	var c := item.category.to_lower()
	if cat == "enhancement":
		return item.item_id.begins_with("mat_enhance") or item.item_id.begins_with("mat_protect") or item.item_id.begins_with("mat_lucky") or item.item_id.contains("stone")
	return c == cat


func refresh() -> void:
	if _inv == null or _equip_grid == null or _inv_grid == null:
		return

	# Sync 3D preview armor
	if _preview_root != null and _preview_root.get_child_count() > 0:
		var inst := _preview_root.get_child(0) as Node3D
		if inst != null:
			EquipmentAppearanceManager.apply_equipped_appearance(inst, _inv.get_equipped())

	for c in _equip_grid.get_children():
		c.queue_free()
	var equipped := _inv.get_equipped()
	var gw := get_node_or_null("/root/AuthGateway")
	var selected_character: Dictionary = gw.get("selected_character") if gw != null and gw.get("selected_character") is Dictionary else {}
	var wing_asset := str(selected_character.get("equipped_wings", ""))
	for sdef in EQUIP_SLOTS:
		var sname := str(sdef["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142, 46)
		btn.clip_text = true
		var hbox := HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 6
		hbox.offset_right = -6
		hbox.offset_top = 4
		hbox.offset_bottom = -4
		hbox.add_theme_constant_override("separation", 6)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hbox)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(36, 36)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(ico)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)

		if sname == "wings" and not wing_asset.is_empty():
			lbl.text = "Devil Wings"
			btn.tooltip_text = "Wings: Devil Wings (equipped cosmetic)"
			ico.texture = load("res://assets/ui/item_icons/cat_cosmetic.png") as Texture2D
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_stylebox_override("normal", KenneyUIBridge.make_panel_style(true, ItemCatalog.get_rarity_color("legendary")))
			lbl.add_theme_color_override("font_color", ItemCatalog.get_rarity_color("legendary"))
		elif equipped.has(sname):
			var eq_val: Variant = equipped[sname]
			var iid := str(eq_val.get("item_id", "")) if eq_val is Dictionary else str(eq_val)
			var enh := int(eq_val.get("enhancement_level", 0)) if eq_val is Dictionary else 0
			var it := ItemCatalog.get_item(iid)
			var adef := EquipmentAppearanceManager.get_armor_def(iid)
			var nm := str(adef.get("name", it.item_name if it != null else iid))
			var rar := str(adef.get("rarity", it.rarity if it != null else "common")).to_lower()
			var rcol := ItemCatalog.get_rarity_color(rar)
			lbl.text = "%s%s" % [nm.substr(0, 13), (" +%d" % enh) if enh > 0 else ""]
			btn.tooltip_text = "%s: %s%s (Click to Unequip)" % [sdef["label"], nm, (" +%d" % enh) if enh > 0 else ""]
			if it != null and not it.icon_path.is_empty() and ResourceLoader.exists(it.icon_path):
				ico.texture = load(it.icon_path) as Texture2D
			btn.add_theme_stylebox_override("normal", KenneyUIBridge.make_panel_style(true, rcol))
			lbl.add_theme_color_override("font_color", rcol)
			var s_copy := sname
			btn.pressed.connect(func() -> void: _inv.unequip_slot(s_copy))
		else:
			lbl.text = sdef["label"]
			btn.tooltip_text = "%s — Empty Slot" % sdef["label"]
			btn.add_theme_stylebox_override("normal", KenneyUIBridge.make_panel_style(false, Color(0.30, 0.34, 0.44, 0.6)))
			lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_TEXT_MUTED)
		_equip_grid.add_child(btn)

	var stats := _inv.get_computed_stats()
	var tot: Dictionary = stats["total"]
	var bon: Dictionary = stats["bonus"]
	_stats_label.text = "HP: %d (+%d)  |  MP: %d (+%d)\nATK: %d (+%d)  |  DEF: %d (+%d)\nMATK: %d (+%d) | MDEF: %d (+%d)" % [
		int(tot["hp"]), int(bon["hp"]), int(tot["sp"]), int(bon["sp"]),
		int(tot["attack"]), int(bon["attack"]), int(tot["defense"]), int(bon["defense"]),
		int(tot["magic_attack"]), int(bon["magic_attack"]), int(tot["magic_defense"]), int(bon["magic_defense"]),
	]

	for c in _inv_grid.get_children():
		c.queue_free()

	var used := 0
	for i in range(_inv.capacity):
		var entry := _inv.get_slot(i)
		if not entry.is_empty():
			used += 1
		var item := ItemCatalog.get_item(str(entry.get("item_id", ""))) if not entry.is_empty() else null
		if (_filter_cat != "all" or not _search_text.is_empty()) and item == null:
			continue
		if item != null and not _item_matches_category(item, _filter_cat):
			continue
		if item != null and not _search_text.is_empty() and not item.item_name.to_lower().contains(_search_text):
			continue

		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(68, 68)
		var slot_frame := KenneyUIBridge.make_inventory_slot_style(i == _selected_slot)
		if item != null:
			slot_frame.modulate_color = ItemCatalog.get_rarity_color(item.rarity)
		slot_btn.add_theme_stylebox_override("normal", slot_frame)
		slot_btn.add_theme_stylebox_override("hover", KenneyUIBridge.make_inventory_slot_style(false, true))
		if item != null:
			var qty := int(entry.get("quantity", 1))
			var enh := int(entry.get("enhancement_level", 0))
			var slot_ico := TextureRect.new()
			slot_ico.set_anchors_preset(Control.PRESET_FULL_RECT)
			slot_ico.offset_left = 7
			slot_ico.offset_right = -7
			slot_ico.offset_top = 7
			slot_ico.offset_bottom = -7
			slot_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			slot_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			slot_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not item.icon_path.is_empty() and ResourceLoader.exists(item.icon_path):
				slot_ico.texture = load(item.icon_path) as Texture2D
			slot_btn.add_child(slot_ico)

			var badge_txt := ("+%d" % enh) if enh > 0 else ("x%d" % qty if qty > 1 else "")
			if not badge_txt.is_empty():
				var badge_lbl := Label.new()
				badge_lbl.text = badge_txt
				badge_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
				badge_lbl.offset_left = -42
				badge_lbl.offset_right = -4
				badge_lbl.offset_top = -18
				badge_lbl.offset_bottom = -2
				badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				badge_lbl.add_theme_font_size_override("font_size", 11)
				badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45) if enh > 0 else Color.WHITE)
				badge_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
				badge_lbl.add_theme_constant_override("outline_size", 3)
				badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot_btn.add_child(badge_lbl)
			slot_btn.tooltip_text = "%s%s\n%s" % [item.item_name, (" +%d" % enh) if enh > 0 else "", item.rarity.capitalize()]
		var idx_copy := i
		slot_btn.pressed.connect(func() -> void:
			_selected_slot = idx_copy
			_refresh_detail()
			refresh()
		)
		_inv_grid.add_child(slot_btn)

	_cap_label.text = "Bag: %d / %d" % [used, _inv.capacity]
	_refresh_detail()


func _refresh_detail() -> void:
	if _inv == null or _selected_slot < 0:
		_detail_icon.texture = null
		_detail_name.text = "Select an Item"
		_detail_meta.text = ""
		_detail_desc.text = "Click any item in your bag to inspect stats, compare with equipped gear, equip, use, enhance, or list."
		_detail_compare.text = ""
		_action_btn.visible = false
		_enhance_btn.visible = false
		_sell_btn.visible = false
		return

	var entry := _inv.get_slot(_selected_slot)
	if entry.is_empty():
		_selected_slot = -1
		_refresh_detail()
		return

	var item := ItemCatalog.get_item(str(entry["item_id"]))
	if item == null:
		return
	var enh := int(entry.get("enhancement_level", 0))
	_detail_icon.texture = load(item.icon_path) as Texture2D if not item.icon_path.is_empty() and ResourceLoader.exists(item.icon_path) else null
	_detail_name.text = "%s%s" % [item.item_name, (" +%d" % enh) if enh > 0 else ""]
	_detail_name.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(item.rarity))
	var cls_txt := "All Classes" if item.allowed_classes.is_empty() else ", ".join(item.allowed_classes)
	_detail_meta.text = "%s • %s • Lv.%d • %s" % [item.rarity.capitalize(), item.category.capitalize(), item.min_level, cls_txt]
	_detail_desc.text = "%s\n\nStats: %s" % [item.description, item.format_stats_summary()]

	if not item.equip_slot.is_empty():
		_detail_compare.text = "Slot: %s" % item.equip_slot.capitalize()
		_action_btn.text = "EQUIP"
		_action_btn.visible = true
		_enhance_btn.visible = enh < 10
		_sell_btn.visible = true
	elif item.category == "consumable":
		_detail_compare.text = ""
		_action_btn.text = "USE"
		_action_btn.visible = true
		_enhance_btn.visible = false
		_sell_btn.visible = true
	else:
		_detail_compare.text = ""
		_action_btn.visible = false
		_enhance_btn.visible = false
		_sell_btn.visible = true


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
		_feedback_label.add_theme_color_override("font_color", KenneyUIBridge.COL_CRIMSON_HP if is_err else KenneyUIBridge.COL_GOLD_BRIGHT)


func set_filter_category(cat: String) -> void:
	_filter_cat = cat.to_lower()
	refresh()


func open_panel() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1080, 620), get_viewport_rect().size)
	refresh()
	visible = true


func set_preview_class(class_id: String, gender: String = "male", model_variant: String = "") -> void:
	var cid := class_id.to_lower()
	if _preview_root == null:
		return
	var resolved := CharacterModelRegistry.resolve(cid, gender, model_variant)
	var mpath := str(resolved.get("path", ClassCatalog.get_model_path(cid)))
	if mpath.is_empty() or not ResourceLoader.exists(mpath):
		return
	_preview_class = cid
	for c in _preview_root.get_children():
		c.queue_free()
	var scn := load(mpath) as PackedScene
	if scn == null:
		return
	var inst := scn.instantiate() as Node3D
	if inst == null:
		return
	inst.rotation.y = _preview_yaw
	_preview_root.add_child(inst)
	CharacterModelRegistry.apply_modular_head_if_needed(inst, resolved)
	if _inv != null:
		EquipmentAppearanceManager.apply_equipped_appearance(inst, _inv.get_equipped())
	var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap != null and ap.has_animation("Idle"):
		var anim := ap.get_animation("Idle")
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")
