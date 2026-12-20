class_name SeahillEnemySelectionRing
extends Node3D
## Persistent ground focus for a selected hostile. Parent it to the target or
## update its transform while selected; targeting and combat stay game-owned.

const RING_TEX := preload("res://addons/seahill_vfx/effects/enemy_selection/enemy_selection_flipbook.webp")

@export var colour := Color(1.0, 0.075, 0.045)
@export_range(0.25, 2.5, 0.025) var radius := 0.58
@export_range(0.0, 1.5, 0.025) var glow := 0.88
@export_range(0.1, 4.0, 0.05) var pulse_speed := 1.0

var _clock := 0.0
var _ring: FlipbookVFX
var _light: OmniLight3D


static func create(mark_color := Color(1.0, 0.075, 0.045), ring_radius := 0.58) -> SeahillEnemySelectionRing:
	var effect := SeahillEnemySelectionRing.new()
	effect.colour = mark_color
	effect.radius = ring_radius
	return effect


func _ready() -> void:
	_build_ring()
	_build_light()


func _build_ring() -> void:
	_ring = FlipbookVFX.new()
	_ring.name = "CrimsonTargetFocus"
	_ring.flipbook_texture = RING_TEX
	_ring.cols = 8
	_ring.rows = 8
	_ring.duration = 3.2 / maxf(pulse_speed, 0.1)
	_ring.effect_size = radius * 4.2
	_ring.intensity = 1.65 * maxf(glow, 0.1)
	_ring.tint = Color.WHITE
	_ring.loop = true
	_ring.loop_ping_pong = true
	_ring.auto_free = false
	_ring.billboard = true
	_ring.distortion = 0.0
	_ring.edge_softness = 0.12
	_ring.camera_offset = 0.42
	_ring.position = Vector3(0.0, 0.56, 0.0)
	add_child(_ring)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "SelectionGlowLight"
	_light.light_color = colour
	_light.light_energy = 1.0 * glow
	_light.omni_range = radius * 4.2
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.32, 0.0)
	add_child(_light)


func _process(delta: float) -> void:
	_clock += delta * pulse_speed
	if is_instance_valid(_light):
		_light.light_energy = (0.85 + 0.25 * sin(_clock * 2.4)) * glow
