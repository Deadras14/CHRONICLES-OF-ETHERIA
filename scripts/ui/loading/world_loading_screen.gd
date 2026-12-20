class_name WorldLoadingScreen
extends Control
## Cinematic World Entry Loading Screen using Godot 4.8 ResourceLoader threaded loading.
## Displays real threaded progress, destination branding, character identity,
## implemented gameplay tips, and Retry / Return to Character Select error recovery.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const GAMEPLAY_TIPS: Array[String] = [
	"Press H at any time to hide or restore the gameplay HUD.",
	"Press Tab to expand the compact navigation menu for Inventory, Map, and Boutique.",
	"Explore Asteria and the First Frontier to discover Ancient Core Inscriptions.",
	"Clerics can cast Resurrection (Key 5) to revive fallen party members.",
	"Visit the World Map (M) to track active Public Events and World Bosses.",
]

var _target_path: String = ""
var _char_data: Dictionary = {}
var _return_scene_path: String = "res://scenes/characters/character_selection.tscn"
var _loading_active: bool = false
var _elapsed: float = 0.0
var _timeout_sec: float = 25.0

var _dest_lbl: Label
var _char_lbl: Label
var _preview_root: Node3D
var _status_lbl: Label
var _bar: ProgressBar
var _tip_lbl: Label
var _err_box: HBoxContainer
var _err_lbl: Label
var _retry_btn: Button
var _back_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.035, 0.075, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 340)
	card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var brand := Label.new()
	brand.text = "CHRONICLES OF ETHERIA"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		brand.add_theme_font_override("font", f_title)
	brand.add_theme_font_size_override("font_size", 24)
	brand.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	vbox.add_child(brand)

	_dest_lbl = Label.new()
	_dest_lbl.text = "ETHERIA — THE FIRST FRONTIER\nTOWN OF ASTERIA"
	_dest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_dest_lbl.add_theme_font_override("font", f_title)
	_dest_lbl.add_theme_font_size_override("font_size", 15)
	_dest_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_dest_lbl)

	var pvc := SubViewportContainer.new()
	pvc.custom_minimum_size = Vector2(200, 160)
	pvc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pvc.stretch = true
	vbox.add_child(pvc)

	var svp := SubViewport.new()
	svp.size = Vector2i(200, 160)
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

	_char_lbl = Label.new()
	_char_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_char_lbl.add_theme_font_override("font", f_body)
	_char_lbl.add_theme_font_size_override("font_size", 14)
	_char_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	vbox.add_child(_char_lbl)

	_bar = ProgressBar.new()
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.custom_minimum_size = Vector2(520, 18)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.add_theme_stylebox_override("fill", EtheriaAuthTheme.make_bar_style(EtheriaAuthTheme.COL_GOLD))
	vbox.add_child(_bar)

	_status_lbl = Label.new()
	_status_lbl.text = "Preparing world resources..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_status_lbl.add_theme_font_override("font", f_body)
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	vbox.add_child(_status_lbl)

	_tip_lbl = Label.new()
	_tip_lbl.text = "Tip: %s" % GAMEPLAY_TIPS[randi() % GAMEPLAY_TIPS.size()]
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_tip_lbl.add_theme_font_override("font", f_body)
	_tip_lbl.add_theme_font_size_override("font_size", 12)
	_tip_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	vbox.add_child(_tip_lbl)

	_err_lbl = Label.new()
	_err_lbl.visible = false
	_err_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_err_lbl.add_theme_font_size_override("font_size", 13)
	_err_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR)
	vbox.add_child(_err_lbl)

	_err_box = HBoxContainer.new()
	_err_box.visible = false
	_err_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_err_box.add_theme_constant_override("separation", 12)
	vbox.add_child(_err_box)

	_retry_btn = Button.new()
	_retry_btn.text = "RETRY"
	_retry_btn.custom_minimum_size = Vector2(140, 38)
	EtheriaAuthTheme.style_primary_button(_retry_btn)
	_retry_btn.pressed.connect(_start_threaded_load)
	_err_box.add_child(_retry_btn)

	_back_btn = Button.new()
	_back_btn.text = "CHARACTER SELECT"
	_back_btn.custom_minimum_size = Vector2(180, 38)
	EtheriaAuthTheme.style_secondary_button(_back_btn)
	_back_btn.pressed.connect(func() -> void:
		if is_inside_tree() and ResourceLoader.exists(_return_scene_path):
			get_tree().change_scene_to_file(_return_scene_path)
	)
	_err_box.add_child(_back_btn)


func start_world_load(target_scene_path: String, char_data: Dictionary, destination_title: String = "ETHERIA — THE FIRST FRONTIER\nTOWN OF ASTERIA") -> void:
	if _loading_active:
		return
	_target_path = target_scene_path
	_char_data = char_data.duplicate()
	if _dest_lbl != null:
		_dest_lbl.text = destination_title
	if _char_lbl != null:
		var cname := str(_char_data.get("name", ""))
		var ccls := str(_char_data.get("class_id", "")).capitalize()
		var clv := int(_char_data.get("level", 1))
		_char_lbl.text = "Entering as %s  •  Lv. %d %s" % [cname, clv, ccls] if not cname.is_empty() else ""
	if _preview_root != null:
		for c in _preview_root.get_children():
			c.queue_free()
		var mpath := ClassCatalog.get_model_path(str(_char_data.get("class_id", "warrior")).to_lower())
		if not mpath.is_empty() and ResourceLoader.exists(mpath):
			var scn := load(mpath) as PackedScene
			if scn != null:
				var inst := scn.instantiate() as Node3D
				if inst != null:
					inst.rotation.y = deg_to_rad(18.0)
					_preview_root.add_child(inst)
					var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
					if ap != null and ap.has_animation("Idle"):
						var anim := ap.get_animation("Idle")
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						ap.play("Idle")
	_start_threaded_load()


func _start_threaded_load() -> void:
	_err_lbl.visible = false
	_err_box.visible = false
	_elapsed = 0.0

	if _char_data.is_empty() or int(_char_data.get("id", 0)) <= 0:
		_fail_load("Invalid character selection. Please choose a character.")
		return
	if _target_path.is_empty() or not ResourceLoader.exists(_target_path):
		_fail_load("Missing world resource: %s" % _target_path)
		return

	var err := ResourceLoader.load_threaded_request(_target_path)
	if err != OK:
		_fail_load("Failed to start world resource loader (code %d)." % err)
		return
	_loading_active = true
	_status_lbl.text = "Loading world scene..."


func _process(delta: float) -> void:
	if not _loading_active:
		return
	_elapsed += delta
	if _elapsed >= _timeout_sec:
		_fail_load("World loading timed out. Please retry.")
		return

	var prog := []
	var st := ResourceLoader.load_threaded_get_status(_target_path, prog)
	if not prog.is_empty():
		_bar.value = float(prog[0]) * 100.0

	match st:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_status_lbl.text = "Loading world resources... %d%%" % int(_bar.value)
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading_active = false
			_bar.value = 100.0
			_status_lbl.text = "World ready!"
			var packed := ResourceLoader.load_threaded_get(_target_path) as PackedScene
			if packed == null:
				_fail_load("Loaded world resource was invalid.")
				return
			if is_inside_tree():
				get_tree().change_scene_to_packed(packed)
				queue_free()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_fail_load("Failed to load world scene. Check network or game files.")


func _fail_load(msg: String) -> void:
	_loading_active = false
	_status_lbl.text = "World Entry Failed"
	_err_lbl.text = msg
	_err_lbl.visible = true
	_err_box.visible = true
