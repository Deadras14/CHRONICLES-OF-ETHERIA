class_name CharacterPreviewStage
extends Control

## Reusable 3D character preview stage for Character Selection & Creation.
## Supports real KayKit model loading, idle animation, drag/button rotation,
## headgear/cape/weapon-style toggles, outfit tinting, and clean resource cleanup.

const FLOOR_TILE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_large.gltf"
const PILLAR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/pillar_decorated.gltf"
const WALL_ARCHED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_arched.gltf"
const TORCH_STAND := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/torch_stand.glb"

var _sub_viewport: SubViewport
var _world: Node3D
var _character_pivot: Node3D
var _current_model: Node3D
var _current_variant: String = ""
var _rune_ring: MeshInstance3D
var _dragging: bool = false
var _last_drag_x: float = 0.0
var _target_yaw: float = deg_to_rad(14.0)
var _time: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_stage()


func _process(delta: float) -> void:
	_time += delta
	if _character_pivot != null:
		_character_pivot.rotation.y = lerp_angle(_character_pivot.rotation.y, _target_yaw, clampf(12.0 * delta, 0.0, 1.0))
	if _rune_ring != null:
		_rune_ring.rotation.y += delta * 0.16


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_target_yaw += dx * 0.012


func rotate_by(radians: float) -> void:
	_target_yaw += radians


func reset_rotation() -> void:
	_target_yaw = deg_to_rad(14.0)


func show_character(class_id: String, appearance: Dictionary) -> void:
	if _character_pivot == null:
		return
	var cdef := ClassCatalog.get_class_def(class_id)
	var default_app: Dictionary = cdef.get("default_appearance", {})
	var variant := str(appearance.get("model_variant", default_app.get("model_variant", "knight")))
	var model_path := ClassCatalog.get_model_path(variant)

	if _current_model == null or _current_variant != variant:
		_clear_model()
		var scene := load(model_path) as PackedScene
		if scene == null:
			push_warning("CharacterPreviewStage: failed to load model at " + model_path)
			return
		var inst := scene.instantiate() as Node3D
		if inst == null:
			return
		inst.scale = Vector3.ONE * 1.15
		_character_pivot.add_child(inst)
		_current_model = inst
		_current_variant = variant
		var anim_player := _current_model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if anim_player != null and anim_player.has_animation("Idle"):
			var anim := anim_player.get_animation("Idle")
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			anim_player.play("Idle")

	_apply_appearance(class_id, appearance, default_app)


func clear_character() -> void:
	_clear_model()


func _clear_model() -> void:
	if _current_model != null and is_instance_valid(_current_model):
		_current_model.queue_free()
	_current_model = null
	_current_variant = ""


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

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.95, 5.2)
	cam.current = true
	_world.add_child(cam)
	cam.look_at(Vector3(0.0, 1.32, 0.0), Vector3.UP)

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

	# Courtyard floor & backdrop arches
	for gx in range(-2, 3):
		for gz in range(-2, 2):
			_spawn_gltf(_world, FLOOR_TILE, Vector3(gx * 4.0, 0.0, gz * 4.0))
	_spawn_gltf(_world, PILLAR_DECOR, Vector3(-3.4, 0.05, -2.5), Vector3.ZERO, Vector3(1.1, 1.35, 1.1))
	_spawn_gltf(_world, PILLAR_DECOR, Vector3(3.4, 0.05, -2.5), Vector3.ZERO, Vector3(1.1, 1.35, 1.1))
	_spawn_gltf(_world, WALL_ARCHED, Vector3(0.0, 0.05, -6.5), Vector3.ZERO, Vector3(1.2, 1.4, 1.1))
	_spawn_gltf(_world, TORCH_STAND, Vector3(-2.4, 0.05, -1.8), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))
	_spawn_gltf(_world, TORCH_STAND, Vector3(2.4, 0.05, -1.8), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))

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
