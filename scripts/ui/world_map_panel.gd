class_name WorldMapPanel
extends Control
## Interactive MMORPG World Map displaying the 10-region Etheria continent
## (marking unreleased regions as Undiscovered / Coming Later) and live Asteria &
## First Frontier markers (player, NPCs, Save Point, Dungeon Entrance, Party).

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const WORLD_MARKERS: Array[Dictionary] = [
	{"label": "Asteria Sanctuary (Save Point)", "pos": Vector3(0, 0, 0), "color": Color(0.35, 0.85, 1.0), "kind": "save"},
	{"label": "Grand Elder Aurelion", "pos": Vector3(0, 0, -6.5), "color": Color(0.96, 0.82, 0.36), "kind": "npc"},
	{"label": "Guard Captain Rhea", "pos": Vector3(-2.6, 0, 14.5), "color": Color(0.96, 0.82, 0.36), "kind": "npc"},
	{"label": "Scholar Eldrin", "pos": Vector3(4.2, 0, -4.8), "color": Color(0.96, 0.82, 0.36), "kind": "npc"},
	{"label": "Blacksmith Doran", "pos": Vector3(8.0, 0, 9.8), "color": Color(0.96, 0.82, 0.36), "kind": "npc"},
	{"label": "The Forgotten Catacombs (Lv. 5)", "pos": Vector3(-22.0, 0, -34.0), "color": Color(0.92, 0.32, 0.42), "kind": "dungeon"},
	{"label": "Ancient Core Inscription", "pos": Vector3(-6.5, 0, -26.0), "color": Color(0.68, 0.48, 0.98), "kind": "lore"},
]

var _panel: PanelContainer
var _player: PlayerController
var _social: SocialManager
var _map_canvas: Control
var _player_dot: ColorRect
var _coords_lbl: Label
var _regions_vbox: VBoxContainer
var _party_dots: Array[ColorRect] = []
var _event_dot: ColorRect
var _boss_dot: ColorRect
var _discovered_landmarks: Dictionary = {} # id -> {label, pos, dot}


func bind_context(player: PlayerController, social: SocialManager = null) -> void:
	_player = player
	_social = social


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(920, 540), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "WORLD MAP OF ETHERIA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	_coords_lbl = Label.new()
	_coords_lbl.text = "Region: Asteria & First Frontier"
	if f_body != null:
		_coords_lbl.add_theme_font_override("font", f_body)
	_coords_lbl.add_theme_font_size_override("font_size", 13)
	_coords_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	hdr.add_child(_coords_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (M)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(105, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 14)
	vbox.add_child(hbox)

	# LEFT: Interactive Local Region Map
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.04, 0.07, 0.14, 0.96)
	msb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	msb.set_border_width_all(1)
	msb.set_corner_radius_all(8)
	map_frame.add_theme_stylebox_override("panel", msb)
	hbox.add_child(map_frame)

	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(440, 380)
	_map_canvas.clip_contents = true
	map_frame.add_child(_map_canvas)

	# Asteria town square footprint
	var town_rect := ColorRect.new()
	town_rect.color = Color(0.75, 0.62, 0.38, 0.22)
	town_rect.size = Vector2(140, 140)
	town_rect.position = Vector2(160, 170)
	_map_canvas.add_child(town_rect)

	var town_lbl := Label.new()
	town_lbl.text = "TOWN OF ASTERIA"
	town_lbl.position = Vector2(170, 175)
	town_lbl.add_theme_font_size_override("font_size", 11)
	town_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	_map_canvas.add_child(town_lbl)

	for mk in WORLD_MARKERS:
		var mdot := ColorRect.new()
		mdot.color = mk["color"]
		mdot.size = Vector2(10, 10)
		mdot.position = _world_to_map(mk["pos"]) - Vector2(5, 5)
		mdot.tooltip_text = str(mk["label"])
		_map_canvas.add_child(mdot)

		var mlbl := Label.new()
		mlbl.text = str(mk["label"]).split("(")[0].strip_edges()
		mlbl.position = mdot.position + Vector2(12, -4)
		mlbl.add_theme_font_size_override("font_size", 10)
		mlbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.9))
		_map_canvas.add_child(mlbl)

	_player_dot = ColorRect.new()
	_player_dot.color = Color(0.25, 0.95, 1.0)
	_player_dot.size = Vector2(12, 12)
	_map_canvas.add_child(_player_dot)

	_event_dot = ColorRect.new()
	_event_dot.color = Color(0.75, 0.45, 1.0)
	_event_dot.size = Vector2(12, 12)
	_event_dot.visible = false
	_event_dot.tooltip_text = "Active Public Event"
	_map_canvas.add_child(_event_dot)

	_boss_dot = ColorRect.new()
	_boss_dot.color = Color(1.0, 0.25, 0.35)
	_boss_dot.size = Vector2(14, 14)
	_boss_dot.visible = false
	_boss_dot.tooltip_text = "World Boss: The Void Titan"
	_map_canvas.add_child(_boss_dot)

	# RIGHT: 10-Region Continent Overview
	var right_scroll := ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(360, 0)
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hbox.add_child(right_scroll)

	_regions_vbox = VBoxContainer.new()
	_regions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions_vbox.add_theme_constant_override("separation", 6)
	right_scroll.add_child(_regions_vbox)

	for ch in StoryCatalog.CHAPTERS:
		var impl := bool(ch.get("implemented", false))
		var card := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.07, 0.10, 0.18, 0.92) if impl else Color(0.045, 0.055, 0.10, 0.65)
		csb.border_color = EtheriaAuthTheme.COL_GOLD_DIM if impl else Color(0.3, 0.34, 0.45, 0.35)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(6)
		csb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", csb)
		_regions_vbox.add_child(card)

		var rl := Label.new()
		var state_txt := "PLAYABLE (Lv. %s)" % str(ch["bracket"]) if impl else "UNDISCOVERED • COMING LATER (Lv. %s)" % str(ch["bracket"])
		rl.text = "%s\n%s" % [str(ch["region"]), state_txt]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if f_body != null:
			rl.add_theme_font_override("font", f_body)
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if impl else EtheriaAuthTheme.COL_TEXT_MUTED)
		card.add_child(rl)


func open_map() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(920, 540), get_viewport_rect().size)
	refresh_markers()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func refresh_markers() -> void:
	if _player != null and is_instance_valid(_player) and _player_dot != null:
		var p := _player.global_position
		_player_dot.position = _world_to_map(p) - Vector2(6, 6)
		if _coords_lbl != null:
			_coords_lbl.text = "Asteria & First Frontier • Pos: (%.0f, %.0f)" % [p.x, p.z]


func set_active_event_marker(active: bool, pos: Vector3 = Vector3.ZERO, title: String = "") -> void:
	if _event_dot == null:
		return
	_event_dot.visible = active
	if active:
		_event_dot.position = _world_to_map(pos) - Vector2(6, 6)
		_event_dot.tooltip_text = "Public Event: %s" % title


func set_world_boss_marker(active: bool, pos: Vector3 = Vector3.ZERO) -> void:
	if _boss_dot == null:
		return
	_boss_dot.visible = active
	if active:
		_boss_dot.position = _world_to_map(pos) - Vector2(7, 7)


func discover_landmark(landmark_id: String, label: String, pos: Vector3) -> void:
	if _discovered_landmarks.has(landmark_id) or _map_canvas == null:
		return
	var dot := ColorRect.new()
	dot.color = Color(0.38, 0.94, 0.62)
	dot.size = Vector2(10, 10)
	dot.position = _world_to_map(pos) - Vector2(5, 5)
	dot.tooltip_text = label
	_map_canvas.add_child(dot)
	_discovered_landmarks[landmark_id] = {"label": label, "pos": pos, "dot": dot}


func get_discovered_landmark_count() -> int:
	return _discovered_landmarks.size()


func _world_to_map(pos: Vector3) -> Vector2:
	# Map world X [-45..45] and Z [-55..35] onto 440x380 canvas
	var nx := clampf((pos.x + 45.0) / 90.0, 0.04, 0.96)
	var nz := clampf((pos.z + 55.0) / 90.0, 0.04, 0.96)
	return Vector2(nx * 440.0, nz * 380.0)
