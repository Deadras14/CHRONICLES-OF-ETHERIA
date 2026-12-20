class_name WorldHud
extends CanvasLayer

## FIELDWARD-styled in-game MMORPG World HUD displaying real character data,
## location banner, minimap position indicator, and Return to Character Selection.

signal return_to_characters_requested()

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const CLASS_ICONS := {
	"warrior": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/sword.png",
	"mage": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/gem.png",
	"archer": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/ring.png",
	"thief": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/frost.png",
	"cleric": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/potion_red.png",
}

var _player: PlayerController
var _name_label: Label
var _meta_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _exp_bar: ProgressBar
var _exp_label: Label
var _class_icon: TextureRect
var _location_label: Label
var _minimap_dot: ColorRect
var _coords_label: Label
var _status_label: Label


func _ready() -> void:
	layer = 12
	_build_ui()


func _process(_delta: float) -> void:
	if _player != null and is_instance_valid(_player) and _minimap_dot != null:
		var p := _player.global_position
		var nx := clampf((p.x + 62.0) / 124.0, 0.04, 0.96)
		var nz := clampf((p.z + 62.0) / 124.0, 0.04, 0.96)
		_minimap_dot.position = Vector2(nx * 136.0 - 4.0, nz * 136.0 - 4.0)
		if _coords_label != null:
			_coords_label.text = "Pos: (%.0f, %.0f)" % [p.x, p.z]


func bind_world_state(player: PlayerController, char_data: Dictionary, location_name: String, status_text: String) -> void:
	_player = player
	var f_name := str(char_data.get("name", player.get_display_name() if player != null else "Adventurer"))
	var lv := maxi(int(char_data.get("level", player.get_character_level() if player != null else 1)), 1)
	var cid := str(char_data.get("class_id", "warrior")).to_lower()
	var cdef := ClassCatalog.get_class_def(cid)
	var cname := str(cdef.get("display_name", player.get_character_class() if player != null else cid.capitalize()))
	var exp_val := maxi(int(char_data.get("experience", 0)), 0)
	var next_exp := lv * 1000

	if _name_label != null:
		_name_label.text = f_name
	if _meta_label != null:
		_meta_label.text = "Lv. %d  •  %s" % [lv, cname]
	if _class_icon != null and CLASS_ICONS.has(cid) and ResourceLoader.exists(CLASS_ICONS[cid]):
		_class_icon.texture = load(CLASS_ICONS[cid]) as Texture2D
	if _exp_bar != null:
		_exp_bar.max_value = maxi(next_exp, 1)
		_exp_bar.value = exp_val % maxi(next_exp, 1)
	if _exp_label != null:
		_exp_label.text = "EXP: %d" % exp_val
	if _location_label != null:
		_location_label.text = location_name
	if _status_label != null:
		_status_label.text = status_text

	if _player != null:
		if not _player.vitals_changed.is_connected(_on_vitals_changed):
			_player.vitals_changed.connect(_on_vitals_changed)
		_on_vitals_changed(_player.get_hit_points(), _player.get_max_hit_points(), _player.get_skill_points(), _player.get_max_skill_points())


func _on_vitals_changed(hp: int, max_hp: int, _sp: int, _max_sp: int) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = maxi(max_hp, 1)
		_hp_bar.value = hp
	if _hp_label != null:
		_hp_label.text = "HP: %d / %d" % [hp, max_hp]


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Top-left: Character Frame
	var tl_panel := PanelContainer.new()
	tl_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_panel.offset_left = 18
	tl_panel.offset_top = 16
	tl_panel.offset_right = 335
	tl_panel.offset_bottom = 148
	tl_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(tl_panel)

	var tl_hbox := HBoxContainer.new()
	tl_hbox.add_theme_constant_override("separation", 10)
	tl_panel.add_child(tl_hbox)

	_class_icon = TextureRect.new()
	_class_icon.custom_minimum_size = Vector2(46, 46)
	_class_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_class_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_class_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl_hbox.add_child(_class_icon)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_vbox.add_theme_constant_override("separation", 4)
	tl_hbox.add_child(tl_vbox)

	_name_label = Label.new()
	_name_label.text = "Adventurer"
	if f_title != null:
		_name_label.add_theme_font_override("font", f_title)
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	tl_vbox.add_child(_name_label)

	_meta_label = Label.new()
	_meta_label.text = "Lv. 1  •  Warrior"
	if f_body != null:
		_meta_label.add_theme_font_override("font", f_body)
	_meta_label.add_theme_font_size_override("font_size", 13)
	_meta_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	tl_vbox.add_child(_meta_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	tl_vbox.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "HP: 100 / 100"
	if f_body != null:
		_hp_label.add_theme_font_override("font", f_body)
	_hp_label.add_theme_font_size_override("font_size", 12)
	tl_vbox.add_child(_hp_label)

	_exp_bar = ProgressBar.new()
	_exp_bar.show_percentage = false
	_exp_bar.custom_minimum_size = Vector2(0, 10)
	tl_vbox.add_child(_exp_bar)

	_exp_label = Label.new()
	_exp_label.text = "EXP: 0"
	if f_body != null:
		_exp_label.add_theme_font_override("font", f_body)
	_exp_label.add_theme_font_size_override("font_size", 11)
	_exp_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	tl_vbox.add_child(_exp_label)

	# Top-right: Location + Minimap + Return Button
	var tr_vbox := VBoxContainer.new()
	tr_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_vbox.offset_left = -260
	tr_vbox.offset_top = 16
	tr_vbox.offset_right = -18
	tr_vbox.offset_bottom = 260
	tr_vbox.add_theme_constant_override("separation", 8)
	root.add_child(tr_vbox)

	var loc_panel := PanelContainer.new()
	loc_panel.add_theme_stylebox_override("panel", _panel_style())
	tr_vbox.add_child(loc_panel)

	var loc_box := VBoxContainer.new()
	loc_box.add_theme_constant_override("separation", 4)
	loc_panel.add_child(loc_box)

	_location_label = Label.new()
	_location_label.text = "Etheria — Town of Asteria"
	_location_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		_location_label.add_theme_font_override("font", f_title)
	_location_label.add_theme_font_size_override("font_size", 12)
	_location_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	loc_box.add_child(_location_label)

	_status_label = Label.new()
	_status_label.text = "Local Exploration"
	if f_body != null:
		_status_label.add_theme_font_override("font", f_body)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	loc_box.add_child(_status_label)

	var map_bg := ColorRect.new()
	map_bg.color = Color(0.06, 0.10, 0.18, 0.95)
	map_bg.custom_minimum_size = Vector2(136, 136)
	map_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	loc_box.add_child(map_bg)

	# Town square marker in minimap center
	var town_mark := ColorRect.new()
	town_mark.color = Color(0.84, 0.70, 0.42, 0.35)
	town_mark.size = Vector2(30, 30)
	town_mark.position = Vector2(53, 53)
	map_bg.add_child(town_mark)

	_minimap_dot = ColorRect.new()
	_minimap_dot.color = Color(0.32, 0.92, 1.0, 1.0)
	_minimap_dot.size = Vector2(8, 8)
	_minimap_dot.position = Vector2(64, 64)
	map_bg.add_child(_minimap_dot)

	_coords_label = Label.new()
	_coords_label.text = "Pos: (0, 11)"
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_coords_label.add_theme_font_override("font", f_body)
	_coords_label.add_theme_font_size_override("font_size", 11)
	loc_box.add_child(_coords_label)

	var ret_btn := Button.new()
	ret_btn.text = "CHARACTER SELECT"
	EtheriaAuthTheme.style_secondary_button(ret_btn)
	ret_btn.custom_minimum_size = Vector2(220, 38)
	ret_btn.pressed.connect(func() -> void: return_to_characters_requested.emit())
	tr_vbox.add_child(ret_btn)


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.14, 0.85)
	sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb
