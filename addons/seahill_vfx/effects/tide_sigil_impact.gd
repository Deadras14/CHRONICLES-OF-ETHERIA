extends Node3D
## A short, tide-like sigil pulse with hand-placed faceted shards.

@export var tide_color := Color(0.22, 0.86, 0.78)
@export_range(0.5, 5.0, 0.1) var radius := 1.8
@export_range(0.2, 3.0, 0.05) var duration := 0.82
@export var play_on_ready := true
@export var free_on_finish := true

var _playing := false
var _sigil_material: ShaderMaterial
var _shards: Array[MeshInstance3D] = []

func _ready() -> void:
	if play_on_ready:
		play()

func play() -> void:
	if _playing:
		return
	_playing = true
	_build_effect()
	for i in _shards.size():
		var angle := TAU * float(i) / float(_shards.size())
		_shards[i].position = Vector3(cos(angle), 0.17, sin(angle)) * radius * 0.28
		_shards[i].rotation = Vector3(0.2, -angle, 0.18)
		_shards[i].scale = Vector3.ONE
	_sigil_material.set_shader_parameter("progress", 0.0)
	_sigil_material.set_shader_parameter("strength", 0.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sigil_material, "shader_parameter/strength", 0.9, 0.07)
	tween.tween_property(_sigil_material, "shader_parameter/progress", 1.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sigil_material, "shader_parameter/strength", 0.0, duration).set_delay(0.08)
	for shard in _shards:
		var end := shard.position * 1.65
		end.y = 0.03
		tween.tween_property(shard, "position", end, duration * 0.72) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard, "rotation", shard.rotation + Vector3(0.7, 1.2, 0.5), duration * 0.72)
		tween.tween_property(shard, "scale", Vector3.ZERO, duration * 0.45).set_delay(duration * 0.45)
	tween.set_parallel(false)
	tween.tween_callback(_finish)

func _build_effect() -> void:
	if _sigil_material != null:
		return
	var sigil := MeshInstance3D.new()
	sigil.name = "TideSigil"
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	sigil.mesh = plane
	sigil.rotation.x = -PI * 0.5
	sigil.position.y = 0.025
	sigil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sigil_material = ShaderMaterial.new()
	var shader_path := "res://addons/seahill_vfx/effects/tide_sigil_impact.gdshader"
	_sigil_material.shader = load(shader_path) as Shader
	_sigil_material.set_shader_parameter("tide_color", Color(tide_color, 1.0))
	sigil.material_override = _sigil_material
	add_child(sigil)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var shard := MeshInstance3D.new()
		shard.name = "TideShard_%02d" % i
		var shard_mesh := CylinderMesh.new()
		shard_mesh.top_radius = 0.0
		shard_mesh.bottom_radius = 0.065
		shard_mesh.height = 0.32
		shard_mesh.radial_segments = 3
		shard.mesh = shard_mesh
		shard.position = Vector3(cos(angle), 0.17, sin(angle)) * radius * 0.28
		shard.rotation = Vector3(0.2, -angle, 0.18)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shard_material := StandardMaterial3D.new()
		shard_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shard_material.albedo_color = tide_color.lightened(0.18)
		shard_material.emission_enabled = true
		shard_material.emission = tide_color
		shard_material.emission_energy_multiplier = 1.3
		shard.material_override = shard_material
		add_child(shard)
		_shards.append(shard)

func _finish() -> void:
	_playing = false
	if free_on_finish:
		queue_free()
