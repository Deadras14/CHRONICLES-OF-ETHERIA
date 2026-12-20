class_name MonsterVfxLibrary
extends RefCounted
## Lightweight, auto-cleaning 3D VFX library for species-specific monster skills
## and basic attacks. All spawned nodes free themselves automatically.

static func play_attack_vfx(parent: Node3D, monster_type: String, origin: Vector3, dir: Vector3, col: Color, radius: float = 2.0, is_skill: bool = false) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mtype := monster_type.to_lower()
	match mtype:
		"slime":
			_spawn_splash(parent, origin + dir * 0.8, col, radius * 0.85, 0.55)
		"bat":
			_spawn_sonic_arc(parent, origin + Vector3(0, 1.1, 0), dir, col, 0.45)
		"skeleton":
			_spawn_slash_arc(parent, origin + Vector3(0, 1.0, 0) + dir * 0.9, dir, col, 0.40)
		"dragon":
			_spawn_breath_cone(parent, origin + Vector3(0, 1.2, 0), dir, col, radius, 0.65)
		"rat":
			_spawn_slash_arc(parent, origin + Vector3(0, 0.45, 0) + dir * 0.7, dir, Color(0.95, 0.35, 0.25), 0.32)
		"frog":
			_spawn_splash(parent, origin + dir * 0.9, Color(0.45, 0.92, 0.38), radius * 0.75, 0.45)
		"snake", "snake_angry":
			_spawn_venom_burst(parent, origin + Vector3(0, 0.55, 0) + dir * 0.8, dir, Color(0.48, 0.96, 0.32), 0.45)
		"spider":
			_spawn_venom_burst(parent, origin + Vector3(0, 0.65, 0) + dir * 0.8, dir, Color(0.68, 0.32, 0.96), 0.48)
		"wasp":
			_spawn_sonic_arc(parent, origin + Vector3(0, 1.0, 0), dir, Color(1.0, 0.82, 0.22), 0.38)
		_:
			CombatVfxDirector._spawn_shockwave_ring(parent, origin + dir * (0.8 if not is_skill else 0.0), col, radius, 0.42, 0.0)


static func play_telegraph_vfx(parent: Node3D, pos: Vector3, col: Color, radius: float = 2.5, duration: float = 0.5) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.28)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.1
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = mat
	ring.mesh = cm
	ring.position = Vector3(pos.x, 0.06, pos.z)
	parent.add_child(ring)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.55, duration * 0.7)
	tw.chain().tween_property(mat, "albedo_color:a", 0.0, duration * 0.3)
	tw.chain().tween_callback(ring.queue_free)


static func play_death_vfx(parent: Node3D, monster_type: String, pos: Vector3, col: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var c := col
	match monster_type.to_lower():
		"slime": c = Color(0.35, 0.92, 0.55)
		"skeleton": c = Color(0.72, 0.55, 0.95)
		"bat": c = Color(0.85, 0.25, 0.35)
		"dragon": c = Color(1.0, 0.45, 0.18)
		"spider", "snake", "snake_angry": c = Color(0.55, 0.95, 0.32)
	_spawn_splash(parent, pos, c, 1.8, 0.55)


static func play_respawn_vfx(parent: Node3D, _monster_type: String, pos: Vector3, col: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	CombatVfxDirector._spawn_rune_circle(parent, pos, col, Color.WHITE, 1.6, 0.75, 0.0)


static func _spawn_venom_burst(parent: Node3D, pos: Vector3, dir: Vector3, col: Color, dur: float) -> void:
	_spawn_breath_cone(parent, pos, dir, col, 1.6, dur)


static func _spawn_splash(parent: Node3D, pos: Vector3, col: Color, rad: float, dur: float) -> void:
	CombatVfxDirector._spawn_shockwave_ring(parent, pos, col, rad, dur, 0.0)
	var gp := GPUParticles3D.new()
	gp.amount = 10
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.lifetime = dur
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.08
	pm.scale_max = 0.16
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.4
	sm.material = mat
	gp.draw_pass_1 = sm
	gp.position = pos + Vector3(0, 0.25, 0)
	parent.add_child(gp)
	gp.emitting = true
	parent.get_tree().create_timer(dur + 0.2).timeout.connect(func() -> void:
		if is_instance_valid(gp): gp.queue_free()
	)


static func _spawn_sonic_arc(parent: Node3D, pos: Vector3, dir: Vector3, col: Color, dur: float) -> void:
	for i in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.35 + i * 0.22
		tm.outer_radius = 0.45 + i * 0.22
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.6
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = mat
		ring.mesh = tm
		ring.position = pos + dir * (0.6 + i * 0.5)
		ring.rotation.x = PI * 0.5
		if dir.length() > 0.05:
			ring.rotation.y = atan2(dir.x, dir.z)
		parent.add_child(ring)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "position", ring.position + dir * 2.2, dur)
		tw.tween_property(ring, "scale", Vector3.ONE * 1.8, dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur)
		tw.chain().tween_callback(ring.queue_free)


static func _spawn_slash_arc(parent: Node3D, pos: Vector3, dir: Vector3, col: Color, dur: float) -> void:
	var slash := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 1.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.7
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.material = mat
	slash.mesh = tm
	slash.position = pos
	slash.scale = Vector3(1.2, 0.35, 1.2)
	if dir.length() > 0.05:
		slash.rotation.y = atan2(dir.x, dir.z)
	parent.add_child(slash)
	var tw := slash.create_tween().set_parallel(true)
	tw.tween_property(slash, "scale", Vector3(1.7, 0.35, 1.7), dur)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(slash.queue_free)


static func _spawn_breath_cone(parent: Node3D, pos: Vector3, dir: Vector3, col: Color, rad: float, dur: float) -> void:
	CombatVfxDirector._spawn_shockwave_ring(parent, Vector3(pos.x, 0.05, pos.z) + dir * 1.8, col, rad, dur, 0.0)
	var gp := GPUParticles3D.new()
	gp.amount = 14
	gp.one_shot = true
	gp.explosiveness = 0.85
	gp.lifetime = dur
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = 28.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 7.5
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.14
	pm.scale_max = 0.28
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	sm.material = mat
	gp.draw_pass_1 = sm
	gp.position = pos + dir * 0.8
	parent.add_child(gp)
	gp.emitting = true
	parent.get_tree().create_timer(dur + 0.2).timeout.connect(func() -> void:
		if is_instance_valid(gp): gp.queue_free()
	)
