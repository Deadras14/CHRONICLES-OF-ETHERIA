extends CanvasLayer

const PreviewStageScene := preload("res://scenes/characters/character_preview_stage.tscn")

const CREATION_SCENE_PATH := "res://scenes/characters/character_creation_screen.tscn"
const SERVER_SELECT_SCENE_PATH := "res://scenes/ui/login/server_selection_screen.tscn"
const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const TRIAL_ARENA_SCENE_PATH := "res://scenes/class_trial_arena/class_trial_arena.tscn"

const CLASS_CRESTS := {
	"warrior": {"code": "WAR", "color": Color(0.86, 0.62, 0.30, 1.0)},
	"mage": {"code": "MAG", "color": Color(0.42, 0.68, 1.0, 1.0)},
	"archer": {"code": "ARC", "color": Color(0.36, 0.80, 0.54, 1.0)},
	"thief": {"code": "THF", "color": Color(0.68, 0.52, 0.96, 1.0)},
	"cleric": {"code": "CLR", "color": Color(0.95, 0.82, 0.48, 1.0)},
}

var _root: Control
var _ui_margin: MarginContainer
var _preview: CharacterPreviewStage
var _initial_reveal_done: bool = false
var _roster_vbox: VBoxContainer
var _slot_buttons: Array[PanelContainer] = []
var _realm_label: Label
var _char_name_label: Label
var _char_meta_label: Label
var _info_grid: GridContainer
var _equip_label: Label
var _dates_label: Label
var _status_banner: Dictionary = {}
var _enter_button: Button
var _try_class_button: Button
var _left_create_btn: Button
var _delete_button: Button
var _delete_modal: Control
var _delete_prompt_label: Label
var _delete_name_input: LineEdit
var _delete_confirm_button: Button
var _delete_target_name: String = ""
var _credits_modal: EtheriaCreditsModal
var _audio_drawer: PanelContainer
var _music_slider: HSlider
var _sfx_slider: HSlider
var _mute_check: CheckBox
var _showcase_ctrl: ShowcaseController
var _skill_vbox: VBoxContainer
var _skill_feedback_lbl: Label
var _skill_btn_map: Dictionary = {}
var _skill_tooltip: SkillTooltipPanel

var _characters: Array[Dictionary] = []
var _slot_map: Dictionary = {} # slot_index (1.._max_slots) -> character Dictionary
var _max_slots: int = 6
var _selected_index: int = -1
var _selected_slot: int = -1
var _busy: bool = false
var _gateway: Node
var _audio: Node


func _ready() -> void:
	KenneyUIBridge.apply_theme(self)
	_gateway = get_node_or_null("/root/AuthGateway")
	_audio = get_node_or_null("/root/AudioManager")
	_showcase_ctrl = ShowcaseController.new()
	add_child(_showcase_ctrl)
	_showcase_ctrl.skill_triggered.connect(_on_showcase_skill_triggered)
	_showcase_ctrl.cooldowns_updated.connect(_on_showcase_cooldowns_updated)
	_build_ui()
	_connect_gateway()
	_sync_audio_controls()
	_fade_in()
	if _audio != null:
		_audio.play_character_select_music(1.2)
	_load_characters()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	_preview = PreviewStageScene.instantiate() as CharacterPreviewStage
	_root.add_child(_preview)

	var margin := MarginContainer.new()
	_ui_margin = margin
	margin.modulate.a = 0.0
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_root.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(main_vbox)

	# --- TOP BAR (with subtle dark translucent pill for crisp readability) ---
	var top_bar_panel := PanelContainer.new()
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.03, 0.045, 0.09, 0.72)
	top_sb.border_color = Color(0.85, 0.70, 0.42, 0.25)
	top_sb.set_border_width_all(1)
	top_sb.set_corner_radius_all(8)
	top_sb.content_margin_left = 14
	top_sb.content_margin_right = 14
	top_sb.content_margin_top = 8
	top_sb.content_margin_bottom = 8
	top_bar_panel.add_theme_stylebox_override("panel", top_sb)
	main_vbox.add_child(top_bar_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	top_bar_panel.add_child(top_bar)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 1)
	top_bar.add_child(title_col)

	var hdr := Label.new()
	hdr.text = "CHRONICLES OF ETHERIA"
	if f_title != null:
		hdr.add_theme_font_override("font", f_title)
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.94))
	hdr.add_theme_constant_override("outline_size", 4)
	title_col.add_child(hdr)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	title_col.add_child(sub_row)

	var sub_lbl := Label.new()
	sub_lbl.text = "CHOOSE YOUR DESTINY"
	if f_title != null:
		sub_lbl.add_theme_font_override("font", f_title)
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.9))
	sub_lbl.add_theme_constant_override("outline_size", 3)
	sub_row.add_child(sub_lbl)

	_realm_label = Label.new()
	_realm_label.text = "•  " + _format_realm_header()
	if f_body != null:
		_realm_label.add_theme_font_override("font", f_body)
	_realm_label.add_theme_font_size_override("font_size", 14)
	_realm_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	sub_row.add_child(_realm_label)

	var audio_btn := Button.new()
	audio_btn.text = "Audio Settings"
	EtheriaAuthTheme.style_link_button(audio_btn)
	audio_btn.pressed.connect(_toggle_audio_drawer)
	top_bar.add_child(audio_btn)

	var credits_btn := Button.new()
	credits_btn.text = "Credits"
	EtheriaAuthTheme.style_link_button(credits_btn)
	credits_btn.pressed.connect(func() -> void:
		_play_sfx("click")
		if _credits_modal != null:
			_credits_modal.visible = true
	)
	top_bar.add_child(credits_btn)

	var change_realm_btn := Button.new()
	change_realm_btn.text = "Change Realm"
	EtheriaAuthTheme.style_link_button(change_realm_btn)
	change_realm_btn.pressed.connect(func() -> void:
		_play_sfx("click")
		_transition_to(SERVER_SELECT_SCENE_PATH)
	)
	top_bar.add_child(change_realm_btn)

	var sign_out_btn := Button.new()
	sign_out_btn.text = "Sign Out"
	EtheriaAuthTheme.style_link_button(sign_out_btn)
	sign_out_btn.pressed.connect(_on_sign_out_pressed)
	top_bar.add_child(sign_out_btn)

	# --- MIDDLE 3-COLUMN AREA ---
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 16)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(mid_hbox)

	# LEFT: Character Roster
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(295, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var roster_title := Label.new()
	roster_title.text = "ADVENTURER ROSTER"
	if f_title != null:
		roster_title.add_theme_font_override("font", f_title)
	roster_title.add_theme_font_size_override("font_size", 14)
	roster_title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	left_vbox.add_child(roster_title)
	left_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(scroll)

	_roster_vbox = VBoxContainer.new()
	_roster_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_vbox.add_theme_constant_override("separation", 7)
	scroll.add_child(_roster_vbox)

	_left_create_btn = Button.new()
	_left_create_btn.text = "+ NEW CHARACTER"
	EtheriaAuthTheme.style_secondary_button(_left_create_btn)
	_left_create_btn.custom_minimum_size = Vector2(0, 40)
	_left_create_btn.visible = false
	_left_create_btn.pressed.connect(_on_create_pressed)
	left_vbox.add_child(_left_create_btn)

	# CENTER: Showcase Spacer + Rotation Controls
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(center_col)

	var center_spacer := Control.new()
	center_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(center_spacer)

	var rot_row := HBoxContainer.new()
	rot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rot_row.add_theme_constant_override("separation", 10)
	center_col.add_child(rot_row)

	var rot_left := Button.new()
	rot_left.text = "<  ROTATE"
	EtheriaAuthTheme.style_secondary_button(rot_left)
	rot_left.custom_minimum_size = Vector2(115, 34)
	rot_left.pressed.connect(func() -> void:
		_play_sfx("click")
		_preview.rotate_by(deg_to_rad(-35.0))
	)
	rot_row.add_child(rot_left)

	var rot_right := Button.new()
	rot_right.text = "ROTATE  >"
	EtheriaAuthTheme.style_secondary_button(rot_right)
	rot_right.custom_minimum_size = Vector2(115, 34)
	rot_right.pressed.connect(func() -> void:
		_play_sfx("click")
		_preview.rotate_by(deg_to_rad(35.0))
	)
	rot_row.add_child(rot_right)

	# RIGHT: Character Information Panel (only real backend fields)
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(300, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(right_scroll)

	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 6)
	right_scroll.add_child(right_vbox)

	_char_name_label = Label.new()
	_char_name_label.text = "No Character Selected"
	_char_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		_char_name_label.add_theme_font_override("font", f_title)
	_char_name_label.add_theme_font_size_override("font_size", 18)
	_char_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	right_vbox.add_child(_char_name_label)

	_char_meta_label = Label.new()
	_char_meta_label.text = "Create an adventurer to begin"
	_char_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_char_meta_label.add_theme_font_override("font", f_body)
	_char_meta_label.add_theme_font_size_override("font_size", 14)
	_char_meta_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	right_vbox.add_child(_char_meta_label)

	right_vbox.add_child(EtheriaAuthTheme.make_gold_divider("CHARACTER INFO"))

	_info_grid = GridContainer.new()
	_info_grid.columns = 2
	_info_grid.add_theme_constant_override("h_separation", 12)
	_info_grid.add_theme_constant_override("v_separation", 5)
	right_vbox.add_child(_info_grid)

	right_vbox.add_child(EtheriaAuthTheme.make_gold_divider("LOADOUT"))

	_equip_label = Label.new()
	_equip_label.text = ""
	_equip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_equip_label.add_theme_font_override("font", f_body)
	_equip_label.add_theme_font_size_override("font_size", 14)
	_equip_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	right_vbox.add_child(_equip_label)

	right_vbox.add_child(EtheriaAuthTheme.make_gold_divider("CLASS SKILLS"))

	_skill_feedback_lbl = Label.new()
	_skill_feedback_lbl.text = "Select a skill to preview"
	_skill_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_skill_feedback_lbl.add_theme_font_override("font", f_body)
	_skill_feedback_lbl.add_theme_font_size_override("font_size", 12)
	_skill_feedback_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	right_vbox.add_child(_skill_feedback_lbl)

	_skill_vbox = VBoxContainer.new()
	_skill_vbox.add_theme_constant_override("separation", 5)
	right_vbox.add_child(_skill_vbox)

	var right_spacer := Control.new()
	right_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(right_spacer)

	_dates_label = Label.new()
	_dates_label.text = ""
	_dates_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_dates_label.add_theme_font_override("font", f_body)
	_dates_label.add_theme_font_size_override("font_size", 13)
	_dates_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	right_vbox.add_child(_dates_label)

	# --- BOTTOM BAR ---
	_status_banner = EtheriaAuthTheme.make_status_banner()
	main_vbox.add_child(_status_banner["panel"] as PanelContainer)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bot_row)

	_delete_button = Button.new()
	_delete_button.text = "DELETE CHARACTER"
	_style_crimson_button(_delete_button)
	_delete_button.custom_minimum_size = Vector2(185, 48)
	_delete_button.pressed.connect(_on_delete_pressed)
	bot_row.add_child(_delete_button)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(bot_spacer)

	_try_class_button = Button.new()
	_try_class_button.text = "TRY CLASS"
	EtheriaAuthTheme.style_secondary_button(_try_class_button)
	_try_class_button.custom_minimum_size = Vector2(170, 50)
	_try_class_button.pressed.connect(_on_try_class_pressed)
	bot_row.add_child(_try_class_button)

	_enter_button = Button.new()
	_enter_button.text = "ENTER WORLD"
	EtheriaAuthTheme.style_primary_button(_enter_button)
	_enter_button.custom_minimum_size = Vector2(240, 50)
	_enter_button.pressed.connect(_on_enter_world_pressed)
	bot_row.add_child(_enter_button)

	_build_audio_drawer()
	_build_delete_modal()
	_credits_modal = EtheriaCreditsModal.create_modal(_root)
	_skill_tooltip = SkillTooltipPanel.new()
	_root.add_child(_skill_tooltip)


func _build_audio_drawer() -> void:
	_audio_drawer = PanelContainer.new()
	_audio_drawer.visible = false
	_audio_drawer.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_audio_drawer.offset_left = -310.0
	_audio_drawer.offset_top = 64.0
	_audio_drawer.offset_right = -24.0
	_audio_drawer.offset_bottom = 250.0
	_audio_drawer.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(_audio_drawer)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_audio_drawer.add_child(box)

	var f_title := EtheriaAuthTheme.font_title()
	var t := Label.new()
	t.text = "AUDIO SETTINGS"
	if f_title != null:
		t.add_theme_font_override("font", f_title)
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	box.add_child(t)

	box.add_child(EtheriaAuthTheme.make_field_label("MUSIC VOLUME"))
	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.value_changed.connect(func(v: float) -> void:
		if _audio != null:
			_audio.set_music_volume(v)
	)
	box.add_child(_music_slider)

	box.add_child(EtheriaAuthTheme.make_field_label("SFX VOLUME"))
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		if _audio != null:
			_audio.set_sfx_volume(v)
	)
	box.add_child(_sfx_slider)

	_mute_check = CheckBox.new()
	_mute_check.text = "Mute All Audio"
	EtheriaAuthTheme.style_checkbox(_mute_check)
	_mute_check.toggled.connect(func(b: bool) -> void:
		if _audio != null:
			_audio.set_muted(b)
	)
	box.add_child(_mute_check)


func _sync_audio_controls() -> void:
	if _audio == null:
		return
	if _music_slider != null:
		_music_slider.set_value_no_signal(float(_audio.get("music_volume")))
	if _sfx_slider != null:
		_sfx_slider.set_value_no_signal(float(_audio.get("sfx_volume")))
	if _mute_check != null:
		_mute_check.set_pressed_no_signal(bool(_audio.get("muted")))


func _toggle_audio_drawer() -> void:
	_play_sfx("click")
	if _audio_drawer != null:
		_audio_drawer.visible = not _audio_drawer.visible


func _build_delete_modal() -> void:
	_delete_modal = Control.new()
	_delete_modal.visible = false
	_delete_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_delete_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delete_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delete_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var t := Label.new()
	t.text = "DELETE CHARACTER?"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		t.add_theme_font_override("font", f_title)
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR)
	box.add_child(t)

	_delete_prompt_label = Label.new()
	_delete_prompt_label.text = "Are you sure you want to delete this character?"
	_delete_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delete_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_delete_prompt_label.add_theme_font_override("font", f_body)
	_delete_prompt_label.add_theme_font_size_override("font_size", 14)
	_delete_prompt_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	box.add_child(_delete_prompt_label)

	_delete_name_input = LineEdit.new()
	_delete_name_input.placeholder_text = "Enter character name to confirm"
	_delete_name_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_delete_name_input.add_theme_font_override("font", f_body)
	_delete_name_input.add_theme_font_size_override("font_size", 14)
	_delete_name_input.text_changed.connect(func(new_text: String) -> void:
		if _delete_confirm_button != null:
			_delete_confirm_button.disabled = (new_text != _delete_target_name)
	)
	box.add_child(_delete_name_input)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	EtheriaAuthTheme.style_secondary_button(cancel_btn)
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.pressed.connect(func() -> void:
		_play_sfx("click")
		_delete_modal.visible = false
	)
	row.add_child(cancel_btn)

	_delete_confirm_button = Button.new()
	_delete_confirm_button.text = "DELETE CHARACTER"
	_style_crimson_button(_delete_confirm_button)
	_delete_confirm_button.disabled = true
	_delete_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete_confirm_button.pressed.connect(_confirm_delete)
	row.add_child(_delete_confirm_button)


func _panel_style() -> StyleBoxFlat:
	var sb := EtheriaAuthTheme.make_glass_panel_style()
	sb.bg_color = Color(0.045, 0.062, 0.125, 0.88)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _format_realm_header() -> String:
	if _gateway != null:
		var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
		var uname := str(_gateway.get("username"))
		var rname := str(reg.get("server_name", "Local Development"))
		if not uname.is_empty():
			return "%s  •  %s" % [uname, rname]
	return "Local Development"


func _connect_gateway() -> void:
	if _gateway == null:
		return
	if not _gateway.characters_listed.is_connected(_on_characters_listed):
		_gateway.characters_listed.connect(_on_characters_listed)
	if not _gateway.character_deleted.is_connected(_on_character_deleted):
		_gateway.character_deleted.connect(_on_character_deleted)
	if not _gateway.world_entry_verified.is_connected(_on_world_entry_verified):
		_gateway.world_entry_verified.connect(_on_world_entry_verified)


func _load_characters() -> void:
	if _gateway == null or not _gateway.is_authenticated():
		_render_roster()
		_select_character(-1)
		EtheriaAuthTheme.set_status_banner(_status_banner, "Not signed in. Please log in to load your characters.", "warn")
		return
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Loading characters from server...", "info")
	_gateway.list_characters()


func _on_characters_listed(success: bool, chars: Array, max_slots: int, err: String) -> void:
	_set_busy(false)
	_max_slots = max_slots
	if not success:
		_characters.clear()
		_render_roster()
		_select_character(-1)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	_characters.clear()
	_slot_map.clear()
	var fallback_slot := 1
	for c in chars:
		if c is Dictionary:
			var ch_d := c as Dictionary
			var s_idx := int(ch_d.get("slot_index", 0))
			if s_idx < 1 or s_idx > _max_slots or _slot_map.has(s_idx):
				while _slot_map.has(fallback_slot) and fallback_slot <= _max_slots:
					fallback_slot += 1
				s_idx = fallback_slot
			ch_d["slot_index"] = s_idx
			_slot_map[s_idx] = ch_d
			_characters.append(ch_d)
	_render_roster()
	if _characters.is_empty():
		select_slot(1, true)
		_reveal_lobby_ui()
		EtheriaAuthTheme.set_status_banner(_status_banner, "No characters yet. Click CREATE CHARACTER to forge your first hero in Slot 1.", "info")
	else:
		if _characters.size() >= _max_slots:
			EtheriaAuthTheme.set_status_banner(_status_banner, "All character slots are occupied. Delete a character to free a slot.", "warn")
		else:
			(_status_banner["panel"] as PanelContainer).visible = false
		var target_idx := _resolve_initial_character_index()
		_select_character(target_idx, true)
		_reveal_lobby_ui()


func _resolve_initial_character_index() -> int:
	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var sel: Dictionary = _gateway.get("selected_character")
		var sel_id := int(sel.get("id", 0))
		if sel_id > 0:
			for i in _characters.size():
				if int(_characters[i].get("id", 0)) == sel_id:
					return i
	return 0


func _reveal_lobby_ui() -> void:
	if _ui_margin == null or _ui_margin.modulate.a >= 0.99:
		return
	var tw := create_tween()
	tw.tween_property(_ui_margin, "modulate:a", 1.0, 0.50).set_delay(0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _render_roster() -> void:
	for child in _roster_vbox.get_children():
		child.queue_free()
	_slot_buttons.clear()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for i in _max_slots:
		var slot_num := i + 1
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var has_char := _slot_map.has(slot_num)
		if has_char:
			var ch_ref: Dictionary = _slot_map[slot_num]
			var char_arr_idx := _characters.find(ch_ref)
			panel.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton:
					var mb := ev as InputEventMouseButton
					if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
						_select_character(char_arr_idx)
			)
		else:
			panel.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton:
					var mb := ev as InputEventMouseButton
					if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
						select_slot(slot_num)
			)
		_roster_vbox.add_child(panel)
		_slot_buttons.append(panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(hbox)

		if has_char:
			var ch: Dictionary = _slot_map[slot_num]
			var cid := str(ch.get("class_id", "warrior")).to_lower()
			var crest: Dictionary = CLASS_CRESTS.get(cid, CLASS_CRESTS["warrior"])
			var badge := PanelContainer.new()
			badge.custom_minimum_size = Vector2(40, 34)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var b_sb := StyleBoxFlat.new()
			b_sb.bg_color = Color(0.06, 0.09, 0.17, 1.0)
			b_sb.border_color = crest.get("color", EtheriaAuthTheme.COL_GOLD) as Color
			b_sb.set_border_width_all(1)
			b_sb.set_corner_radius_all(5)
			badge.add_theme_stylebox_override("panel", b_sb)
			hbox.add_child(badge)

			var code_lbl := Label.new()
			code_lbl.text = str(crest.get("code", "ADV"))
			code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if f_title != null:
				code_lbl.add_theme_font_override("font", f_title)
			code_lbl.add_theme_font_size_override("font_size", 11)
			code_lbl.add_theme_color_override("font_color", crest.get("color", EtheriaAuthTheme.COL_GOLD) as Color)
			badge.add_child(code_lbl)

			var vbox := VBoxContainer.new()
			vbox.add_theme_constant_override("separation", 1)
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(vbox)

			var name_lbl := Label.new()
			name_lbl.text = str(ch.get("name", "Adventurer"))
			if f_title != null:
				name_lbl.add_theme_font_override("font", f_title)
			name_lbl.add_theme_font_size_override("font_size", 13)
			name_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
			vbox.add_child(name_lbl)

			var sub_lbl := Label.new()
			sub_lbl.text = "Lv. %d  •  %s" % [int(ch.get("level", 1)), str(ch.get("class_name", cid))]
			if f_body != null:
				sub_lbl.add_theme_font_override("font", f_body)
			sub_lbl.add_theme_font_size_override("font_size", 13)
			sub_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
			vbox.add_child(sub_lbl)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "+  Slot %d — Empty (CREATE CHARACTER)" % slot_num
			if f_body != null:
				empty_lbl.add_theme_font_override("font", f_body)
			empty_lbl.add_theme_font_size_override("font_size", 13)
			empty_lbl.add_theme_color_override("font_color", Color(0.50, 0.56, 0.68, 0.72))
			hbox.add_child(empty_lbl)


func select_slot(slot_num: int, silent: bool = false) -> void:
	if slot_num < 1 or slot_num > _max_slots:
		_select_character(-1, silent)
		return
	_selected_slot = slot_num
	if _slot_map.has(slot_num):
		var idx := _characters.find(_slot_map[slot_num])
		_select_character(idx, silent)
	else:
		_select_character(-1, silent)


func _select_character(idx: int, silent: bool = false) -> void:
	if not silent and idx >= 0 and idx != _selected_index:
		_play_sfx("select")
	_selected_index = idx
	if _selected_index >= 0 and _selected_index < _characters.size():
		_selected_slot = int(_characters[_selected_index].get("slot_index", _selected_slot))
	for i in _slot_buttons.size():
		var is_sel := (i + 1) == _selected_slot
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.09, 0.14, 0.26, 0.94) if is_sel else Color(0.032, 0.045, 0.095, 0.78)
		sb.border_color = EtheriaAuthTheme.COL_GOLD if is_sel else Color(0.36, 0.44, 0.62, 0.30)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		_slot_buttons[i].add_theme_stylebox_override("panel", sb)

	for c in _info_grid.get_children():
		c.queue_free()

	if _selected_index < 0 or _selected_index >= _characters.size():
		if _selected_slot >= 1 and not _slot_map.has(_selected_slot):
			_char_name_label.text = "Empty Slot %d" % _selected_slot
			_char_meta_label.text = "Available Slot — Ready for Character Creation"
			_equip_label.text = "Click CREATE CHARACTER below to forge a new hero in Slot %d." % _selected_slot
		else:
			_char_name_label.text = "No Character Selected"
			_char_meta_label.text = "Select an empty slot to create an adventurer"
			_equip_label.text = "None"
		_dates_label.text = ""
		_preview.clear_character()
		if _skill_vbox != null:
			for child in _skill_vbox.get_children():
				child.queue_free()
		_enter_button.visible = false
		_enter_button.disabled = true
		_try_class_button.visible = false
		_try_class_button.disabled = true
		_delete_button.visible = false
		_delete_button.disabled = true
		var can_create_empty := _selected_slot >= 1 and not _slot_map.has(_selected_slot) and _characters.size() < _max_slots
		if _left_create_btn != null:
			_left_create_btn.visible = can_create_empty
			_left_create_btn.disabled = not can_create_empty
		return

	var ch := _characters[_selected_index]
	_char_name_label.text = str(ch.get("name", ""))
	_char_meta_label.text = "%s  •  %s" % [str(ch.get("class_name", "")), str(ch.get("role", ""))]

	var app: Dictionary = ch.get("appearance", {}) if ch.get("appearance") is Dictionary else {}
	var gender_label := str(app.get("appearance_type", "male")).capitalize()
	var region_str := str(ch.get("current_region", "ph-mnl")).to_upper()
	var info_pairs := [
		["Level", "Lv. %d" % int(ch.get("level", 1))],
		["Appearance", gender_label],
		["Experience", "%d EXP" % int(ch.get("experience", 0))],
		["Region", region_str],
		["Location", "Dawn Spire Sanctuary"],
	]
	var f_body := EtheriaAuthTheme.font_body()
	for pair in info_pairs:
		var kl := Label.new()
		kl.text = str(pair[0])
		if f_body != null:
			kl.add_theme_font_override("font", f_body)
		kl.add_theme_font_size_override("font_size", 14)
		kl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		_info_grid.add_child(kl)

		var vl := Label.new()
		vl.text = str(pair[1])
		if f_body != null:
			vl.add_theme_font_override("font", f_body)
		vl.add_theme_font_size_override("font_size", 14)
		vl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		_info_grid.add_child(vl)

	_equip_label.text = "Appearance: %s  •  Style: %s\nWeapon: %s\nTint: %s\nHeadgear: %s  •  Cape: %s" % [
		gender_label,
		str(app.get("model_variant", "knight")).capitalize(),
		str(app.get("weapon_style", "sword_shield")).replace("_", " ").capitalize(),
		str(app.get("outfit_tint", "default")).capitalize(),
		"Shown" if bool(app.get("show_headgear", true)) else "Hidden",
		"Shown" if bool(app.get("show_cape", true)) else "Hidden",
	]

	var created := str(ch.get("created_at", "")).left(10)
	var last_played := str(ch.get("last_played_at", "")) if ch.get("last_played_at") != null else ""
	_dates_label.text = "Created: %s" % created + ("\nLast Played: %s" % last_played.left(10) if not last_played.is_empty() else "")

	var class_id := str(ch.get("class_id", "warrior"))
	var preview_app := app.duplicate(true)
	if ch.get("equipped_items") is Dictionary and not (ch.get("equipped_items") as Dictionary).is_empty():
		preview_app["equipped_items"] = (ch.get("equipped_items") as Dictionary).duplicate(true)
	if not str(ch.get("equipped_wings", "")).is_empty():
		preview_app["equipped_wings"] = str(ch.get("equipped_wings", ""))
	if not _initial_reveal_done:
		_initial_reveal_done = true
		_preview.play_character_reveal(class_id, preview_app)
	else:
		_preview.play_class_selection(class_id, preview_app, true)
	if not silent and _audio != null:
		_audio.play_class_sfx(class_id)
	_populate_skill_showcase(class_id)
	_enter_button.visible = true
	_enter_button.disabled = false
	_try_class_button.visible = true
	_try_class_button.disabled = false
	_delete_button.visible = true
	_delete_button.disabled = false
	# Occupied slot selected -> + NEW CHARACTER must be hidden completely!
	if _left_create_btn != null:
		_left_create_btn.visible = false
		_left_create_btn.disabled = true


func _populate_skill_showcase(class_id: String) -> void:
	if _skill_vbox == null or _showcase_ctrl == null:
		return
	var old_children := _skill_vbox.get_children()
	_skill_btn_map.clear()
	for child in old_children:
		if is_instance_valid(child):
			child.queue_free()

	var skills := _showcase_ctrl.configure_for_class(class_id)
	for i in skills.size():
		var s := skills[i]
		var slot := SkillSlotButton.new()
		slot.setup(s, "", true)
		var sid := s.skill_id
		slot.slot_pressed.connect(func(_id: String) -> void:
			_showcase_ctrl.trigger_manual_skill(sid)
		)
		slot.slot_hovered.connect(func(sk: SkillData, anchor: Control) -> void:
			if _skill_tooltip != null:
				_skill_tooltip.show_for_skill(sk, anchor)
		)
		slot.slot_unhovered.connect(func() -> void:
			if _skill_tooltip != null:
				_skill_tooltip.hide_tooltip()
		)
		_skill_vbox.add_child(slot)
		_skill_btn_map[sid] = {"slot": slot, "skill": s}

	if _skill_feedback_lbl != null:
		_skill_feedback_lbl.text = "Click a skill or watch the live showcase"


func _exit_tree() -> void:
	if _showcase_ctrl != null and is_instance_valid(_showcase_ctrl):
		_showcase_ctrl.set_paused(true)
		if _showcase_ctrl.skill_triggered.is_connected(_on_showcase_skill_triggered):
			_showcase_ctrl.skill_triggered.disconnect(_on_showcase_skill_triggered)
		if _showcase_ctrl.cooldowns_updated.is_connected(_on_showcase_cooldowns_updated):
			_showcase_ctrl.cooldowns_updated.disconnect(_on_showcase_cooldowns_updated)
	_skill_btn_map.clear()


func _on_showcase_skill_triggered(skill: SkillData, is_auto: bool) -> void:
	if not is_inside_tree() or skill == null:
		return
	if _preview != null and is_instance_valid(_preview):
		_preview.play_skill_showcase(skill)
	if _skill_btn_map.has(skill.skill_id):
		var raw_slot: Variant = _skill_btn_map[skill.skill_id].get("slot", null)
		if is_instance_valid(raw_slot) and raw_slot is SkillSlotButton:
			(raw_slot as SkillSlotButton).play_activation_flash()
	if not is_auto and _audio != null and is_instance_valid(_audio):
		_audio.play_sfx(skill.sfx_id)
	if _skill_feedback_lbl != null and is_instance_valid(_skill_feedback_lbl):
		var tag := "[Auto Demo]" if is_auto else "[Skill]"
		_skill_feedback_lbl.text = "%s %s — %s" % [tag, skill.skill_name, skill.description]


func _on_showcase_cooldowns_updated(remaining: Dictionary, totals: Dictionary) -> void:
	if not is_inside_tree():
		return
	for sid in _skill_btn_map.keys():
		var entry: Dictionary = _skill_btn_map[sid]
		var raw_slot: Variant = entry.get("slot", null)
		var skill := entry.get("skill") as SkillData
		if not is_instance_valid(raw_slot) or not (raw_slot is SkillSlotButton) or skill == null:
			continue
		var slot := raw_slot as SkillSlotButton
		var rem := float(remaining.get(sid, 0.0))
		var tot := float(totals.get(sid, skill.cooldown))
		slot.set_cooldown(rem, tot)


func _on_try_class_pressed() -> void:
	if _busy or _selected_index < 0 or _selected_index >= _characters.size():
		return
	_play_sfx("enter_world")
	var ch := _characters[_selected_index].duplicate(true)
	if _gateway != null:
		_gateway.selected_character = ch
	if _showcase_ctrl != null:
		_showcase_ctrl.set_paused(true)
	_transition_to(TRIAL_ARENA_SCENE_PATH)


func _find_first_empty_slot() -> int:
	for s in range(1, _max_slots + 1):
		if not _slot_map.has(s):
			return s
	return 0


func _on_create_pressed(requested_slot: int = 0) -> void:
	if _busy:
		return
	_play_sfx("click")
	if _characters.size() >= _max_slots:
		EtheriaAuthTheme.set_status_banner(_status_banner, "All character slots are occupied.", "warn")
		return
	var target_slot := requested_slot if requested_slot > 0 else _selected_slot
	if target_slot <= 0 or _slot_map.has(target_slot):
		EtheriaAuthTheme.set_status_banner(_status_banner, "Select an Empty Slot before creating a character.", "warn")
		return
	if _gateway != null:
		_gateway.set_meta("pending_create_slot", target_slot)
	_transition_to(CREATION_SCENE_PATH)


func _style_crimson_button(btn: Button) -> void:
	var f_title := EtheriaAuthTheme.font_title()
	if f_title != null:
		btn.add_theme_font_override("font", f_title)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.45, 0.48, 0.65))
	for state_name: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		if state_name == "hover":
			sb.bg_color = Color(0.52, 0.12, 0.15, 0.96)
			sb.border_color = Color(0.95, 0.36, 0.34, 0.95)
		elif state_name == "pressed":
			sb.bg_color = Color(0.32, 0.06, 0.08, 0.98)
			sb.border_color = Color(0.85, 0.28, 0.26, 0.95)
		elif state_name == "disabled":
			sb.bg_color = Color(0.18, 0.08, 0.10, 0.65)
			sb.border_color = Color(0.42, 0.20, 0.22, 0.45)
		else:
			sb.bg_color = Color(0.40, 0.09, 0.12, 0.94)
			sb.border_color = Color(0.84, 0.26, 0.28, 0.85)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		btn.add_theme_stylebox_override(state_name, sb)


func _on_delete_pressed() -> void:
	if _busy or _selected_index < 0 or _selected_index >= _characters.size():
		return
	_play_sfx("click")
	var ch := _characters[_selected_index]
	_delete_target_name = str(ch.get("name", ""))
	_delete_prompt_label.text = "Are you sure you want to delete:\n%s (Lv. %d %s)\n\nThis action will delete the selected character and its associated game progression.\nEnter the character name to confirm." % [
		_delete_target_name,
		int(ch.get("level", 1)),
		str(ch.get("class_name", "")),
	]
	if _delete_name_input != null:
		_delete_name_input.text = ""
	if _delete_confirm_button != null:
		_delete_confirm_button.disabled = true
	_delete_modal.visible = true


func _confirm_delete() -> void:
	if _selected_index < 0 or _selected_index >= _characters.size() or _gateway == null:
		return
	var ch := _characters[_selected_index]
	if _delete_name_input != null and _delete_name_input.text != str(ch.get("name", "")):
		return
	_delete_modal.visible = false
	_play_sfx("delete")
	var char_id := int(ch.get("id", 0))
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Deleting character...", "info")
	_gateway.delete_character(char_id)


func _on_character_deleted(success: bool, _deleted_id: int, err: String) -> void:
	_set_busy(false)
	if not success:
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	EtheriaAuthTheme.set_status_banner(_status_banner, "Character deleted.", "success")
	_load_characters()


func _on_enter_world_pressed() -> void:
	if _busy or _selected_index < 0 or _selected_index >= _characters.size() or _gateway == null:
		return
	_play_sfx("enter_world")
	var ch := _characters[_selected_index]
	var char_id := int(ch.get("id", 0))
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Verifying character ownership...", "info")
	_gateway.enter_world(char_id)


func _on_world_entry_verified(success: bool, handoff_data: Dictionary, err: String) -> void:
	if not success:
		_set_busy(false)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	if _selected_index >= 0 and _selected_index < _characters.size() and _gateway != null:
		var authoritative_character: Dictionary = _gateway.merge_authoritative_character_state(_characters[_selected_index], handoff_data)
		_gateway.set("selected_character", authoritative_character)
		var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
		if bool(reg.get("has_endpoint", false)) and not str(reg.get("ip", "")).is_empty():
			OS.set_environment("ETHERIA_SERVER_ADDRESS", str(reg["ip"]))
			OS.set_environment("ETHERIA_SERVER_PORT", str(reg["port"]))
			OS.set_environment("ETHERIA_CONNECT", "1")
		else:
			OS.set_environment("ETHERIA_SERVER_ADDRESS", "")
			OS.set_environment("ETHERIA_CONNECT", "0")
		OS.set_environment("ETHERIA_PLAYER_NAME", str(authoritative_character.get("name", handoff_data.get("name", "Adventurer"))))
	EtheriaAuthTheme.set_status_banner(_status_banner, "Entering world as %s..." % str(handoff_data.get("name", "")), "success")
	if _audio != null:
		_audio.fade_out_music(0.55)
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		var loader := WorldLoadingScreen.new()
		get_tree().root.add_child(loader)
		var ch_data: Dictionary = _gateway.get("selected_character") if _gateway != null and _gateway.get("selected_character") is Dictionary else {}
		loader.start_world_load(MAIN_SCENE_PATH, ch_data)
		queue_free()


func _on_sign_out_pressed() -> void:
	if _busy:
		return
	_play_sfx("click")
	if _audio != null:
		_audio.fade_out_music(0.35)
	if _gateway != null and _gateway.is_authenticated():
		_gateway.logout()
	_transition_to(LOGIN_SCENE_PATH)


func _play_sfx(sfx_id: String) -> void:
	if _audio != null:
		_audio.play_sfx(sfx_id)


func _set_busy(busy: bool) -> void:
	_busy = busy
	var has_occ := _selected_index >= 0 and _selected_index < _characters.size()
	if _enter_button != null:
		_enter_button.visible = has_occ
		_enter_button.disabled = busy or not has_occ
	if _try_class_button != null:
		_try_class_button.visible = has_occ
		_try_class_button.disabled = busy or not has_occ
	if _delete_button != null:
		_delete_button.visible = has_occ
		_delete_button.disabled = busy or not has_occ
	if _left_create_btn != null:
		var can_create2 := _selected_slot > 0 and not _slot_map.has(_selected_slot) and _characters.size() < _max_slots
		_left_create_btn.visible = can_create2
		_left_create_btn.disabled = busy or not can_create2


func _fade_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _transition_to(scene_path: String) -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)
