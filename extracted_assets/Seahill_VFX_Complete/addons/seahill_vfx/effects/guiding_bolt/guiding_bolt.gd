extends Node3D
## Radiant projectile presentation. Attack roll and target glow duration stay game-owned.
const BOLT_SHADER = preload("res://addons/seahill_vfx/effects/guiding_bolt/guiding_radiance.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/guiding_bolt/guiding_bolt_flipbook.webp")

var _source: Vector3
var _target: Vector3
var _hit := true

static func spawn(parent: Node, source: Vector3, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._source = source
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "GuidingBolt"
	global_position = _source
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var start := Vector3.ZERO
	var finish := _target - _source
	var bend := finish * 0.5 + Vector3.UP * 0.09
	var travel_dir := finish.normalized()
	var view_side := travel_dir.cross(view).normalized()
	if view_side.length_squared() < 0.001:
		view_side = Vector3.RIGHT
	var trace_offsets := [Vector3.ZERO, view_side * 0.05, -view_side * 0.05, Vector3.UP * 0.035, -Vector3.UP * 0.035]
	var traces: Array[ShaderMaterial] = []
	for i in trace_offsets.size():
		var trace := MeshInstance3D.new()
		trace.name = "GuidingFilament_%d" % i
		var side_offset: Vector3 = trace_offsets[i]
		trace.mesh = _ribbon_mesh(start + side_offset, bend + side_offset, finish + side_offset, 0.045 if i == 0 else 0.021, i)
		var material := ShaderMaterial.new()
		material.shader = BOLT_SHADER
		material.set_shader_parameter("tint", Color(1.0, 0.74, 0.26) if i == 0 else Color(1.0, 0.93, 0.62))
		material.set_shader_parameter("phase", float(i) * 1.8)
		material.set_shader_parameter("progress", 0.0)
		var trace_opacity := 0.92 if i == 0 else (0.68 if i == 1 else 0.48)
		material.set_shader_parameter("opacity", trace_opacity)
		trace.material_override = material
		trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trace)
		traces.append(material)
	var carrier := Node3D.new()
	carrier.name = "RadiantCore"
	add_child(carrier)
	var core := MeshInstance3D.new()
	var core_mesh := PrismMesh.new()
	core_mesh.size = Vector3(0.12, 0.12, 0.34)
	core.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.97, 0.78)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.76, 0.28)
	core_mat.emission_energy_multiplier = 3.0
	core.material_override = core_mat
	carrier.add_child(core)
	var halo := _glow(carrier, Vector3.ZERO, Color(1.0, 0.78, 0.32), 0.38)
	halo.name = "BoltCorona"
	var travel_light := OmniLight3D.new()
	travel_light.light_color = Color(1.0, 0.85, 0.42)
	travel_light.light_energy = 2.0
	travel_light.omni_range = 4.2
	carrier.add_child(travel_light)
	var flight_time := clampf(_source.distance_to(_target) * 0.105, 0.28, 0.52)
	var flight := create_tween()
	flight.tween_method(func(progress: float):
		var current := start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
		var ahead_t := minf(progress + 0.015, 1.0)
		var ahead := start.lerp(bend, ahead_t).lerp(bend.lerp(finish, ahead_t), ahead_t)
		carrier.position = current
		if ahead.distance_squared_to(current) > 0.0001:
			carrier.basis = Basis.looking_at(ahead - current, Vector3.UP)
		for material in traces:
			material.set_shader_parameter("progress", progress)
		, 0.0, 1.0, flight_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(carrier.queue_free)
	flight.tween_callback(func():
		for i in traces.size():
			var material := traces[i]
			var trail_fade := create_tween()
			var initial_opacity := 0.92 if i == 0 else (0.68 if i == 1 else 0.48)
			trail_fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), initial_opacity, 0.0, 0.32)
		if _hit:
			_impact(view, finish)
	)
	flight.tween_interval(1.02)
	flight.tween_callback(queue_free)

func _impact(view: Vector3, finish: Vector3) -> void:
	var point := finish + view * 0.22
	var impact := Node3D.new()
	impact.name = "GuidingImpact"
	impact.position = point
	add_child(impact)
	var flash := _glow(impact, Vector3.ZERO, Color(1.0, 0.87, 0.52), 0.7)
	flash.name = "RadiantFlash"
	flash.scale = Vector3(0.12, 0.12, 1.0)
	var flare := flash.create_tween().set_parallel(true)
	flare.tween_property(flash, "scale", Vector3(1.75, 1.45, 1.0), 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flare.tween_method(func(value: float): flash.material_override.set_shader_parameter("opacity", value), 1.0, 0.0, 0.38)
	var impact_light := OmniLight3D.new()
	impact_light.light_color = Color(1.0, 0.86, 0.44)
	impact_light.light_energy = 4.0
	impact_light.omni_range = 5.8
	impact.add_child(impact_light)
	flare.tween_property(impact_light, "light_energy", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.82 + float(layer_i) * 0.14
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.3, 2.7) if layer_i == 0 else randf_range(2.6, 3.0)
		flip.intensity = 1.15 if layer_i == 0 else 0.65
		flip.tint = Color(1.0, 0.94, 0.72, 0.95) if layer_i == 0 else Color(1.0, 0.82, 0.42, 0.72)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.008 if layer_i == 0 else 0.014
		flip.edge_softness = 0.20
		flip.camera_offset = 0.42 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.12), randf_range(-0.08, 0.08))
		impact.add_child(flip)
	var screen_right := Vector3.UP.cross(view).normalized()
	if screen_right.length_squared() < 0.001:
		screen_right = Vector3.RIGHT
	var screen_up := view.cross(screen_right).normalized()
	# Two broad, swept wings give the hit a layered splash silhouette.
	for side_sign in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		wing.name = "RadiantWing_%s" % str(side_sign)
		var wing_end: Vector3 = screen_right * side_sign * randf_range(0.72,0.94) + screen_up * randf_range(0.22,0.52) + view * 0.08
		var wing_bend: Vector3 = screen_right * side_sign * 0.34 + screen_up * randf_range(0.36,0.58) + view * 0.14
		wing.mesh = _ribbon_mesh(Vector3.ZERO, wing_bend, wing_end, 0.13, int(side_sign * 4.0))
		var wing_mat := ShaderMaterial.new()
		wing_mat.shader = BOLT_SHADER
		wing_mat.set_shader_parameter("tint", Color(1.0,0.93,0.64))
		wing_mat.set_shader_parameter("phase", side_sign * 1.7)
		wing_mat.set_shader_parameter("progress", 0.0)
		wing_mat.set_shader_parameter("opacity", 0.0)
		wing.material_override = wing_mat
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		impact.add_child(wing)
		var unfurl := wing.create_tween().set_parallel(true)
		unfurl.tween_method(func(value: float): wing_mat.set_shader_parameter("progress", value), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		unfurl.tween_method(func(value: float): wing_mat.set_shader_parameter("opacity", value), 0.0, 0.84, 0.12)
		var wing_fade := wing.create_tween()
		wing_fade.tween_interval(0.2)
		wing_fade.tween_method(func(value: float): wing_mat.set_shader_parameter("opacity", value), 0.84, 0.0, 0.34)
	# A broken, one-sided fan of fine lances follows the broader light-wings.
	for i in 9:
		var t := float(i) / 8.0
		var angle := lerpf(-1.15, 1.28, t) + randf_range(-0.16,0.16)
		var direction := screen_right * cos(angle) + screen_up * sin(angle)
		var length := randf_range(0.42,0.88) * (1.0 - absf(t - 0.5) * 0.16)
		var ray := MeshInstance3D.new()
		ray.name = "GuidingRay_%d" % i
		ray.mesh = _ribbon_mesh(Vector3.ZERO, direction * length * randf_range(0.38,0.62) + view * 0.06 + screen_up * randf_range(-0.12,0.12), direction * length + view * 0.1, randf_range(0.026,0.052), i + 4)
		var material := ShaderMaterial.new()
		material.shader = BOLT_SHADER
		material.set_shader_parameter("tint", Color(1.0,0.94,0.65) if i % 2 == 0 else Color(1.0,0.72,0.25))
		material.set_shader_parameter("phase", float(i) * 1.4)
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		ray.material_override = material
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		impact.add_child(ray)
		var bloom := ray.create_tween().set_parallel(true)
		bloom.tween_method(func(value: float): material.set_shader_parameter("progress", value), 0.0, 1.0, 0.16 + randf_range(0.0,0.08)).set_delay(randf_range(0.0,0.04)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		bloom.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.0, 0.82, 0.1)
		var dissolve := ray.create_tween()
		dissolve.tween_interval(0.18 + randf_range(0.0,0.08))
		dissolve.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.82, 0.0, 0.3)
	_add_constellation(impact, screen_right, screen_up)
	# Light clings to the target in an open constellation, then evaporates.
	var cleanup := create_tween()
	cleanup.tween_interval(1.0)
	cleanup.tween_callback(impact.queue_free)

func _add_constellation(parent: Node3D, right: Vector3, up: Vector3) -> void:
	var points := [Vector2(-0.34,0.16), Vector2(-0.14,0.36), Vector2(0.12,0.23), Vector2(0.36,0.4)]
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var start := right * a.x + up * a.y + Vector3(0.0,0.0,0.12)
		var end := right * b.x + up * b.y + Vector3(0.0,0.0,0.12)
		var line := MeshInstance3D.new()
		line.name = "ConstellationLink_%d" % i
		line.mesh = _ribbon_mesh(start, start.lerp(end,0.5) + Vector3(0.0,0.015,0.025), end, 0.009, i + 9)
		var material := ShaderMaterial.new()
		material.shader = BOLT_SHADER
		material.set_shader_parameter("tint", Color(1.0,0.84,0.42))
		material.set_shader_parameter("phase", float(i))
		material.set_shader_parameter("progress", 1.0)
		material.set_shader_parameter("opacity", 0.68)
		line.material_override = material
		parent.add_child(line)
		var fade_line := line.create_tween()
		fade_line.tween_interval(0.72)
		fade_line.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.68, 0.0, 0.28)
	for i in points.size():
		var p: Vector2 = points[i]
		var star := MeshInstance3D.new()
		star.name = "GuidingStar_%d" % i
		star.mesh = _star_mesh(0.09 if i == 1 else 0.065)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1.0,0.94,0.68,0.94)
		material.emission_enabled = true
		material.emission = Color(1.0,0.8,0.32)
		material.emission_energy_multiplier = 1.8
		star.material_override = material
		star.position = right * p.x + up * p.y + Vector3(0.0,0.0,0.15)
		star.rotation.z = randf_range(-0.35,0.35)
		parent.add_child(star)
		var twinkle := star.create_tween().set_loops(2)
		twinkle.tween_property(star, "scale", Vector3.ONE * 1.25, 0.22 + randf_range(0.0,0.1))
		twinkle.tween_property(star, "scale", Vector3.ONE * 0.72, 0.28 + randf_range(0.0,0.1))
		var fade_star := star.create_tween()
		fade_star.tween_interval(0.72)
		fade_star.tween_property(material, "albedo_color:a", 0.0, 0.28)

func _star_mesh(radius: float) -> ArrayMesh:
	var points := PackedVector2Array([
		Vector2(0.0,radius), Vector2(radius * 0.22,radius * 0.24), Vector2(radius * 0.82,0.0),
		Vector2(radius * 0.2,-radius * 0.2), Vector2(0.0,-radius), Vector2(-radius * 0.2,-radius * 0.2),
		Vector2(-radius * 0.82,0.0), Vector2(-radius * 0.22,radius * 0.24)
	])
	var vertices := PackedVector3Array([Vector3(0.0,0.0,0.008)])
	var uvs := PackedVector2Array([Vector2(0.5,0.5)])
	var indices := PackedInt32Array()
	for point in points:
		vertices.append(Vector3(point.x,point.y,0.0))
		uvs.append(Vector2(0.5 + point.x,0.5 + point.y))
	for i in points.size():
		indices.append_array(PackedInt32Array([0,i+1,(i+1)%points.size()+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, width: float, lane: int) -> ArrayMesh:
	var segments := 44
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0,0.0,1.0)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(bend,t).lerp(bend.lerp(finish,t),t)
		var tangent := (bend - start).lerp(finish - bend,t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP
		center += side * sin(t * TAU * 1.2 + float(lane) * 1.8) * 0.02
		var taper := (0.14 + 0.86 * pow(sin(PI * t),0.7)) * (1.0 + 0.08 * sin(t * TAU * 2.0 + lane))
		vertices.append(center - side * width * taper)
		vertices.append(center + side * width * taper)
		uvs.append(Vector2(t,0.0))
		uvs.append(Vector2(t,1.0))
		if i < segments:
			var a := i * 2
			indices.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _glow(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("tint", tint)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node
