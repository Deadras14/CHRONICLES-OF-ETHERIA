class_name MountCollectionPanel
extends Control
## Premium minimalist Mount Collection interface (Phase 49 Addition).
## Tabs: All Mounts, Owned, Unowned, Legendary.

signal panel_closed()

var _mount_mgr: MountManager = null
var _player: PlayerController = null
var _list_vbox: VBoxContainer
var _status_lbl: Label
var _active_tab: String = "all"


func _ready() -> void:
	visible = false
	add_to_group("blocking_ui_modals")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func bind_mount_manager(mgr: MountManager, player: PlayerController = null) -> void:
	_mount_mgr = mgr
	_player = player
	if _mount_mgr != null:
		if not _mount_mgr.mount_collection_changed.is_connected(refresh):
			_mount_mgr.mount_collection_changed.connect(refresh)
		if not _mount_mgr.mount_state_changed.is_connected(_on_mount_state_changed):
			_mount_mgr.mount_state_changed.connect(_on_mount_state_changed)
		if not _mount_mgr.mount_feedback.is_connected(_on_mount_feedback):
			_mount_mgr.mount_feedback.connect(_on_mount_feedback)
	refresh()


func set_player(p: PlayerController) -> void:
	_player = p


func open_panel() -> void:
	refresh()
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_mount_state_changed(_is_mounted: bool, _mid: String) -> void:
	if visible:
		refresh()


func _on_mount_feedback(message: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = message


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 520)
	panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "MOUNT COLLECTION"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(96, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		visible = false
		panel_closed.emit()
	)
	hdr.add_child(close_btn)

	# Tabs: All Mounts, Owned, Unowned, Legendary
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs)
	for tdef in [
		{"id": "all", "label": "All Mounts"},
		{"id": "owned", "label": "Owned"},
		{"id": "unowned", "label": "Unowned"},
		{"id": "legendary", "label": "Legendary"},
	]:
		var tb := Button.new()
		tb.text = str(tdef["label"])
		tb.custom_minimum_size = Vector2(130, 32)
		EtheriaAuthTheme.style_secondary_button(tb)
		var tid := str(tdef["id"])
		tb.pressed.connect(func() -> void:
			_active_tab = tid
			refresh()
		)
		tabs.add_child(tb)

	_status_lbl = Label.new()
	_status_lbl.text = "Free-to-play mount progression — transportation & cosmetics only."
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)


func refresh() -> void:
	if _list_vbox == null:
		return
	for ch in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	var all_mounts := MountCatalog.get_all_mounts()
	var owned_count := 0
	var active_id := _mount_mgr.get_active_mount_id() if _mount_mgr != null else ""
	var is_mounted := _mount_mgr.is_mounted() if _mount_mgr != null else false

	for m in all_mounts:
		var mid := str(m.get("mount_id", ""))
		var rar := str(m.get("rarity", "common"))
		var owned := _mount_mgr != null and _mount_mgr.owns_mount(mid)
		if owned:
			owned_count += 1
		if _active_tab == "owned" and not owned:
			continue
		if _active_tab == "unowned" and owned:
			continue
		if _active_tab == "legendary" and rar != "legendary":
			continue
		_add_mount_card(m, owned, mid == active_id, is_mounted and mid == active_id)

	if _status_lbl != null:
		_status_lbl.text = "Owned: %d / %d  •  Active: %s  •  Transportation & Cosmetics Only" % [
			owned_count, all_mounts.size(),
			str(MountCatalog.get_mount(active_id).get("name", "None")) if not active_id.is_empty() else "None"
		]


func _add_mount_card(m: Dictionary, owned: bool, is_active: bool, is_summoned: bool) -> void:
	var mid := str(m.get("mount_id", ""))
	var rar := str(m.get("rarity", "common"))
	var col := MountCatalog.get_rarity_color(rar)
	var walk_pct := int(round((float(m.get("speed_mult", 1.35)) - 1.0) * 100.0))
	var sprint_pct := int(round((float(m.get("sprint_mult", 1.55)) - 1.0) * 100.0))

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.88)
	sb.border_color = col if owned else Color(0.28, 0.32, 0.42, 0.65)
	sb.set_border_width_all(2 if rar == "legendary" else 1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	_list_vbox.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var title := Label.new()
	var state_tag := " [ACTIVE]" if is_active else (" [OWNED]" if owned else " [LOCKED]")
	title.text = "%s  —  %s%s" % [str(m.get("name", mid)), rar.to_upper(), state_tag]
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", col)
	info.add_child(title)

	var meta := Label.new()
	meta.text = "Speed: +%d%% Walk / +%d%% Sprint  •  Source: %s" % [walk_pct, sprint_pct, str(m.get("acquisition", "Gameplay"))]
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	info.add_child(meta)

	if owned and _mount_mgr != null:
		if not is_active:
			var act_btn := Button.new()
			act_btn.text = "SET ACTIVE"
			act_btn.custom_minimum_size = Vector2(108, 32)
			EtheriaAuthTheme.style_secondary_button(act_btn)
			act_btn.pressed.connect(func() -> void: _mount_mgr.set_active_mount(mid))
			row.add_child(act_btn)
		var sum_btn := Button.new()
		sum_btn.text = "DISMOUNT" if is_summoned else "SUMMON"
		sum_btn.custom_minimum_size = Vector2(108, 32)
		EtheriaAuthTheme.style_primary_button(sum_btn)
		sum_btn.pressed.connect(func() -> void:
			var target_player := _player
			if (target_player == null or not is_instance_valid(target_player)) and is_inside_tree():
				target_player = get_tree().get_first_node_in_group("player") as PlayerController
			if is_summoned:
				_mount_mgr.dismount(target_player, "Dismounted.")
			else:
				_mount_mgr.select_and_summon(target_player, mid)
				visible = false
				panel_closed.emit()
		)
		row.add_child(sum_btn)
	else:
		var lock_lbl := Label.new()
		lock_lbl.text = "LOCKED"
		lock_lbl.custom_minimum_size = Vector2(108, 32)
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_lbl.add_theme_font_size_override("font_size", 12)
		lock_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		row.add_child(lock_lbl)
