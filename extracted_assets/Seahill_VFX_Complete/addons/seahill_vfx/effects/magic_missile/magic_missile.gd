extends Node3D
## Three visual darts aimed at one supplied point. The caller resolves targeting.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/magic_missile/magic_missile_flipbook.webp")
const CHARGE := 0.22
const FLIGHT := 0.55
var _source: Vector3
var _target: Vector3
var _hit := true
var _elapsed := 0.0
var _finished := false
var _darts: Array[Node3D] = []
var _controls: Array[Vector3] = []
var _trails: Array[MeshInstance3D] = []

static func spawn(parent: Node, source: Vector3, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._source = source
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "MagicMissile"
	global_position = _source
	var direction := (_target - _source).normalized()
	var side := direction.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01: side = Vector3.RIGHT
	for i in 3:
		var dart := Node3D.new()
		dart.name = "Dart%d" % (i + 1)
		add_child(dart)
		dart.position = side * float(i - 1) * 0.16
		var body := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.065
		mesh.height = 0.13
		mesh.radial_segments = 6
		mesh.rings = 3
		body.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.8, 0.75, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.45, 0.35, 1.0)
		body.material_override = mat
		dart.add_child(body)
		_glow(dart, 0.23)
		if i == 1:
			var dart_light := OmniLight3D.new()
			dart_light.light_color = Color(0.55, 0.72, 1.0)
			dart_light.light_energy = 1.6
			dart_light.omni_range = 4.0
			dart.add_child(dart_light)
		var trail := MeshInstance3D.new()
		trail.name = "Trail%d" % (i + 1)
		var trail_mat := StandardMaterial3D.new()
		trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		trail_mat.vertex_color_use_as_albedo = true
		trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		trail.material_override = trail_mat
		add_child(trail)
		_trails.append(trail)
		_darts.append(dart)
		_controls.append((_source + _target) * 0.5 + side * float(i - 1) * 0.8 + Vector3.UP * (0.95 if i == 0 else (0.15 if i == 1 else -0.45)))

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < CHARGE: return
	var t := clampf((_elapsed - CHARGE) / FLIGHT, 0.0, 1.0)
	for i in _darts.size():
		var dart := _darts[i]
		var p := _source.lerp(_controls[i], t).lerp(_controls[i].lerp(_target, t), t)
		dart.global_position = p
		_update_trail(i, t)
	if t >= 1.0 and not _finished:
		_finished = true
		for dart in _darts:
			dart.visible = false
		if _hit: _impact()
	if _elapsed > CHARGE + FLIGHT + 0.7: queue_free()

func _update_trail(index: int, progress: float) -> void:
	var fade := clampf(1.0 - maxf(0.0, _elapsed - CHARGE - FLIGHT) / 0.45, 0.0, 1.0)
	var length := 0.30
	var head := progress
	var tail := maxf(0.0, head - length)
	if head <= 0.0 or fade <= 0.0:
		_trails[index].mesh = null
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width_dir := (_target - _source).cross(Vector3.UP).normalized()
	if width_dir.length_squared() < 0.01: width_dir = Vector3.RIGHT
	var steps := 16
	for j in steps:
		var a := float(j) / steps
		var b := float(j + 1) / steps
		var pa := _curve(index, lerpf(tail, head, a)) - _source
		var pb := _curve(index, lerpf(tail, head, b)) - _source
		var wa := width_dir * (0.005 + 0.045*a)
		var wb := width_dir * (0.005 + 0.045*b)
		var ca := Color(0.44, 0.29, 1.0, a * fade * 0.7)
		var cb := Color(0.75, 0.7, 1.0, b * fade * 0.85)
		for vertex in [[pa-wa,ca], [pa+wa,ca], [pb-wb,cb], [pb-wb,cb], [pa+wa,ca], [pb+wb,cb]]:
			surface.set_color(vertex[1])
			surface.add_vertex(vertex[0])
	_trails[index].mesh = surface.commit()

func _curve(index: int, t: float) -> Vector3:
	return _source.lerp(_controls[index], t).lerp(_controls[index].lerp(_target, t), t)

func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "ForceImpact"
	add_child(impact)
	impact.global_position = _target
	var flash := _glow(impact, 0.55)
	var tween := flash.create_tween()
	tween.tween_property(flash, "scale", Vector3.ONE * 1.4, 0.12)
	tween.tween_property(flash, "scale", Vector3.ZERO, 0.3)
	var impact_light := OmniLight3D.new()
	impact_light.light_color = Color(0.52, 0.76, 1.0)
	impact_light.light_energy = 3.6
	impact_light.omni_range = 5.5
	impact.add_child(impact_light)
	var light_tween := impact.create_tween()
	light_tween.tween_property(impact_light, "light_energy", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.58 + float(layer_i) * 0.10
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.2, 2.6) if layer_i == 0 else randf_range(2.5, 2.9)
		flip.intensity = 1.15 if layer_i == 0 else 0.65
		flip.tint = Color(0.86, 0.94, 1.0, 0.96) if layer_i == 0 else Color(0.58, 0.65, 1.0, 0.72)
		flip.roll_angle = randf_range(-0.12, 0.12)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.008 if layer_i == 0 else 0.014
		flip.edge_softness = 0.18
		flip.camera_offset = 0.42 if layer_i == 0 else -0.10
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.10), randf_range(-0.08, 0.08))
		impact.add_child(flip)
	for i in 12:
		var particle := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.025
		mesh.height = 0.05
		mesh.radial_segments = 5
		mesh.rings = 3
		particle.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.75, 0.7, 1.0)
		particle.material_override = mat
		impact.add_child(particle)
		var a := TAU * float(i) / 12.0
		var end := Vector3(cos(a)*0.55, randf_range(-0.25, 0.45), sin(a)*0.55)
		var t := particle.create_tween().set_parallel(true)
		t.tween_property(particle, "position", end, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(particle, "scale", Vector3.ZERO, 0.4).set_delay(0.15)

func _glow(parent: Node3D, radius: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	n.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", Color(0.55, 0.4, 1.0))
	n.material_override = mat
	parent.add_child(n)
	return n
