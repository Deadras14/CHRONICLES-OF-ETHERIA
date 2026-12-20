class_name CharacterProfilePanel
extends Control
## Premium 3-Column MMORPG Character Profile & Equipment Profile with Live 3D Armor Preview.
## Supports all 12 slots (including Belt & Cape), live 3D armor attachment & +0..+10 VFX,
## Base+Equipment+Enhancement+Set+Buff stat breakdown, and Stat Point allocation.

signal equipment_changed(equipped: Dictionary)
signal stat_allocated(stat_key: String, new_value: int)
signal panel_closed

const SLOT_ORDER := [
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
	{"id": "ring_1", "label": "Ring 1"},
	{"id": "ring_2", "label": "Ring 2"},
]

const RARITY_COLORS := {
	"common": Color(0.75, 0.78, 0.84),
	"uncommon": Color(0.32, 0.88, 0.50),
	"rare": Color(0.28, 0.68, 1.00),
	"epic": Color(0.72, 0.35, 1.00),
	"legendary": Color(1.00, 0.78, 0.22),
}

const CLASS_MODELS := {
	"warrior": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb",
	"mage": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
	"archer": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb",
	"thief": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb",
	"cleric": "res://assets/characters/kaykit_adventurers/Characters/gltf/Barbarian.glb",
}

var _char_data: Dictionary = {
	"name": "Adventurer",
	"title": "Dawn Seeker",
	"class": "warrior",
	"job_name": "Vanguard (Job 1)",
	"base_level": 1,
	"job_level": 1,
	"base_exp": 0,
	"job_exp": 0,
	"guild_name": "Order of Asteria",
	"stat_points": 15,
	"skill_points": 3,
}
var _allocated: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
var _equipped: Dictionary = {}
var _world_player_model: Node3D

var _bg: ColorRect
var _tabs: TabContainer
var _identity_lbl: Label
var _bp_lbl: Label
var _primary_vbox: VBoxContainer
var _combat_vbox: VBoxContainer
var _set_lbl: Label
var _slot_buttons: Dictionary = {}
var _detail_lbl: Label
var _selected_slot: String = "chest"

# 3D Live Preview
var _preview_vp: SubViewport
var _preview_pivot: Node3D
var _preview_model: Node3D
var _preview_cam: Camera3D
var _preview_yaw: float = 0.0
var _preview_zoom: float = 3.2


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func bind_character(char_data: Dictionary, equipped: Dictionary, world_model: Node3D = null) -> void:
	_char_data = char_data.duplicate(true)
	_equipped = equipped.duplicate(true)
	_world_player_model = world_model
	_rebuild_preview_character()
	refresh_all()


func open_profile(tab_idx: int = 0) -> void:
	visible = true
	if _tabs != null:
		_tabs.current_tab = clampi(tab_idx, 0, _tabs.get_tab_count() - 1)
	if _preview_model == null:
		_rebuild_preview_character()
	refresh_all()


func close_profile() -> void:
	visible = false
	panel_closed.emit()


func equip_item(slot_name: String, item_id: String, enhancement_level: int = 0) -> Dictionary:
	var cid := str(_char_data.get("class", "warrior")).to_lower()
	if not EquipmentAppearanceManager.is_class_compatible(item_id, cid):
		return {"ok": false, "message": "Item not compatible with class %s." % cid}
	var def := EquipmentAppearanceManager.get_armor_def(item_id)
	var rarity := str(def.get("rarity", "common"))
	_equipped[slot_name] = {
		"item_id": item_id,
		"enhancement_level": clampi(enhancement_level, 0, 10),
		"rarity": rarity,
	}
	_apply_3d_appearance()
	refresh_all()
	equipment_changed.emit(_equipped.duplicate(true))
	return {"ok": true, "slot": slot_name, "item_id": item_id}


func unequip_slot(slot_name: String) -> void:
	if _equipped.has(slot_name):
		_equipped.erase(slot_name)
		_apply_3d_appearance()
		refresh_all()
		equipment_changed.emit(_equipped.duplicate(true))


func allocate_stat(stat_key: String) -> bool:
	var pts := int(_char_data.get("stat_points", 0))
	if pts <= 0 or not _allocated.has(stat_key):
		return false
	_char_data["stat_points"] = pts - 1
	_allocated[stat_key] = int(_allocated[stat_key]) + 1
	refresh_all()
	stat_allocated.emit(stat_key, int(_allocated[stat_key]))
	return true


func get_preview_model() -> Node3D:
	return _preview_model


func _apply_3d_appearance() -> void:
	if _preview_model != null:
		EquipmentAppearanceManager.apply_equipped_appearance(_preview_model, _equipped)
	if _world_player_model != null and is_instance_valid(_world_player_model):
		EquipmentAppearanceManager.apply_equipped_appearance(_world_player_model, _equipped)


func _rebuild_preview_character() -> void:
	if _preview_pivot == null:
		return
	for ch in _preview_pivot.get_children():
		ch.queue_free()
	var cid := str(_char_data.get("class", "warrior")).to_lower()
	var path := str(CLASS_MODELS.get(cid, CLASS_MODELS["warrior"]))
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			_preview_model = ps.instantiate() as Node3D
			_preview_pivot.add_child(_preview_model)
			_apply_3d_appearance()


func refresh_all() -> void:
	var cid := str(_char_data.get("class", "warrior")).to_lower()
	var lv := int(_char_data.get("base_level", 1))
	var bd := StatBreakdownCalculator.compute_full_breakdown(cid, lv, _allocated, _equipped)

	if _identity_lbl != null:
		_identity_lbl.text = "%s\n«%s»\nClass: %s  |  %s\nBase Lv.%d  •  Job Lv.%d\nGuild: %s\nStat Pts: %d  •  Skill Pts: %d" % [
			str(_char_data.get("name", "Adventurer")),
			str(_char_data.get("title", "Dawn Seeker")),
			cid.capitalize(),
			str(_char_data.get("job_name", "Job 1")),
			lv,
			int(_char_data.get("job_level", 1)),
			str(_char_data.get("guild_name", "None")),
			int(_char_data.get("stat_points", 0)),
			int(_char_data.get("skill_points", 0)),
		]
	if _bp_lbl != null:
		_bp_lbl.text = "BATTLE POWER: %d" % int(bd["battle_power"])

	# Primary stats breakdown + allocation buttons
	if _primary_vbox != null:
		for ch in _primary_vbox.get_children():
			ch.queue_free()
		var p: Dictionary = bd["primary"]
		for k in StatBreakdownCalculator.PRIMARY_KEYS:
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s: %d  (Base %d + Eq %d + Enh %d + Set %d)" % [
				k.to_upper(), int(p["total"][k]), int(p["base"][k]),
				int(p["equipment"][k]), int(p["enhancement"][k]), int(p["set"][k])
			]
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
			row.add_child(lbl)
			var add_btn := Button.new()
			add_btn.text = "+"
			add_btn.custom_minimum_size = Vector2(24, 22)
			add_btn.disabled = int(_char_data.get("stat_points", 0)) <= 0
			var key_copy: String = k
			add_btn.pressed.connect(func() -> void: allocate_stat(key_copy))
			row.add_child(add_btn)
			_primary_vbox.add_child(row)

	# Combat stats
	if _combat_vbox != null:
		for ch in _combat_vbox.get_children():
			ch.queue_free()
		var c: Dictionary = bd["combat"]["total"]
		var lines := [
			"HP: %d   |   Mana: %d" % [int(c["hp"]), int(c["sp"])],
			"Phys ATK: %d   |   Mag ATK: %d" % [int(c["attack"]), int(c["magic_attack"])],
			"Phys DEF: %d   |   Mag DEF: %d" % [int(c["defense"]), int(c["magic_defense"])],
			"Accuracy: %d   |   Evasion: %d" % [int(c["accuracy"]), int(c["evasion"])],
			"Crit Rate: %d%%   |   Crit DMG: %d%%" % [int(c["crit_rate"]), int(c["crit_damage"])],
			"Atk Speed: %d%%   |   Move Spd: %d" % [int(c["attack_speed"]), int(c["move_speed"])],
		]
		for ln in lines:
			var cl := Label.new()
			cl.text = ln
			cl.add_theme_font_size_override("font_size", 11)
			cl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
			_combat_vbox.add_child(cl)

	# Active Set Bonuses
	if _set_lbl != null:
		var sets: Array = bd["active_sets"]
		if sets.is_empty():
			_set_lbl.text = "Set Bonuses: Equip 2+ matching pieces to activate."
		else:
			var parts: Array[String] = []
			for s in sets:
				var unlocked: Array = s["active_bonuses"]
				parts.append("%s (%dpc): %s" % [s["name"], int(s["equipped_count"]), ", ".join(unlocked) if unlocked.size() > 0 else "Need 2pc"])
			_set_lbl.text = "Active Sets: " + " | ".join(parts)

	# Update 12 equipment slot cards
	for sdef in SLOT_ORDER:
		var sid: String = sdef["id"]
		if not _slot_buttons.has(sid):
			continue
		var btn: Button = _slot_buttons[sid]
		if _equipped.has(sid):
			var eq: Dictionary = _equipped[sid]
			var iid := str(eq.get("item_id", ""))
			var enh := int(eq.get("enhancement_level", 0))
			var adef := EquipmentAppearanceManager.get_armor_def(iid)
			var nm := str(adef.get("name", iid))
			var rar := str(eq.get("rarity", adef.get("rarity", "common")))
			var enh_txt := (" +%d" % enh) if enh > 0 else ""
			btn.text = "%s: %s%s" % [sdef["label"], nm.left(18), enh_txt]
			btn.add_theme_color_override("font_color", RARITY_COLORS.get(rar, Color.WHITE))
		else:
			btn.text = "%s: [Empty]" % sdef["label"]
			btn.add_theme_color_override("font_color", Color(0.55, 0.60, 0.70))

	_refresh_selected_slot_detail()


func _refresh_selected_slot_detail() -> void:
	if _detail_lbl == null:
		return
	if not _equipped.has(_selected_slot):
		_detail_lbl.text = "Slot [%s]: Empty. Equip armor to change 3D character appearance." % _selected_slot.to_upper()
		return
	var eq: Dictionary = _equipped[_selected_slot]
	var iid := str(eq.get("item_id", ""))
	var enh := int(eq.get("enhancement_level", 0))
	var adef := EquipmentAppearanceManager.get_armor_def(iid)
	var nm := str(adef.get("name", iid))
	var rar := str(eq.get("rarity", adef.get("rarity", "common"))).to_upper()
	var next_enh := mini(enh + 1, 10)
	_detail_lbl.text = "%s (+%d) [%s]  |  Next: +%d  |  Click Unequip or Enhance below." % [nm, enh, rar, next_enh]


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.03, 0.06, 0.80)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -460
	frame.offset_right = 460
	frame.offset_top = -270
	frame.offset_bottom = 270
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.12, 0.97)
	sb.border_color = Color(0.84, 0.68, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel", sb)
	_bg.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	frame.add_child(root_vb)

	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)
	var title := Label.new()
	title.text = "CHARACTER PROFILE & DYNAMIC EQUIPMENT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.38))
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(close_profile)
	hdr.add_child(close_btn)

	# Main 3-column body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vb.add_child(body)

	# LEFT: Identity + 12 Equipment Slots
	var left_vb := VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(275, 0)
	left_vb.add_theme_constant_override("separation", 6)
	body.add_child(left_vb)

	_identity_lbl = Label.new()
	_identity_lbl.add_theme_font_size_override("font_size", 12)
	_identity_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	left_vb.add_child(_identity_lbl)

	_bp_lbl = Label.new()
	_bp_lbl.add_theme_font_size_override("font_size", 14)
	_bp_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	left_vb.add_child(_bp_lbl)

	var slots_grid := GridContainer.new()
	slots_grid.columns = 2
	slots_grid.add_theme_constant_override("h_separation", 4)
	slots_grid.add_theme_constant_override("v_separation", 4)
	left_vb.add_child(slots_grid)
	for sdef in SLOT_ORDER:
		var sid: String = sdef["id"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(132, 26)
		b.add_theme_font_size_override("font_size", 10)
		b.text = "%s: [Empty]" % sdef["label"]
		b.pressed.connect(func() -> void:
			_selected_slot = sid
			_refresh_selected_slot_detail()
		)
		slots_grid.add_child(b)
		_slot_buttons[sid] = b

	# CENTER: Live 3D Character Preview (SubViewport)
	var center_vb := VBoxContainer.new()
	center_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center_vb)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.gui_input.connect(_on_preview_input)
	center_vb.add_child(vpc)

	_preview_vp = SubViewport.new()
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = false
	_preview_vp.size = Vector2i(280, 360)
	vpc.add_child(_preview_vp)

	var wenv := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.9
	wenv.environment = env
	_preview_vp.add_child(wenv)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-35, 35, 0)
	key_light.light_energy = 1.4
	_preview_vp.add_child(key_light)

	_preview_pivot = Node3D.new()
	_preview_vp.add_child(_preview_pivot)

	_preview_cam = Camera3D.new()
	_preview_cam.position = Vector3(0.0, 1.25, _preview_zoom)
	_preview_vp.add_child(_preview_cam)
	_preview_cam.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	center_vb.add_child(action_row)
	var unequip_btn := Button.new()
	unequip_btn.text = "Unequip Slot"
	unequip_btn.pressed.connect(func() -> void: unequip_slot(_selected_slot))
	action_row.add_child(unequip_btn)
	var enh_btn := Button.new()
	enh_btn.text = "Enhance +1"
	enh_btn.pressed.connect(func() -> void:
		if _equipped.has(_selected_slot):
			var eq: Dictionary = _equipped[_selected_slot]
			var cur := int(eq.get("enhancement_level", 0))
			if cur < 10:
				equip_item(_selected_slot, str(eq["item_id"]), cur + 1)
	)
	action_row.add_child(enh_btn)

	# RIGHT: Stat Breakdown & Combat Stats
	var right_vb := VBoxContainer.new()
	right_vb.custom_minimum_size = Vector2(300, 0)
	right_vb.add_theme_constant_override("separation", 6)
	body.add_child(right_vb)

	var p_hdr := Label.new()
	p_hdr.text = "PRIMARY STATS (BASE + GEAR + ENH + SET)"
	p_hdr.add_theme_font_size_override("font_size", 11)
	p_hdr.add_theme_color_override("font_color", Color(0.98, 0.84, 0.38))
	right_vb.add_child(p_hdr)
	_primary_vbox = VBoxContainer.new()
	right_vb.add_child(_primary_vbox)

	var c_hdr := Label.new()
	c_hdr.text = "COMBAT STATISTICS"
	c_hdr.add_theme_font_size_override("font_size", 11)
	c_hdr.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	right_vb.add_child(c_hdr)
	_combat_vbox = VBoxContainer.new()
	right_vb.add_child(_combat_vbox)

	_set_lbl = Label.new()
	_set_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_lbl.add_theme_font_size_override("font_size", 11)
	_set_lbl.add_theme_color_override("font_color", Color(0.76, 0.56, 1.0))
	right_vb.add_child(_set_lbl)

	_detail_lbl = Label.new()
	_detail_lbl.add_theme_font_size_override("font_size", 11)
	_detail_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98))
	root_vb.add_child(_detail_lbl)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_preview_yaw += (event as InputEventMouseMotion).relative.x * 0.012
		if _preview_pivot != null:
			_preview_pivot.rotation.y = _preview_yaw
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_preview_zoom = clampf(_preview_zoom - 0.25, 1.8, 5.0)
			_preview_cam.position.z = _preview_zoom
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_preview_zoom = clampf(_preview_zoom + 0.25, 1.8, 5.0)
			_preview_cam.position.z = _preview_zoom
