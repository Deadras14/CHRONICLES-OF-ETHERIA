extends Node3D
## Lightweight, character-following rain. Add under a moving actor or set its position.
@export_range(1, 400) var amount := 120
@export var coverage := Vector3(6.0, 0.5, 6.0)
@export var height := 5.0
@export var color := Color(0.65, 0.8, 1.0, 0.65)
@export var play_on_ready := true
var _particles: CPUParticles3D

func _ready() -> void:
	_particles = CPUParticles3D.new()
	_particles.name = "Rain"
	_particles.amount = maxi(amount, 1)
	_particles.lifetime = 0.8
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particles.emission_box_extents = coverage * 0.5
	_particles.position.y = height
	_particles.direction = Vector3(0.1, -1.0, 0.0)
	_particles.spread = 2.0
	_particles.initial_velocity_min = 6.0
	_particles.initial_velocity_max = 8.0
	_particles.gravity = Vector3(0, -5, 0)
	_particles.color = color
	_particles.local_coords = false
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.32)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mesh.material = material
	_particles.mesh = mesh
	add_child(_particles)
	_particles.emitting = play_on_ready

func play() -> void:
	if is_instance_valid(_particles): _particles.emitting = true

## Existing drops expire naturally; free the rain node when no longer needed.
func stop() -> void:
	if is_instance_valid(_particles): _particles.emitting = false
