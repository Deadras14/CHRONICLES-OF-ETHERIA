class_name GatheringNode
extends Interactable

## Interactive 3D Mining or Herbalism resource node placed in Asteria / First Frontier.
## Shows resource name, required rank, availability state, and spawns gather burst VFX.

const ORE_ROCK_MODEL := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_dirt_large_rocky.gltf"

var node_id: String = ""
var node_def: Dictionary = {}
var _visual_root: Node3D
var _crystal_mesh: MeshInstance3D
var _label: Label3D
var _available: bool = true


func setup_node(def: Dictionary) -> void:
	node_def = def.duplicate()
	node_id = str(def["node_id"])
	position = def["pos"]
	var rank_name := ProfessionCatalog.get_rank_name(int(def["required_rank"]))
	var prof_name := str(def["profession_id"]).capitalize()
	interaction_prompt = "Gather %s (%s %s)" % [str(def["name"]), rank_name, prof_name]
	_build_visuals()


func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.65
	col.shape = sph
	col.position = Vector3(0.0, 0.8, 0.0)
	add_child(col)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	var tint: Color = node_def.get("tint", Color(0.5, 0.8, 1.0))
	var is_mining := str(node_def.get("profession_id", "mining")) == "mining"

	# Base rock / soil mound
	var base := MeshInstance3D.new()
	if is_mining:
		var rock := SphereMesh.new()
		rock.radius = 0.72
		rock.height = 0.95
		rock.radial_segments = 7
		rock.rings = 3
		base.mesh = rock
		base.position = Vector3(0.0, 0.36, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.32, 0.34, 0.38)
		rmat.roughness = 0.92
		base.material_override = rmat
	else:
		var mound := CylinderMesh.new()
		mound.top_radius = 0.65
		mound.bottom_radius = 0.85
		mound.height = 0.22
		base.mesh = mound
		base.position = Vector3(0.0, 0.11, 0.0)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.18, 0.38, 0.20)
		gmat.roughness = 0.95
		base.material_override = gmat
	_visual_root.add_child(base)

	# Glowing ore crystal or herb cluster
	_crystal_mesh = MeshInstance3D.new()
	if is_mining:
		var prism := PrismMesh.new()
		prism.size = Vector3(0.45, 0.85, 0.45)
		_crystal_mesh.mesh = prism
		_crystal_mesh.position = Vector3(0.0, 0.78, 0.0)
	else:
		var cap := SphereMesh.new()
		cap.radius = 0.42
		cap.height = 0.72
		cap.radial_segments = 8
		cap.rings = 4
		_crystal_mesh.mesh = cap
		_crystal_mesh.position = Vector3(0.0, 0.46, 0.0)

	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = tint
	cmat.emission_enabled = true
	cmat.emission = tint
	cmat.emission_energy_multiplier = 0.85
	cmat.roughness = 0.35
	_crystal_mesh.material_override = cmat
	_visual_root.add_child(_crystal_mesh)

	_label = Label3D.new()
	_label.text = "%s\n[%s]" % [str(node_def["name"]), ProfessionCatalog.get_rank_name(int(node_def["required_rank"]))]
	_label.position = Vector3(0.0, 1.85, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 26
	_label.outline_size = 6
	_label.modulate = tint.lightened(0.25)
	add_child(_label)


func set_available(avail: bool) -> void:
	_available = avail
	if _crystal_mesh != null:
		_crystal_mesh.visible = avail
	if _label != null:
		_label.modulate.a = 1.0 if avail else 0.35
	interaction_prompt = (
		"Gather %s (%s %s)" % [str(node_def["name"]), ProfessionCatalog.get_rank_name(int(node_def["required_rank"])), str(node_def["profession_id"]).capitalize()]
		if avail else "%s (Respawning...)" % str(node_def["name"])
	)


func play_gather_burst() -> void:
	if not is_inside_tree():
		return
	var tint: Color = node_def.get("tint", Color.WHITE)
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 0.65
	p.position = Vector3(0.0, 0.6, 0.0)
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0, 1, 0)
	proc.spread = 65.0
	proc.initial_velocity_min = 1.2
	proc.initial_velocity_max = 2.6
	proc.gravity = Vector3(0, -3.5, 0)
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = tint
	q.material = mat
	p.draw_pass_1 = q
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
