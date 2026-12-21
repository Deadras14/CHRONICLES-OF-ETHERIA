class_name CharacterPreviewStage
extends Control

## Reusable 3D character preview stage for Character Selection & Creation.
## Supports real KayKit model loading, idle animation, drag/button rotation,
## headgear/cape/weapon-style toggles, outfit tinting, and clean resource cleanup.

const FLOOR_TILE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_large.gltf"
const PILLAR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/pillar_decorated.gltf"
const WALL_ARCHED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_arched.gltf"
const WALL_WINDOW := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_archedwindow_open.gltf"
const BANNER_TRIPLE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/banner_triple_blue.gltf"
const TORCH_STAND := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/torch_stand.glb"

const IDLE_REST_YAW := deg_to_rad(14.0)

const EFFECT_SCENES := {
	"warrior": "res://scenes/characters/effects/warrior_selection_effect.tscn",
	"mage": "res://scenes/characters/effects/mage_selection_effect.tscn",
	"archer": "res://scenes/characters/effects/archer_selection_effect.tscn",
	"thief": "res://scenes/characters/effects/thief_selection_effect.tscn",
	"cleric": "res://scenes/characters/effects/cleric_selection_effect.tscn",
}

var _sub_viewport: SubViewport
var _world: Node3D
var _camera: Camera3D
var _default_cam_dist: float = 6.2
var _zoom_offset: float = 0.0
var _min_zoom_offset: float = -1.6
var _max_zoom_offset: float = 2.4
var _cam_target := Vector3(0.0, 1.25, 0.0)
var _cam_pullback: float = 0.0
var _character_pivot: Node3D
var _current_model: Node3D
var _current_class_id: String = "warrior"
var _current_model_class: String = ""
var _current_variant: String = ""
var _current_gender: String = "male"
var _rune_ring: MeshInstance3D
var _crystal_pivot: Node3D
var _torch_lights: Array[OmniLight3D] = []
var _scene_cache: Dictionary = {}
var _effect_anchor: Node3D
var _active_effect: ClassSelectionEffect
var _weapon_glint: MeshInstance3D
var _anim_return_token: int = 0
var _effect_cache: Dictionary = {}
var _dragging: bool = false
var _last_drag_x: float = 0.0
var _target_yaw: float = IDLE_REST_YAW
var _idle_return_delay: float = 0.0
var _idle_fidget_timer: float = 7.5
var _auto_rotate_enabled: bool = true
var _time: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_stage()


func _process(delta: float) -> void:
	_time += delta
	if _idle_return_delay > 0.0:
		_idle_return_delay = maxf(_idle_return_delay - delta, 0.0)
	elif not _dragging and _auto_rotate_enabled:
		_target_yaw = wrapf(_target_yaw + delta * 0.16, -PI, PI)

	if _character_pivot != null:
		_character_pivot.rotation.y = lerp_angle(_character_pivot.rotation.y, _target_yaw, clampf(10.0 * delta, 0.0, 1.0))
		# Subtle living breathing & weight-shift posture while staying planted on the dais
		_character_pivot.position.y = 0.20 + sin(_time * 1.8) * 0.008
		_character_pivot.rotation.z = sin(_time * 0.85) * 0.012

	if _current_model != null and is_instance_valid(_current_model):
		_idle_fidget_timer -= delta
		if _idle_fidget_timer <= 0.0:
			_idle_fidget_timer = randf_range(7.5, 11.5)
			_play_subtle_idle_fidget()

	if _rune_ring != null:
		_rune_ring.rotation.y += delta * 0.16
	if _crystal_pivot != null:
		_crystal_pivot.rotation.y += delta * 0.42
		_crystal_pivot.position.y = 4.5 + sin(_time * 1.4) * 0.16
	if _camera != null:
		_cam_pullback = lerpf(_cam_pullback, 0.0, clampf(4.5 * delta, 0.0, 1.0))
		var dist := clampf(_default_cam_dist + _zoom_offset + _cam_pullback, 3.0, 9.5)
		var cam_height := _cam_target.y + dist * 0.14
		var desired := Vector3(sin(_time * 0.30) * 0.08, cam_height + cos(_time * 0.25) * 0.03, dist)
		desired.y = maxf(desired.y, 0.55)
		desired.z = clampf(desired.z, 2.8, 9.5)
		_camera.position = _camera.position.lerp(desired, clampf(8.0 * delta, 0.0, 1.0))
		_camera.look_at(_cam_target, Vector3.UP)
	for i in _torch_lights.size():
		var light := _torch_lights[i]
		if is_instance_valid(light):
			light.light_energy = 3.8 * (1.0 + sin(_time * 7.1 + float(i) * 2.2) * 0.1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
			if not mb.pressed:
				_idle_return_delay = 4.0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_offset = clampf(_zoom_offset - 0.45, _min_zoom_offset, _max_zoom_offset)
			_idle_return_delay = 4.0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_offset = clampf(_zoom_offset + 0.45, _min_zoom_offset, _max_zoom_offset)
			_idle_return_delay = 4.0
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_target_yaw += dx * 0.012
		_idle_return_delay = 4.0


func rotate_by(radians: float) -> void:
	_target_yaw += radians
	_idle_return_delay = 4.5


func get_camera_distance() -> float:
	return _camera.position.distance_to(_cam_target) if _camera != null else _default_cam_dist


func _play_subtle_idle_fidget() -> void:
	if _current_model == null:
		return
	var ap := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or ap.current_animation != "Idle":
		return
	var candidates := ["Cheer", "Interact"]
	if _current_class_id == "warrior":
		candidates = ["2H_Melee_Idle", "Interact", "Cheer"]
	elif _current_class_id == "archer":
		candidates = ["2H_Ranged_Aiming", "Interact"]
	for c in candidates:
		if ap.has_animation(c):
			var anim := ap.get_animation(c)
			var dur := 1.4
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
				dur = clampf(anim.length, 0.8, 1.8)
			ap.play(c, 0.22)
			_schedule_idle_return(dur)
			return


func reset_rotation() -> void:
	_target_yaw = IDLE_REST_YAW
	_idle_return_delay = 0.0


func show_character(class_id: String, appearance: Dictionary) -> void:
	if _character_pivot == null:
		return
	_current_class_id = class_id.to_lower()
	var cdef := ClassCatalog.get_class_def(class_id)
	var default_app: Dictionary = cdef.get("default_appearance", {})
	var gender := str(appearance.get("appearance_type", "male")).to_lower()
	var resolved := CharacterModelRegistry.resolve(class_id, gender, str(appearance.get("model_variant", "")))
	var variant := str(resolved.get("variant", default_app.get("model_variant", "knight")))
	var model_path := str(resolved.get("path", ClassCatalog.get_model_path(variant)))

	if _current_model == null or _current_variant != variant or _current_gender != gender or _current_model_class != _current_class_id:
		_clear_model()
		# Preserve user's camera zoom & rotation when switching Male <-> Female or class!
		var scene: PackedScene = _scene_cache.get(model_path, null) as PackedScene
		if scene == null:
			scene = load(model_path) as PackedScene
			if scene != null:
				_scene_cache[model_path] = scene
		if scene == null:
			push_warning("CharacterPreviewStage: failed to load model at " + model_path)
			return
		var inst := scene.instantiate() as Node3D
		if inst == null:
			return
		inst.scale = Vector3.ONE
		_character_pivot.add_child(inst)
		_current_model = inst
		_current_variant = variant
		_current_gender = gender
		_current_model_class = _current_class_id
		var anim_player := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if anim_player != null and anim_player.has_animation("Idle"):
			var anim := anim_player.get_animation("Idle")
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			anim_player.play("Idle")

	_apply_appearance(class_id, appearance, default_app)
	CharacterModelRegistry.apply_modular_head_if_needed(_current_model, resolved)
	var eq_items: Dictionary = {}
	var app_eq: Variant = appearance.get("equipped_items", null)
	if app_eq is Dictionary and not (app_eq as Dictionary).is_empty():
		eq_items = app_eq as Dictionary
	else:
		var gw := get_node_or_null("/root/AuthGateway")
		if gw != null:
			var sel_char: Variant = gw.get("selected_character")
			if sel_char is Dictionary and str((sel_char as Dictionary).get("class_id", "")).to_lower() == class_id.to_lower():
				var sel_eq: Variant = (sel_char as Dictionary).get("equipped_items", {})
				if sel_eq is Dictionary:
					eq_items = sel_eq as Dictionary
	if not eq_items.is_empty():
		EquipmentAppearanceManager.apply_equipped_appearance(_current_model, eq_items)
	EquipmentVfxController.apply_equipment_vfx(_current_model, eq_items)
	var wings_path := str(appearance.get("equipped_wings", ""))
	if wings_path.is_empty():
		var gw_w := get_node_or_null("/root/AuthGateway")
		if gw_w != null and gw_w.get("selected_character") is Dictionary:
			var sc_w: Dictionary = gw_w.get("selected_character")
			if str(sc_w.get("class_id", "")).to_lower() == class_id.to_lower():
				wings_path = str(sc_w.get("equipped_wings", ""))
	if not wings_path.is_empty() and ResourceLoader.exists(wings_path) and _current_model != null:
		var wsc := load(wings_path) as PackedScene
		var skel := _current_model.find_child("Skeleton3D", true, false) as Skeleton3D
		if wsc != null and skel != null:
			var chest_idx := skel.find_bone("chest")
			if chest_idx >= 0:
				var ba := BoneAttachment3D.new()
				ba.name = "PreviewCosmeticWings"
				ba.bone_name = skel.get_bone_name(chest_idx)
				skel.add_child(ba)
				var winst := wsc.instantiate() as Node3D
				if winst != null:
					winst.scale = Vector3.ONE * 1.9
					winst.position = Vector3(0.0, 0.15, -0.25)
					ba.add_child(winst)
	_fit_camera_to_model(_current_model)


func _fit_camera_to_model(model: Node3D) -> void:
	if model == null or _camera == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	var min_y := 0.0
	var max_y := 2.1
	var found := false
	for m in meshes:
		if not m.visible or m.mesh == null:
			continue
		var aabb := m.mesh.get_aabb()
		var local_top := m.position.y + aabb.position.y + aabb.size.y
		var local_bot := m.position.y + aabb.position.y
		if not found:
			min_y = local_bot
			max_y = local_top
			found = true
		else:
			min_y = minf(min_y, local_bot)
			max_y = maxf(max_y, local_top)
	var model_height := clampf(max_y - min_y, 1.8, 3.2)
	var center_y := 0.20 + min_y + model_height * 0.50
	_cam_target = Vector3(0.0, center_y + 0.06, 0.0)
	var half_fov_rad := deg_to_rad(_camera.fov * 0.5)
	var needed_dist := (model_height * 0.5) / tan(half_fov_rad)
	# Frame full character (~56-62% viewport height) with headroom & dais margin
	_default_cam_dist = clampf(needed_dist * 1.62, 5.4, 7.2)


func clear_character() -> void:
	clear_effect()
	_clear_model()


func clear_effect() -> void:
	_anim_return_token += 1
	if _weapon_glint != null and is_instance_valid(_weapon_glint):
		_weapon_glint.queue_free()
	_weapon_glint = null
	if _active_effect != null and is_instance_valid(_active_effect):
		_active_effect.stop_effect()
		_active_effect.queue_free()
	_active_effect = null


func play_character_reveal(class_id: String, appearance: Dictionary) -> void:
	show_character(class_id, appearance)
	_cam_pullback = 1.35
	_target_yaw = IDLE_REST_YAW
	_idle_return_delay = 3.5
	if _character_pivot != null:
		_character_pivot.rotation.y = IDLE_REST_YAW
	clear_effect()
	_spawn_class_effect(class_id)
	_attach_weapon_glint(class_id)
	var ap := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer if _current_model != null else null
	if ap != null and ap.has_animation("Cheer"):
		var anim := ap.get_animation("Cheer")
		var dur := 1.25
		if anim != null:
			anim.loop_mode = Animation.LOOP_NONE
			dur = clampf(anim.length, 0.8, 1.5)
		ap.play("Cheer", 0.16)
		_schedule_idle_return(dur)


func play_class_selection(class_id: String, appearance: Dictionary, play_showcase: bool = true) -> void:
	show_character(class_id, appearance)
	_cam_pullback = 0.25
	_target_yaw = IDLE_REST_YAW
	_idle_return_delay = 3.0
	if _character_pivot != null:
		_character_pivot.rotation.y = IDLE_REST_YAW

	clear_effect()
	if not play_showcase:
		return

	var cdef := ClassCatalog.get_class_def(class_id)
	var default_app: Dictionary = cdef.get("default_appearance", {})
	var weapon_style := str(appearance.get("weapon_style", default_app.get("weapon_style", "")))
	var anim_name := _resolve_selection_animation(class_id, weapon_style)

	var anim_player := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer if _current_model != null else null
	if anim_player != null and not anim_name.is_empty() and anim_player.has_animation(anim_name):
		var anim := anim_player.get_animation(anim_name)
		var duration: float = 1.2
		if anim != null:
			anim.loop_mode = Animation.LOOP_NONE
			duration = maxf(anim.length, 0.6)
		anim_player.play(anim_name, 0.16)
		_schedule_idle_return(duration)

	_spawn_class_effect(class_id)
	_attach_weapon_glint(class_id)


func _attach_weapon_glint(class_id: String) -> void:
	if _current_model == null:
		return
	var skel := _current_model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel == null:
		return
	var hand := skel.find_child("handslot_r", true, false) as BoneAttachment3D
	if hand == null:
		return
	var glint := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.08, 0.16, 0.08)
	glint.mesh = prism
	glint.position = Vector3(0.0, 0.28, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	match class_id:
		"warrior":
			mat.albedo_color = Color(1.0, 0.72, 0.25, 0.75)
		"mage":
			mat.albedo_color = Color(0.35, 0.85, 1.0, 0.82)
		"archer":
			mat.albedo_color = Color(0.30, 0.95, 0.58, 0.75)
		"thief":
			mat.albedo_color = Color(0.72, 0.35, 1.0, 0.78)
		_:
			mat.albedo_color = Color(1.0, 0.90, 0.45, 0.82)
	glint.material_override = mat
	hand.add_child(glint)
	_weapon_glint = glint


func _resolve_selection_animation(class_id: String, weapon_style: String) -> String:
	match class_id:
		"warrior":
			return "2H_Melee_Attack_Chop" if weapon_style == "greatsword" else "1H_Melee_Attack_Chop"
		"mage":
			return "Spellcast_Raise"
		"archer":
			return "1H_Ranged_Aiming" if weapon_style == "hand_crossbow" else "2H_Ranged_Aiming"
		"thief":
			return "Dualwield_Melee_Attack_Slice"
		"cleric":
			return "Spellcast_Long"
		_:
			return "Cheer"


func _schedule_idle_return(delay_sec: float) -> void:
	_anim_return_token += 1
	var token := _anim_return_token
	if not is_inside_tree():
		return
	var timer := get_tree().create_timer(delay_sec)
	timer.timeout.connect(_on_idle_return_timeout.bind(token))


func _on_idle_return_timeout(token: int) -> void:
	if token != _anim_return_token:
		return
	if _current_model == null or not is_instance_valid(_current_model):
		return
	var anim_player := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim_player != null and anim_player.has_animation("Idle"):
		var idle_anim := anim_player.get_animation("Idle")
		if idle_anim != null:
			idle_anim.loop_mode = Animation.LOOP_LINEAR
		anim_player.play("Idle", 0.25)


func play_skill_showcase(skill: SkillData) -> void:
	if skill == null or _current_model == null or _effect_anchor == null:
		return
	clear_effect()

	var anim_player := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim_player != null and anim_player.has_animation(skill.animation_name):
		var anim := anim_player.get_animation(skill.animation_name)
		var duration := 1.15
		if anim != null:
			anim.loop_mode = Animation.LOOP_NONE
			duration = maxf(anim.length, 0.65)
		anim_player.play(skill.animation_name, 0.14)
		_schedule_idle_return(duration)

	var origin := _effect_anchor.position
	var yaw := _character_pivot.rotation.y if _character_pivot != null else IDLE_REST_YAW
	var forward := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
	var target_pos := origin + forward * 2.6
	SeahillVfxBridge.play_skill_vfx(_world, skill, origin, target_pos, true)


func _spawn_class_effect(class_id: String) -> void:
	if _effect_anchor == null:
		return
	var scene_path := str(EFFECT_SCENES.get(class_id, ""))
	if scene_path.is_empty():
		return
	var scene: PackedScene = _effect_cache.get(scene_path, null) as PackedScene
	if scene == null:
		scene = load(scene_path) as PackedScene
		if scene != null:
			_effect_cache[scene_path] = scene
	if scene == null:
		push_warning("CharacterPreviewStage: failed to load effect scene " + scene_path)
		return
	var inst := scene.instantiate() as ClassSelectionEffect
	if inst == null:
		return
	_effect_anchor.add_child(inst)
	_active_effect = inst
	inst.play_effect()


func _clear_model() -> void:
	if _current_model != null and is_instance_valid(_current_model):
		if _character_pivot != null and _current_model.get_parent() == _character_pivot:
			_character_pivot.remove_child(_current_model)
		_current_model.queue_free()
	_current_model = null
	_current_variant = ""
	_current_model_class = ""


func _apply_appearance(class_id: String, appearance: Dictionary, default_app: Dictionary) -> void:
	if _current_model == null:
		return
	var show_headgear := bool(appearance.get("show_headgear", default_app.get("show_headgear", true)))
	var show_cape := bool(appearance.get("show_cape", default_app.get("show_cape", true)))
	var tint_id := str(appearance.get("outfit_tint", default_app.get("outfit_tint", "default")))
	var weapon_style := str(appearance.get("weapon_style", default_app.get("weapon_style", "sword_shield")))
	var tint_color := ClassCatalog.get_tint_color(tint_id)

	var visible_weapons := _weapons_for_style(class_id, _current_variant, weapon_style)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_current_model, meshes)

	for mi in meshes:
		var mname := String(mi.name)
		if mname.ends_with("_Helmet") or mname.ends_with("_Hat"):
			mi.visible = show_headgear
		elif mname.ends_with("_Cape"):
			mi.visible = show_cape
		elif _is_hand_mesh(mi):
			mi.visible = visible_weapons.has(mname)
		else:
			mi.visible = true

		# Apply subtle material modulation on character armor/clothing surfaces
		if not _is_hand_mesh(mi) and mi.mesh != null:
			_apply_tint(mi, tint_color)


func _apply_tint(mi: MeshInstance3D, tint_color: Color) -> void:
	if tint_color == Color.WHITE:
		mi.material_override = null
		return
	var mat := mi.get_active_material(0)
	if mat is BaseMaterial3D:
		var dup := mat.duplicate() as BaseMaterial3D
		dup.albedo_color = tint_color
		mi.material_override = dup


func _is_hand_mesh(mi: MeshInstance3D) -> bool:
	var p := mi.get_parent()
	return p != null and (String(p.name) == "handslot_l" or String(p.name) == "handslot_r")


func _weapons_for_style(class_id: String, variant: String, style: String) -> Array[String]:
	match class_id:
		"warrior":
			if variant == "barbarian":
				if style == "greatsword" or style == "axe_shield":
					return ["1H_Axe", "Barbarian_Round_Shield"]
				return ["1H_Axe", "1H_Axe_Offhand"]
			match style:
				"greatsword":
					return ["2H_Sword"]
				"axe_shield":
					return ["1H_Sword", "Spike_Shield"]
				_:
					return ["1H_Sword", "Badge_Shield"]
		"mage":
			if style == "wand_tome":
				return ["1H_Wand", "Spellbook_open"]
			return ["2H_Staff", "Spellbook"]
		"archer":
			if style == "hand_crossbow":
				return ["1H_Crossbow"]
			return ["2H_Crossbow"]
		"thief":
			if style == "dagger_throw":
				return ["Throwable", "Knife_Offhand"]
			return ["Knife", "Knife_Offhand"]
		"cleric":
			if style == "staff":
				return ["2H_Staff", "Spellbook_open"]
			return ["1H_Wand", "Spellbook_open"]
	return []


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


func _build_stage() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.own_world_3d = true
	_sub_viewport.handle_input_locally = false
	_sub_viewport.msaa_3d = Viewport.MSAA_4X
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_sub_viewport)

	_world = Node3D.new()
	_sub_viewport.add_child(_world)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.035, 0.085, 1.0)
	sky_mat.sky_horizon_color = Color(0.10, 0.14, 0.30, 1.0)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06, 1.0)
	sky_mat.ground_horizon_color = Color(0.07, 0.10, 0.22, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.42, 0.68, 1.0)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.14, 0.30, 1.0)
	env.fog_density = 0.03
	env_node.environment = env
	_world.add_child(env_node)

	_camera = Camera3D.new()
	_camera.fov = 38.0
	_camera.position = Vector3(0.0, _cam_target.y + _default_cam_dist * 0.14, _default_cam_dist)
	_camera.current = true
	_world.add_child(_camera)
	_camera.look_at(_cam_target, Vector3.UP)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34.0, -28.0, 0.0)
	key.light_color = Color(0.75, 0.85, 1.0, 1.0)
	key.light_energy = 1.75
	key.shadow_enabled = true
	_world.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
	rim.light_color = Color(1.0, 0.80, 0.48, 1.0)
	rim.light_energy = 1.35
	_world.add_child(rim)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.2, 2.0, 2.5)
	fill.light_color = Color(0.54, 0.46, 0.96, 1.0)
	fill.light_energy = 1.8
	fill.omni_range = 9.0
	_world.add_child(fill)

	# Courtyard floor, flanking colonnade, torches & distant fantasy citadel
	for gx in range(-3, 4):
		for gz in range(-4, 2):
			_spawn_gltf(_world, FLOOR_TILE, Vector3(gx * 4.0, 0.0, gz * 4.0))
	_spawn_gltf(_world, PILLAR_DECOR, Vector3(-3.6, 0.05, -2.6), Vector3.ZERO, Vector3(1.1, 1.4, 1.1))
	_spawn_gltf(_world, PILLAR_DECOR, Vector3(3.6, 0.05, -2.6), Vector3.ZERO, Vector3(1.1, 1.4, 1.1))
	_spawn_gltf(_world, WALL_WINDOW, Vector3(-5.8, 0.05, -9.5), Vector3.ZERO, Vector3(1.2, 1.4, 1.1))
	_spawn_gltf(_world, WALL_WINDOW, Vector3(5.8, 0.05, -9.5), Vector3.ZERO, Vector3(1.2, 1.4, 1.1))
	_spawn_gltf(_world, BANNER_TRIPLE, Vector3(-3.6, 2.2, -2.0), Vector3.ZERO, Vector3(0.8, 0.8, 0.8))
	_spawn_gltf(_world, BANNER_TRIPLE, Vector3(3.6, 2.2, -2.0), Vector3.ZERO, Vector3(0.8, 0.8, 0.8))
	_add_torch(Vector3(-2.5, 0.05, -1.9))
	_add_torch(Vector3(2.5, 0.05, -1.9))
	_build_citadel_backdrop()
	_build_particles()

	# Dais + gold rim + glowing rune ring
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.55
	dm.bottom_radius = 1.80
	dm.height = 0.2
	dais.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.15, 0.18, 0.26, 1.0)
	dmat.roughness = 0.7
	dais.material_override = dmat
	dais.position = Vector3(0.0, 0.1, 0.0)
	_world.add_child(dais)

	var rim_mesh_inst := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.50
	rm.outer_radius = 1.60
	rim_mesh_inst.mesh = rm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.86, 0.68, 0.34, 1.0)
	gmat.metallic = 0.7
	gmat.roughness = 0.3
	rim_mesh_inst.material_override = gmat
	rim_mesh_inst.position = Vector3(0.0, 0.2, 0.0)
	_world.add_child(rim_mesh_inst)

	_rune_ring = MeshInstance3D.new()
	var rring := TorusMesh.new()
	rring.inner_radius = 1.05
	rring.outer_radius = 1.14
	_rune_ring.mesh = rring
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.72, 1.0, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.32, 0.58, 1.0, 1.0)
	rmat.emission_energy_multiplier = 2.0
	_rune_ring.material_override = rmat
	_rune_ring.position = Vector3(0.0, 0.21, 0.0)
	_world.add_child(_rune_ring)

	_character_pivot = Node3D.new()
	_character_pivot.position = Vector3(0.0, 0.20, 0.0)
	_character_pivot.rotation.y = _target_yaw
	_world.add_child(_character_pivot)

	_effect_anchor = Node3D.new()
	_effect_anchor.position = Vector3(0.0, 0.20, 0.0)
	_world.add_child(_effect_anchor)


func _spawn_gltf(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)


func _add_torch(pos: Vector3) -> void:
	_spawn_gltf(_world, TORCH_STAND, pos, Vector3.ZERO, Vector3(1.18, 1.18, 1.18))
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.13
	fm.height = 0.30
	flame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
	flame.material_override = fmat
	flame.position = pos + Vector3(0.0, 1.72, 0.0)
	_world.add_child(flame)

	var light := OmniLight3D.new()
	light.position = pos + Vector3(0.0, 1.95, 0.0)
	light.light_color = Color(1.0, 0.66, 0.28, 1.0)
	light.light_energy = 3.8
	light.omni_range = 8.0
	_world.add_child(light)
	_torch_lights.append(light)


func _build_citadel_backdrop() -> void:
	var stone_dark := StandardMaterial3D.new()
	stone_dark.albedo_color = Color(0.11, 0.14, 0.24, 1.0)
	stone_dark.roughness = 0.9
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.09, 0.12, 0.28, 1.0)
	roof_mat.roughness = 0.65
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.85, 0.55, 1.0)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.38, 1.0)
	win_mat.emission_energy_multiplier = 2.6

	for spec in [
		{"pos": Vector3(-8.5, 0.0, -21.0), "r": 2.0, "h": 11.0, "spire": 5.5},
		{"pos": Vector3(0.0, 0.0, -25.0), "r": 2.8, "h": 15.0, "spire": 8.0},
		{"pos": Vector3(8.5, 0.0, -21.0), "r": 2.0, "h": 11.0, "spire": 5.5},
	]:
		var t_pos: Vector3 = spec["pos"]
		var r: float = spec["r"]
		var h: float = spec["h"]
		var sh: float = spec["spire"]
		var shaft := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = r * 0.9
		sm.bottom_radius = r
		sm.height = h
		sm.radial_segments = 8
		shaft.mesh = sm
		shaft.material_override = stone_dark
		shaft.position = t_pos + Vector3(0, h * 0.5, 0)
		_world.add_child(shaft)

		var spire := MeshInstance3D.new()
		var spm := CylinderMesh.new()
		spm.top_radius = 0.08
		spm.bottom_radius = r * 1.15
		spm.height = sh
		spm.radial_segments = 8
		spire.mesh = spm
		spire.material_override = roof_mat
		spire.position = t_pos + Vector3(0, h + sh * 0.5 - 0.1, 0)
		_world.add_child(spire)

		for yf in [0.45, 0.72]:
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.30, 0.55, 0.16)
			win.mesh = wm
			win.material_override = win_mat
			win.position = t_pos + Vector3(0, h * yf, r * 0.92)
			_world.add_child(win)

	# Floating arcane crystal behind the character
	_crystal_pivot = Node3D.new()
	_crystal_pivot.position = Vector3(0.0, 4.5, -10.5)
	_world.add_child(_crystal_pivot)

	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.45, 0.72, 1.0, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(0.32, 0.50, 1.0, 1.0)
	cmat.emission_energy_multiplier = 2.0
	for dir_y in [1.0, -1.0]:
		var half := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.01 if dir_y > 0.0 else 0.40
		cm.bottom_radius = 0.40 if dir_y > 0.0 else 0.01
		cm.height = 0.75
		cm.radial_segments = 6
		half.mesh = cm
		half.material_override = cmat
		half.position = Vector3(0.0, dir_y * 0.375, 0.0)
		_crystal_pivot.add_child(half)


func _build_particles() -> void:
	var motes := CPUParticles3D.new()
	motes.position = Vector3(0.0, 0.8, -2.5)
	motes.amount = 42
	motes.lifetime = 5.5
	motes.preprocess = 3.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(4.5, 1.0, 4.0)
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 28.0
	motes.gravity = Vector3(0.0, 0.06, 0.0)
	motes.initial_velocity_min = 0.15
	motes.initial_velocity_max = 0.40
	motes.scale_amount_min = 0.45
	motes.scale_amount_max = 1.15

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(0.55, 0.80, 1.0, 0.78),
		Color(0.55, 0.80, 1.0, 0.30),
		Color(0.55, 0.80, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 48
	tex.height = 48
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true
	var qm := QuadMesh.new()
	qm.size = Vector2(0.13, 0.13)
	qm.material = mat
	motes.mesh = qm
	_world.add_child(motes)
