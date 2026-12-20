class_name MonsterVisualOverhaul
extends RefCounted
## Enhances Quaternius & Enemy Pack 3D monster models while preserving original
## FBX textures: translucent Slime with glowing core, glowing-eye Bat,
## armored/armed Skeleton, elemental-core Dragon, and rarity auras.

const PROP_SWORD := "res://extracted_assets/Assets/gltf/sword_1handed.gltf"
const PROP_SHIELD := "res://extracted_assets/Assets/gltf/shield_round.gltf"


static func enhance_monster_model(model: Node3D, monster_type: String, classification: String, tint_col: Color) -> void:
	if model == null:
		return
	var mtype := monster_type.to_lower()
	var cls := classification.to_lower()

	# Enhance existing materials without erasing FBX textures
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var am := mi.get_active_material(s)
			var mat := (am.duplicate() as StandardMaterial3D) if am is StandardMaterial3D else StandardMaterial3D.new()
			if mtype == "slime":
				mat.albedo_color = Color(tint_col.r, tint_col.g, tint_col.b, 0.74)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.roughness = 0.14
				mat.metallic = 0.08
				mat.rim_enabled = true
				mat.rim = 0.55
				mat.rim_tint = 0.65
			else:
				mat.roughness = 0.56
				mat.metallic = 0.14
				if cls in ["strong", "rare", "elite", "mini_boss", "boss"]:
					mat.rim_enabled = true
					mat.rim = 0.45 if cls in ["strong", "rare"] else 0.80
					mat.rim_tint = 0.75
					if cls == "boss":
						mat.emission_enabled = true
						mat.emission = Color(0.55, 0.12, 0.22)
						mat.emission_energy_multiplier = 0.35
			mi.set_surface_override_material(s, mat)

	# Species-specific signature details
	match mtype:
		"slime":
			_add_slime_core_and_particles(model, tint_col)
		"bat":
			_add_glowing_eyes(model, Vector3(0.0, 0.62, 0.35), 0.11, Color(1.0, 0.25, 0.35), 0.05)
		"skeleton":
			_add_skeleton_gear(model, cls)
		"dragon":
			_add_dragon_core(model, cls)
		"rat":
			_add_glowing_eyes(model, Vector3(0.0, 0.32, 0.42), 0.08, Color(1.0, 0.28, 0.22), 0.035, Vector3(0.0, 0.08, 0.16))
		"snake", "snake_angry":
			_add_glowing_eyes(model, Vector3(0.0, 0.44, 0.45), 0.09, Color(0.55, 0.98, 0.28), 0.04, Vector3(0.0, 0.08, 0.18))
		"spider":
			_add_glowing_eyes(model, Vector3(0.0, 0.42, 0.44), 0.10, Color(0.85, 0.28, 0.98), 0.045, Vector3(0.0, 0.08, 0.18))
		"wasp":
			_add_glowing_eyes(model, Vector3(0.0, 0.72, 0.32), 0.09, Color(1.0, 0.85, 0.22), 0.04, Vector3(0.0, 0.10, 0.16))

	# Rarity ground aura ring (lightweight unshaded mesh, zero extra lights)
	if cls in ["strong", "rare", "elite", "mini_boss", "boss"]:
		_add_rarity_aura(model, cls)


static func _add_slime_core_and_particles(model: Node3D, tint_col: Color) -> void:
	var core := MeshInstance3D.new()
	core.name = "SlimeCore"
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = tint_col.lightened(0.35)
	cmat.emission_enabled = true
	cmat.emission = tint_col.lightened(0.25)
	cmat.emission_energy_multiplier = 1.4
	sm.material = cmat
	core.mesh = sm
	core.position = Vector3(0.0, 0.45, 0.0)
	model.add_child(core)

	# Lightweight internal magical sparkles (8 particles max for M-series efficiency)
	var gp := GPUParticles3D.new()
	gp.amount = 8
	gp.lifetime = 1.2
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.32
	pmat.gravity = Vector3(0.0, 0.35, 0.0)
	pmat.scale_min = 0.04
	pmat.scale_max = 0.09
	gp.process_material = pmat
	var qm := SphereMesh.new()
	qm.radius = 0.5
	qm.height = 1.0
	var psm := StandardMaterial3D.new()
	psm.albedo_color = tint_col.lightened(0.45)
	psm.emission_enabled = true
	psm.emission = tint_col
	psm.emission_energy_multiplier = 1.6
	qm.material = psm
	gp.draw_pass_1 = qm
	gp.position = Vector3(0.0, 0.45, 0.0)
	model.add_child(gp)


static func _find_bone_name(skel: Skeleton3D, keywords: Array[String]) -> String:
	for i in skel.get_bone_count():
		var bname := skel.get_bone_name(i)
		var lower := bname.to_lower()
		var ok := true
		for kw in keywords:
			if not lower.contains(kw):
				ok = false
				break
		if ok:
			return bname
	return ""


static func _attach_to_bone_or_model(model: Node3D, keywords: Array[String], child: Node3D, local_offset: Vector3, fallback_pos: Vector3) -> void:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	var skel: Skeleton3D = skels[0] as Skeleton3D if not skels.is_empty() else null
	if skel != null:
		var bname := _find_bone_name(skel, keywords)
		if not bname.is_empty():
			var ba := BoneAttachment3D.new()
			ba.bone_name = bname
			skel.add_child(ba)
			child.position = local_offset
			ba.add_child(child)
			return
	child.position = fallback_pos
	model.add_child(child)


static func _add_glowing_eyes(model: Node3D, base_pos: Vector3, sep: float, col: Color, rad: float, head_local_offset: Vector3 = Vector3(0.0, 0.14, 0.22)) -> void:
	var emat := StandardMaterial3D.new()
	emat.albedo_color = col
	emat.emission_enabled = true
	emat.emission = col
	emat.emission_energy_multiplier = 1.8
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.material = emat
	var eye_holder := Node3D.new()
	for sx in [-sep, sep]:
		var eye := MeshInstance3D.new()
		eye.mesh = sm
		eye.position = Vector3(sx, 0.0, 0.0)
		eye_holder.add_child(eye)
	_attach_to_bone_or_model(model, ["head"], eye_holder, head_local_offset, base_pos)


static func _add_skeleton_gear(model: Node3D, cls: String) -> void:
	var eye_col := Color(0.95, 0.35, 0.98) if cls in ["elite", "mini_boss", "boss"] else Color(0.42, 0.88, 1.0)
	_add_glowing_eyes(model, Vector3(0.0, 3.25, 0.28), 0.10, eye_col, 0.045, Vector3(0.0, 0.16, 0.22))
	if ResourceLoader.exists(PROP_SWORD):
		var sc := load(PROP_SWORD) as PackedScene
		if sc != null:
			var sw := sc.instantiate() as Node3D
			if sw != null:
				sw.rotation = Vector3(deg_to_rad(80.0), 0.0, 0.0)
				sw.scale = Vector3.ONE * 1.1
				_attach_to_bone_or_model(model, ["hand", "r"], sw, Vector3(0.0, 0.06, 0.08), Vector3(0.58, 2.05, 0.30))
	if cls in ["elite", "mini_boss", "boss"] and ResourceLoader.exists(PROP_SHIELD):
		var shc := load(PROP_SHIELD) as PackedScene
		if shc != null:
			var sh := shc.instantiate() as Node3D
			if sh != null:
				sh.rotation = Vector3(0.0, deg_to_rad(85.0), 0.0)
				sh.scale = Vector3.ONE * 1.1
				_attach_to_bone_or_model(model, ["hand", "l"], sh, Vector3(-0.08, 0.04, 0.06), Vector3(-0.58, 2.05, 0.24))


static func _add_dragon_core(model: Node3D, cls: String) -> void:
	var col := Color(1.0, 0.25, 0.18) if cls == "boss" else Color(0.35, 0.92, 0.65)
	_add_glowing_eyes(model, Vector3(0.0, 2.45, 0.95), 0.12, col, 0.055, Vector3(0.0, 0.12, 0.28))
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = col.lightened(0.25)
	cmat.emission_enabled = true
	cmat.emission = col
	cmat.emission_energy_multiplier = 1.6
	sm.material = cmat
	core.mesh = sm
	_attach_to_bone_or_model(model, ["chest"], core, Vector3(0.0, 0.0, 0.22), Vector3(0.0, 1.75, 0.30))


static func _add_rarity_aura(model: Node3D, cls: String) -> void:
	var col := Color(0.35, 0.85, 1.0, 0.72)
	var rad := 0.85
	match cls:
		"elite":
			col = Color(1.0, 0.76, 0.22, 0.85)
			rad = 1.05
		"mini_boss":
			col = Color(0.75, 0.32, 0.98, 0.90)
			rad = 1.25
		"boss":
			col = Color(1.0, 0.22, 0.26, 0.92)
			rad = 1.45
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad - 0.08
	tm.outer_radius = rad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = mat
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.06, 0.0)
	model.add_child(ring)
