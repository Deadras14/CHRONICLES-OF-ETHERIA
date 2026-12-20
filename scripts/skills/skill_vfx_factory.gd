class_name SkillVfxFactory
extends RefCounted

## Reusable 3D VFX and projectile spawner shared by the Character Selection
## Showcase and the Class Trial Arena. All spawned nodes auto-cleanup safely.


static func spawn_slash_arc(parent: Node3D, origin: Vector3, forward: Vector3, color: Color, radius: float = 2.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var holder := Node3D.new()
	holder.position = origin + forward * (radius * 0.45) + Vector3(0.0, 1.05, 0.0)
	var yaw := atan2(forward.x, forward.z)
	holder.rotation.y = yaw
	parent.add_child(holder)

	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.48
	torus.outer_radius = radius * 0.62
	torus.rings = 24
	torus.ring_segments = 6
	arc.mesh = torus
	arc.scale = Vector3(1.0, 0.25, 0.65)
	arc.rotation.x = deg_to_rad(18.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	arc.material_override = mat
	holder.add_child(arc)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.35, 0.25, 0.90), 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(arc, "rotation:y", deg_to_rad(110.0), 0.28)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28).set_delay(0.06)
	tw.chain().tween_callback(holder.queue_free)


static func spawn_ground_impact(parent: Node3D, pos: Vector3, primary: Color, secondary: Color, radius: float = 2.4) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var holder := Node3D.new()
	holder.position = pos + Vector3(0.0, 0.08, 0.0)
	parent.add_child(holder)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.42
	torus.outer_radius = radius * 0.50
	torus.rings = 28
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3.ONE * 0.25

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(primary.r, primary.g, primary.b, 0.95)
	ring.material_override = mat
	holder.add_child(ring)

	var gpu := _make_burst_particles(22, secondary, radius * 0.45)
	holder.add_child(gpu)
	gpu.emitting = true

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 0.8, 0.0)
	light.light_color = primary
	light.light_energy = 2.4
	light.omni_range = radius * 2.2
	holder.add_child(light)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 1.15, 0.48).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.50).set_delay(0.10)
	tw.tween_property(light, "light_energy", 0.0, 0.55)
	tw.chain().tween_interval(0.55)
	tw.chain().tween_callback(holder.queue_free)


static func spawn_buff_aura(parent: Node3D, pos: Vector3, primary: Color, secondary: Color, duration: float = 1.6, is_stealth: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var holder := Node3D.new()
	holder.position = pos + Vector3(0.0, 0.06, 0.0)
	parent.add_child(holder)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.84
	torus.rings = 28
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(primary.r, primary.g, primary.b, 0.85)
	ring.material_override = mat
	holder.add_child(ring)

	if is_stealth:
		var mist := _make_burst_particles(26, secondary, 0.7)
		mist.position = Vector3(0.0, 0.5, 0.0)
		holder.add_child(mist)
		mist.emitting = true
	else:
		var dome := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.95
		sph.height = 1.9
		dome.mesh = sph
		dome.position = Vector3(0.0, 1.0, 0.0)
		var dmat := StandardMaterial3D.new()
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		dmat.albedo_color = Color(secondary.r, secondary.g, secondary.b, 0.16)
		dome.material_override = dmat
		holder.add_child(dome)
		var dtw := holder.create_tween()
		dtw.tween_property(dmat, "albedo_color:a", 0.0, maxf(duration, 0.5))

	var gpu := _make_burst_particles(18, primary, 0.5)
	holder.add_child(gpu)
	gpu.emitting = true

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 1.18, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, maxf(duration, 0.5))
	tw.chain().tween_callback(holder.queue_free)


static func spawn_projectile(
	parent: Node3D,
	origin: Vector3,
	direction: Vector3,
	primary: Color,
	secondary: Color,
	speed: float,
	max_range: float,
	is_arrow: bool = false,
	hit_callback: Callable = Callable()
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var proj := Node3D.new()
	proj.position = origin
	var dir := direction.normalized()
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	parent.add_child(proj)

	var body := MeshInstance3D.new()
	if is_arrow:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.025
		cyl.bottom_radius = 0.045
		cyl.height = 0.95
		body.mesh = cyl
		body.rotation.x = PI * 0.5
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.44
		body.mesh = sph

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = primary
	body.material_override = mat
	proj.add_child(body)
	proj.look_at(origin + dir, Vector3.UP)

	var light := OmniLight3D.new()
	light.light_color = secondary
	light.light_energy = 1.6
	light.omni_range = 3.0
	proj.add_child(light)

	var travel_time := clampf(max_range / maxf(speed, 4.0), 0.12, 1.5)
	var dest := origin + dir * max_range

	var tw := proj.create_tween()
	tw.tween_property(proj, "position", dest, travel_time)
	tw.tween_callback(func() -> void:
		if hit_callback.is_valid():
			hit_callback.call(dest)
		if is_instance_valid(parent):
			spawn_ground_impact(parent, dest - Vector3(0.0, 0.9, 0.0), primary, secondary, 1.4)
		if is_instance_valid(proj):
			proj.queue_free()
	)


static func _make_burst_particles(count: int, tint: Color, spread_radius: float) -> GPUParticles3D:
	var gpu := GPUParticles3D.new()
	gpu.amount = count
	gpu.lifetime = 0.75
	gpu.one_shot = true
	gpu.explosiveness = 0.85

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_radius = spread_radius
	pmat.emission_ring_inner_radius = spread_radius * 0.25
	pmat.emission_ring_height = 0.15
	pmat.emission_ring_axis = Vector3.UP
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 55.0
	pmat.initial_velocity_min = 1.2
	pmat.initial_velocity_max = 3.2
	pmat.gravity = Vector3(0.0, -1.8, 0.0)
	pmat.scale_min = 0.06
	pmat.scale_max = 0.16
	pmat.color = tint
	gpu.process_material = pmat

	var mesh := SphereMesh.new()
	mesh.radius = 0.45
	mesh.height = 0.90
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = Color(tint.r, tint.g, tint.b, 0.90)
	mesh.material = smat
	gpu.draw_pass_1 = mesh
	return gpu
