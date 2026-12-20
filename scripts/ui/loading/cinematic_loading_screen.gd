class_name CinematicLoadingScreen
extends CanvasLayer

## Cinematic animated loading screen between Login/Realm Selection and
## the Character Selection Lobby. Uses real Godot 4.8 ResourceLoader threaded
## loading, rotating gameplay tips, error/retry recovery, and seamless music handoff.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const WorldBackdropScript := preload("res://scripts/ui/login/auth_world_backdrop.gd")

const CHAR_SELECT_SCENE_PATH := "res://scenes/characters/character_selection_screen.tscn"
const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const LOAD_TIMEOUT_SECONDS := 18.0

const REQUIRED_RESOURCES: Array[Dictionary] = [
	{"path": "res://scenes/characters/character_selection_screen.tscn", "label": "Loading character lobby..."},
	{"path": "res://scenes/characters/character_preview_stage.tscn", "label": "Preparing showcase environment..."},
	{"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb", "label": "Loading Warrior & Knight models..."},
	{"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb", "label": "Loading Mage & Cleric models..."},
	{"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb", "label": "Loading Archer & Ranger models..."},
	{"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb", "label": "Loading Thief & Rogue models..."},
	{"path": "res://scenes/characters/effects/warrior_selection_effect.tscn", "label": "Loading Warrior showcase effects..."},
	{"path": "res://scenes/characters/effects/mage_selection_effect.tscn", "label": "Loading Mage arcane effects..."},
	{"path": "res://scenes/characters/effects/archer_selection_effect.tscn", "label": "Loading Archer wind effects..."},
	{"path": "res://scenes/characters/effects/thief_selection_effect.tscn", "label": "Loading Thief shadow effects..."},
	{"path": "res://scenes/characters/effects/cleric_selection_effect.tscn", "label": "Loading Cleric divine effects..."},
]

const LOADING_TIPS: Array[String] = [
	"Explore Asteria to discover your first adventures.",
	"Complete quests to earn experience and gold.",
	"Your character can reach Level 100 across the world of Etheria.",
	"Visit the Class Trial Arena to practice your class abilities.",
	"Different classes offer distinct combat styles and skills.",
]

var _root: Control
var _arcane_sigil: ColorRect
var _arcane_mat: ShaderMaterial
var _progress_bar: ProgressBar
var _stage_label: Label
var _percent_label: Label
var _tip_label: Label
var _error_panel: PanelContainer
var _error_label: Label

var _resource_list: Array[Dictionary] = []
var _current_index: int = 0
var _loaded_cache: Dictionary = {}
var _loading_active: bool = false
var _failed: bool = false
var _elapsed: float = 0.0
var _tip_timer: float = 0.0
var _tip_index: int = 0


func _ready() -> void:
	_build_ui()
	_fade_in()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_character_select_music(1.2)
	start_loading(REQUIRED_RESOURCES)


func start_loading(resources: Array[Dictionary]) -> void:
	_resource_list = resources.duplicate(true)
	_current_index = 0
	_loaded_cache.clear()
	_failed = false
	_elapsed = 0.0
	_loading_active = not _resource_list.is_empty()
	if _error_panel != null:
		_error_panel.visible = false
	if _progress_bar != null:
		_progress_bar.value = 0.0
	if _loading_active:
		_request_next_resource()


func _process(delta: float) -> void:
	if _arcane_mat != null:
		var pulse := 0.55 + 0.30 * sin(_elapsed * 3.0)
		_arcane_mat.set_shader_parameter("alpha_mult", pulse)

	if not _loading_active or _failed:
		return

	_elapsed += delta
	_tip_timer += delta
	if _tip_timer >= 3.2:
		_tip_timer = 0.0
		_tip_index = (_tip_index + 1) % LOADING_TIPS.size()
		if _tip_label != null:
			_tip_label.text = "TIP: " + LOADING_TIPS[_tip_index]

	if _elapsed >= LOAD_TIMEOUT_SECONDS:
		_handle_load_failure("Loading timed out while preparing world resources.")
		return

	if _current_index >= _resource_list.size():
		_finish_loading()
		return

	var entry: Dictionary = _resource_list[_current_index]
	var path := str(entry["path"])
	var progress_arr: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_arr)

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var sub := float(progress_arr[0]) if not progress_arr.is_empty() else 0.0
			_update_progress_ui((float(_current_index) + sub) / float(_resource_list.size()))
		ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(path)
			if res == null:
				_handle_load_failure("Loaded resource was null: " + path)
				return
			_loaded_cache[path] = res
			_current_index += 1
			_update_progress_ui(float(_current_index) / float(_resource_list.size()))
			if _current_index >= _resource_list.size():
				_finish_loading()
			else:
				_request_next_resource()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_handle_load_failure("Failed to load required resource: " + path.get_file())


func _request_next_resource() -> void:
	if _current_index >= _resource_list.size():
		return
	var entry: Dictionary = _resource_list[_current_index]
	var path := str(entry["path"])
	if _stage_label != null:
		_stage_label.text = str(entry.get("label", "Loading world..."))
	if not ResourceLoader.exists(path):
		_handle_load_failure("Missing required resource: " + path)
		return
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		_handle_load_failure("Could not start threaded load for: " + path.get_file())


func _update_progress_ui(fraction: float) -> void:
	var pct := clampf(fraction * 100.0, 0.0, 100.0)
	if _progress_bar != null:
		_progress_bar.value = pct
	if _percent_label != null:
		_percent_label.text = "%d%%" % int(round(pct))


func _finish_loading() -> void:
	_loading_active = false
	_update_progress_ui(1.0)
	if _stage_label != null:
		_stage_label.text = "Entering character showcase..."
	var packed := _loaded_cache.get(CHAR_SELECT_SCENE_PATH, null) as PackedScene
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree():
		return
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(CHAR_SELECT_SCENE_PATH)


func _handle_load_failure(message: String) -> void:
	_failed = true
	_loading_active = false
	if _stage_label != null:
		_stage_label.text = "Unable to load world resources"
	if _error_label != null:
		_error_label.text = message
	if _error_panel != null:
		_error_panel.visible = true


func _fade_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	var backdrop := WorldBackdropScript.new()
	_root.add_child(backdrop)

	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.03, 0.07, 0.52)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(scrim)

	# Stage 2: Rotating Arcane Rune Sigil Ring behind the branding
	var rune_center := CenterContainer.new()
	rune_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	rune_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rune_center)

	_arcane_sigil = ColorRect.new()
	_arcane_sigil.custom_minimum_size = Vector2(360, 360)
	_arcane_sigil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sigil_shader := Shader.new()
	sigil_shader.code = """
shader_type canvas_item;
uniform float alpha_mult = 0.65;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring1 = smoothstep(0.028, 0.0, abs(r - 0.86));
	float ring2 = smoothstep(0.020, 0.0, abs(r - 0.68));
	float runes = smoothstep(0.55, 0.92, cos((a + TIME * 0.55) * 12.0)) * smoothstep(0.045, 0.0, abs(r - 0.77));
	float hex = smoothstep(0.018, 0.0, abs(r - (0.48 + 0.12 * cos((a - TIME * 0.4) * 6.0))));
	float mask = clamp(ring1 + ring2 + runes + hex, 0.0, 1.0) * smoothstep(1.0, 0.85, r);
	vec3 col = mix(vec3(0.32, 0.72, 1.0), vec3(0.95, 0.82, 0.42), runes);
	COLOR = vec4(col, mask * alpha_mult);
}
"""
	_arcane_mat = ShaderMaterial.new()
	_arcane_mat.shader = sigil_shader
	_arcane_sigil.material = _arcane_mat
	rune_center.add_child(_arcane_sigil)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Center branding
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var brand_box := VBoxContainer.new()
	brand_box.add_theme_constant_override("separation", 10)
	center.add_child(brand_box)

	var title := Label.new()
	title.text = "CHRONICLES OF ETHERIA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.95))
	title.add_theme_constant_override("outline_size", 6)
	brand_box.add_child(title)

	var sub := Label.new()
	sub.text = "A WORLD BEYOND THE VEIL"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		sub.add_theme_font_override("font", f_title)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	brand_box.add_child(sub)

	var dev := Label.new()
	dev.text = "Developed by Ralph Emerson Almarez"
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		dev.add_theme_font_override("font", f_body)
	dev.add_theme_font_size_override("font_size", 14)
	dev.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	brand_box.add_child(dev)

	# Bottom loading bar + tips
	var bot_panel := PanelContainer.new()
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_left = 140
	bot_panel.offset_right = -140
	bot_panel.offset_top = -155
	bot_panel.offset_bottom = -28
	bot_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	_root.add_child(bot_panel)

	var bot_vbox := VBoxContainer.new()
	bot_vbox.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bot_vbox)

	var status_row := HBoxContainer.new()
	bot_vbox.add_child(status_row)

	_stage_label = Label.new()
	_stage_label.text = "Loading world..."
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		_stage_label.add_theme_font_override("font", f_body)
	_stage_label.add_theme_font_size_override("font_size", 15)
	_stage_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	status_row.add_child(_stage_label)

	_percent_label = Label.new()
	_percent_label.text = "0%"
	if f_title != null:
		_percent_label.add_theme_font_override("font", f_title)
	_percent_label.add_theme_font_size_override("font_size", 14)
	_percent_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	status_row.add_child(_percent_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 14)
	bot_vbox.add_child(_progress_bar)

	_tip_label = Label.new()
	_tip_label.text = "TIP: " + LOADING_TIPS[0]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_tip_label.add_theme_font_override("font", f_body)
	_tip_label.add_theme_font_size_override("font_size", 13)
	_tip_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	bot_vbox.add_child(_tip_label)

	# Error recovery modal (hidden unless load fails)
	_error_panel = PanelContainer.new()
	_error_panel.visible = false
	_error_panel.set_anchors_preset(Control.PRESET_CENTER)
	_error_panel.offset_left = -240
	_error_panel.offset_right = 240
	_error_panel.offset_top = -100
	_error_panel.offset_bottom = 100
	_error_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	_root.add_child(_error_panel)

	var err_box := VBoxContainer.new()
	err_box.add_theme_constant_override("separation", 10)
	_error_panel.add_child(err_box)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_error_label.add_theme_font_override("font", f_body)
	_error_label.add_theme_font_size_override("font_size", 14)
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
	err_box.add_child(_error_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	err_box.add_child(btn_row)

	var retry_btn := Button.new()
	retry_btn.text = "RETRY"
	EtheriaAuthTheme.style_primary_button(retry_btn)
	retry_btn.custom_minimum_size = Vector2(140, 40)
	retry_btn.pressed.connect(func() -> void: start_loading(REQUIRED_RESOURCES))
	btn_row.add_child(retry_btn)

	var back_btn := Button.new()
	back_btn.text = "RETURN TO LOGIN"
	EtheriaAuthTheme.style_secondary_button(back_btn)
	back_btn.custom_minimum_size = Vector2(170, 40)
	back_btn.pressed.connect(func() -> void:
		if is_inside_tree():
			get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
	)
	btn_row.add_child(back_btn)
