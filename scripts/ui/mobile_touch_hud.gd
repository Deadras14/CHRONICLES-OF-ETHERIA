class_name MobileTouchHud
extends Control
## Responsive Android/Touchscreen Combat Overlay featuring Left Virtual Joystick,
## Right Action Cluster (Basic Attack, 4 Skill Slots + Page Switch, Dodge, Interact,
## Potion, Auto-Attack Toggle), and Top-Center Selected Target Frame.


var _player: PlayerController
var _sc: SkillController
var _stm: SkillTreeManager
var _nav: QuestAutoNavigator
var _nav_btn: Button
var _skill_page: int = 0
var _auto_attack: bool = false
var _auto_cd: float = 0.0
var _selected_target: Node3D
var _touch_move_vec: Vector2 = Vector2.ZERO
var _joy_active: bool = false
var _joy_center: Vector2 = Vector2.ZERO
var joystick_sensitivity: float = 1.0
var camera_sensitivity: float = 0.0065
var _control_scale: float = 1.0
var _control_opacity: float = 0.90
var _cam_touch_idx: int = -1
var _right_box: VBoxContainer

var _joy_bg: Panel
var _joy_knob: Panel
var _target_box: PanelContainer
var _target_lbl: Label
var _target_bar: ProgressBar
var _auto_btn: Button
var _page_btn: Button
var _skill_btns: Array[Button] = []


func bind_context(player: PlayerController, sc: SkillController, stm: SkillTreeManager) -> void:
	_player = player
	_sc = sc
	_stm = stm
	_refresh_skill_buttons()


func bind_navigator(nav: QuestAutoNavigator) -> void:
	_nav = nav


func _ready() -> void:
	visible = OS.get_name() == "Android"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_load_preferences()
	_apply_safe_area()


func _apply_safe_area() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0:
		return
	var left_pad := maxi(safe.position.x, 0)
	var right_pad := maxi(win.x - (safe.position.x + safe.size.x), 0)
	var bottom_pad := maxi(win.y - (safe.position.y + safe.size.y), 0)
	if _joy_bg != null:
		_joy_bg.offset_left = 44 + left_pad
		_joy_bg.offset_right = 174 + left_pad
		_joy_bg.offset_bottom = -44 - bottom_pad
		_joy_bg.offset_top = -174 - bottom_pad
	if _right_box != null:
		_right_box.offset_right = -24 - right_pad
		_right_box.offset_bottom = -28 - bottom_pad


func set_control_opacity(alpha: float) -> void:
	_control_opacity = clampf(alpha, 0.35, 1.0)
	if _joy_bg != null:
		_joy_bg.modulate.a = _control_opacity
	if _right_box != null:
		_right_box.modulate.a = _control_opacity
	_save_preferences()


func set_camera_sensitivity(sens: float) -> void:
	camera_sensitivity = clampf(sens, 0.002, 0.02)
	_save_preferences()


func restore_defaults() -> void:
	_control_scale = 1.0
	_control_opacity = 0.90
	joystick_sensitivity = 1.0
	camera_sensitivity = 0.0065
	set_control_opacity(_control_opacity)
	_save_preferences()


func _save_preferences() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mobile", "scale", _control_scale)
	cfg.set_value("mobile", "opacity", _control_opacity)
	cfg.set_value("mobile", "joy_sens", joystick_sensitivity)
	cfg.set_value("mobile", "cam_sens", camera_sensitivity)
	cfg.save("user://mobile_controls.cfg")


func _load_preferences() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://mobile_controls.cfg") == OK:
		_control_scale = clampf(float(cfg.get_value("mobile", "scale", 1.0)), 0.75, 1.35)
		_control_opacity = clampf(float(cfg.get_value("mobile", "opacity", 0.90)), 0.35, 1.0)
		joystick_sensitivity = clampf(float(cfg.get_value("mobile", "joy_sens", 1.0)), 0.5, 2.0)
		camera_sensitivity = clampf(float(cfg.get_value("mobile", "cam_sens", 0.0065)), 0.002, 0.02)
	set_control_opacity(_control_opacity)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _player == null:
		return
	var rig := _player.get_camera_rig()
	if rig == null:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var vp_w := get_viewport_rect().size.x
		if st.pressed and st.position.x > vp_w * 0.35 and _cam_touch_idx == -1:
			_cam_touch_idx = st.index
		elif not st.pressed and st.index == _cam_touch_idx:
			_cam_touch_idx = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _cam_touch_idx and rig.has_method("apply_look_delta"):
			rig.apply_look_delta(sd.relative * (camera_sensitivity / 0.0065))
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	# Top-center Target Frame
	_target_box = PanelContainer.new()
	_target_box.visible = false
	_target_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_box.offset_left = -150
	_target_box.offset_right = 150
	_target_box.offset_top = 18
	_target_box.offset_bottom = 72
	_target_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_target_box)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	_target_box.add_child(tv)

	_target_lbl = Label.new()
	_target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_lbl.add_theme_font_size_override("font_size", 12)
	_target_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	tv.add_child(_target_lbl)

	_target_bar = ProgressBar.new()
	_target_bar.show_percentage = false
	_target_bar.custom_minimum_size = Vector2(0, 12)
	_target_bar.add_theme_stylebox_override("fill", EtheriaAuthTheme.make_bar_style(Color(0.86, 0.24, 0.28)))
	tv.add_child(_target_bar)

	# Bottom-left Virtual Joystick
	_joy_bg = Panel.new()
	_joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_bg.offset_left = 44
	_joy_bg.offset_bottom = -44
	_joy_bg.offset_right = 174
	_joy_bg.offset_top = -174
	var jsb := StyleBoxFlat.new()
	jsb.bg_color = Color(0.06, 0.09, 0.16, 0.55)
	jsb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	jsb.set_border_width_all(2)
	jsb.set_corner_radius_all(65)
	_joy_bg.add_theme_stylebox_override("panel", jsb)
	_joy_bg.gui_input.connect(_on_joy_input)
	add_child(_joy_bg)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(46, 46)
	_joy_knob.position = Vector2(42, 42)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.92, 0.77, 0.49, 0.85)
	ksb.set_corner_radius_all(23)
	_joy_knob.add_theme_stylebox_override("panel", ksb)
	_joy_bg.add_child(_joy_knob)

	# Bottom-right Action & Skill Cluster
	var right_box := VBoxContainer.new()
	_right_box = right_box
	right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_box.offset_right = -24
	right_box.offset_bottom = -28
	right_box.offset_left = -400
	right_box.offset_top = -230
	right_box.add_theme_constant_override("separation", 8)
	add_child(right_box)

	var top_btns := HBoxContainer.new()
	top_btns.alignment = BoxContainer.ALIGNMENT_END
	top_btns.add_theme_constant_override("separation", 6)
	right_box.add_child(top_btns)

	_auto_btn = Button.new()
	_auto_btn.text = "AUTO: OFF"
	_auto_btn.custom_minimum_size = Vector2(88, 36)
	EtheriaAuthTheme.style_secondary_button(_auto_btn)
	_auto_btn.pressed.connect(toggle_auto_attack)
	top_btns.add_child(_auto_btn)

	_page_btn = Button.new()
	_page_btn.text = "PAGE 1/2"
	_page_btn.custom_minimum_size = Vector2(84, 36)
	EtheriaAuthTheme.style_secondary_button(_page_btn)
	_page_btn.pressed.connect(switch_skill_page)
	top_btns.add_child(_page_btn)

	var targ_btn := Button.new()
	targ_btn.text = "TARGET"
	targ_btn.custom_minimum_size = Vector2(78, 36)
	EtheriaAuthTheme.style_secondary_button(targ_btn)
	targ_btn.pressed.connect(select_nearest_target)
	top_btns.add_child(targ_btn)

	_nav_btn = Button.new()
	_nav_btn.text = "AUTO-NAV"
	_nav_btn.custom_minimum_size = Vector2(86, 36)
	EtheriaAuthTheme.style_primary_button(_nav_btn)
	_nav_btn.pressed.connect(func() -> void:
		if _nav == null:
			return
		if _nav.get_state() == QuestAutoNavigator.NavState.NAVIGATING:
			_nav.cancel_navigation("Cancelled")
			_nav_btn.text = "AUTO-NAV"
		else:
			if _nav.start_navigation(true):
				_nav_btn.text = "NAV: ON"
	)
	top_btns.add_child(_nav_btn)

	var sk_row := HBoxContainer.new()
	sk_row.alignment = BoxContainer.ALIGNMENT_END
	sk_row.add_theme_constant_override("separation", 6)
	right_box.add_child(sk_row)

	for i in range(4):
		var sb := Button.new()
		sb.text = ""
		sb.custom_minimum_size = Vector2(56, 56)
		sb.expand_icon = true
		sb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.06, 0.09, 0.16, 0.88)
		csb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(28)
		sb.add_theme_stylebox_override("normal", csb)
		sb.add_theme_stylebox_override("hover", csb)
		sb.add_theme_stylebox_override("pressed", csb)
		var idx := i
		sb.pressed.connect(func() -> void: _activate_touch_skill(idx))
		sk_row.add_child(sb)
		_skill_btns.append(sb)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.add_theme_constant_override("separation", 8)
	right_box.add_child(act_row)

	var dodge_btn := Button.new()
	dodge_btn.text = "DODGE"
	dodge_btn.custom_minimum_size = Vector2(72, 48)
	EtheriaAuthTheme.style_secondary_button(dodge_btn)
	dodge_btn.pressed.connect(func() -> void:
		if _player != null and is_instance_valid(_player):
			_player.velocity += -_player.global_transform.basis.z * 6.0
	)
	act_row.add_child(dodge_btn)

	var pot_btn := Button.new()
	pot_btn.text = "POTION"
	pot_btn.custom_minimum_size = Vector2(72, 48)
	EtheriaAuthTheme.style_secondary_button(pot_btn)
	pot_btn.pressed.connect(func() -> void:
		if _player != null and is_instance_valid(_player):
			var inv := get_tree().get_first_node_in_group("inventory_manager")
			if inv != null and inv.has_method("use_quick_potion"):
				inv.use_quick_potion("hp")
	)
	act_row.add_child(pot_btn)

	var dash_btn := Button.new()
	dash_btn.text = ""
	dash_btn.icon = load("res://assets/ui/skill_icons/archer/evasive_step.png") as Texture2D
	dash_btn.tooltip_text = "Dash / Dodge"
	dash_btn.custom_minimum_size = Vector2(52, 48)
	dash_btn.expand_icon = true
	KenneyUIBridge.style_button(dash_btn, "default")
	dash_btn.pressed.connect(func() -> void:
		if _player != null and is_instance_valid(_player):
			_player.trigger_dash()
	)
	act_row.add_child(dash_btn)

	var mnt_btn := Button.new()
	mnt_btn.text = "MOUNT"
	mnt_btn.custom_minimum_size = Vector2(72, 48)
	EtheriaAuthTheme.style_secondary_button(mnt_btn)
	mnt_btn.pressed.connect(func() -> void:
		if _player != null and is_instance_valid(_player):
			var wh := get_tree().get_first_node_in_group("world_hud")
			if wh != null and wh.has_method("get_mount_manager"):
				var mm: MountManager = wh.get_mount_manager()
				if mm != null:
					mm.toggle_quick_mount(_player)
	)
	act_row.add_child(mnt_btn)

	var inter_btn := Button.new()
	inter_btn.text = "USE (E)"
	inter_btn.custom_minimum_size = Vector2(72, 48)
	EtheriaAuthTheme.style_secondary_button(inter_btn)
	inter_btn.pressed.connect(func() -> void:
		if _player != null:
			_player.trigger_interact_if_available()
	)
	act_row.add_child(inter_btn)

	var atk_btn := Button.new()
	atk_btn.text = "ATK"
	atk_btn.custom_minimum_size = Vector2(72, 72)
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(0.10, 0.30, 0.42, 0.92)
	asb.border_color = EtheriaAuthTheme.COL_GOLD_BRIGHT
	asb.set_border_width_all(3)
	asb.set_corner_radius_all(36)
	atk_btn.add_theme_stylebox_override("normal", asb)
	atk_btn.add_theme_stylebox_override("hover", asb)
	atk_btn.add_theme_stylebox_override("pressed", asb)
	atk_btn.pressed.connect(func() -> void:
		if _sc != null:
			_sc.activate_basic_attack()
	)
	act_row.add_child(atk_btn)


func _on_joy_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var pressed := (event as InputEventScreenTouch).pressed if event is InputEventScreenTouch else (event as InputEventMouseButton).pressed
		_joy_active = pressed
		_joy_center = _joy_bg.size * 0.5
		if not pressed:
			_touch_move_vec = Vector2.ZERO
			_joy_knob.position = _joy_center - _joy_knob.size * 0.5
	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and _joy_active:
		var pos: Vector2 = (event as InputEventScreenDrag).position if event is InputEventScreenDrag else (event as InputEventMouseMotion).position
		var off := pos - _joy_center
		var max_r := 44.0
		if off.length() > max_r:
			off = off.normalized() * max_r
		_joy_knob.position = _joy_center + off - _joy_knob.size * 0.5
		_touch_move_vec = (off / max_r) * clampf(joystick_sensitivity, 0.5, 2.0)


func set_control_scale(s: float) -> void:
	_control_scale = clampf(s, 0.75, 1.45)
	if _joy_bg != null:
		_joy_bg.scale = Vector2(_control_scale, _control_scale)
	if _right_box != null:
		_right_box.scale = Vector2(_control_scale, _control_scale)


func get_touch_move_vector() -> Vector2:
	return _touch_move_vec


func switch_skill_page() -> void:
	_skill_page = (_skill_page + 1) % 2
	if _page_btn != null:
		_page_btn.text = "PAGE %d/2" % (_skill_page + 1)
	_refresh_skill_buttons()


func _refresh_skill_buttons() -> void:
	if _stm == null:
		return
	var tree := SkillTreeCatalog.get_tree_for_class(_stm.get_class_id())
	var by_id: Dictionary = {}
	for sk in tree:
		by_id[sk.skill_id] = sk
	var page := _stm.get_hotbar_page(_skill_page)
	for i in range(_skill_btns.size()):
		if i < page.size():
			var sid := str(page[i])
			var sk := by_id.get(sid, null) as SkillData
			if sk != null and not sk.icon_path.is_empty() and ResourceLoader.exists(sk.icon_path):
				_skill_btns[i].icon = load(sk.icon_path) as Texture2D
				_skill_btns[i].text = ""
			else:
				_skill_btns[i].icon = null
				_skill_btns[i].text = sid.split("_")[-1].left(5).to_upper()
			_skill_btns[i].disabled = false
		else:
			_skill_btns[i].icon = null
			_skill_btns[i].text = "-"
			_skill_btns[i].disabled = true


func _activate_touch_skill(idx: int) -> void:
	if _sc == null or _stm == null:
		return
	var page := _stm.get_hotbar_page(_skill_page)
	if idx < page.size():
		_sc.activate_skill(str(page[idx]))


func toggle_auto_attack() -> void:
	_auto_attack = not _auto_attack
	if _auto_btn != null:
		_auto_btn.text = "AUTO: ON" if _auto_attack else "AUTO: OFF"


func is_auto_attack_enabled() -> bool:
	return _auto_attack


func select_nearest_target() -> Node3D:
	if _player == null or not is_inside_tree():
		return null
	var best: Node3D = null
	var best_d := 22.0
	for n in get_tree().get_nodes_in_group("practice_targets"):
		if n is Node3D and (not n.has_method("is_alive") or n.is_alive()):
			var d := _player.global_position.distance_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = n as Node3D
	set_selected_target(best)
	return best


func set_selected_target(t: Node3D) -> void:
	_selected_target = t
	_update_target_ui()


func _update_target_ui() -> void:
	if _target_box == null:
		return
	if _selected_target == null or not is_instance_valid(_selected_target) or (_selected_target.has_method("is_alive") and not _selected_target.is_alive()):
		_selected_target = null
		_target_box.visible = false
		return
	_target_box.visible = true
	var tname: String = str(_selected_target.get("target_name")) if _selected_target.get("target_name") != null else String(_selected_target.name)
	_target_lbl.text = tname
	if _selected_target.get("max_hp") != null and _selected_target.get("current_hp") != null:
		_target_bar.max_value = maxi(int(_selected_target.get("max_hp")), 1)
		_target_bar.value = int(_selected_target.get("current_hp"))


func _process(delta: float) -> void:
	_update_target_ui()
	if not _auto_attack or _player == null or _player.is_dead() or _sc == null:
		return
	_auto_cd = maxf(_auto_cd - delta, 0.0)
	if _selected_target == null:
		select_nearest_target()
	if _selected_target != null and _auto_cd <= 0.0:
		var dist := _player.global_position.distance_to(_selected_target.global_position)
		if dist <= 3.8:
			_auto_cd = 1.0
			_sc.activate_basic_attack()
