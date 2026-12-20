class_name SeahillTutorialSpotlight
extends Node3D
## Ambient, world-space tutorial focus beacon. It only presents a location;
## callers own tutorial state, species selection and progression.

const SPOTLIGHT_TEX := preload("res://addons/seahill_vfx/effects/tutorial_spotlight/tutorial_spotlight_flipbook.webp")

@export var colour := Color(0.28, 0.94, 0.58)
@export_range(0.3, 4.0, 0.05) var radius := 1.05
@export_range(1.0, 6.0, 0.1) var height := 3.4
@export var show_crystal := true
@export var show_beam := true
## The beacon loops forever on top of the thing the player has been told to look
## at, so its budget is not how bright it may get but how much light it may add
## before that thing stops being readable. At the old 1.45 the art's spine reaches
## 1.0 linear, so it added 1.45 over whatever stood there: no scene pixel could
## survive the sum. Measured at the game camera (15 units, fov 40) that shipped as
## 42% of the target's own pixels pushed onto the white rail with 41% of its edges
## intact. These values bring that to 2% and 93%, while the board share the beacon
## moves only drops from 7.1% to 5.9%, so it is still the brightest thing where it
## matters. tools/qa/read_through.py and tools/qa/sweep_rank.py are the yardstick.
@export_range(0.05, 2.0, 0.05) var beam_intensity := 0.60
@export_range(1.0, 4.0, 0.1) var beam_alpha_gamma := 2.2
@export_range(0.0, 3.0, 0.05) var bounce_energy := 0.85
@export_range(0.0, 1.0, 0.02) var bounce_swing := 0.24

var _clock := 0.0
var _beam: FlipbookVFX
var _light: OmniLight3D


static func create(mark_color := Color(0.28, 0.94, 0.58)) -> SeahillTutorialSpotlight:
	var spotlight := SeahillTutorialSpotlight.new()
	spotlight.colour = mark_color
	return spotlight


func _ready() -> void:
	_build_beam()
	_build_light()


func _build_beam() -> void:
	if not show_beam:
		return
	_beam = FlipbookVFX.new()
	_beam.name = "SpotlightBeam"
	_beam.flipbook_texture = SPOTLIGHT_TEX
	_beam.cols = 8
	_beam.rows = 8
	_beam.duration = 3.6
	_beam.effect_size = maxf(height * 1.15, radius * 3.8)
	_beam.intensity = beam_intensity
	_beam.alpha_gamma = beam_alpha_gamma
	_beam.tint = Color.WHITE
	_beam.loop = true
	_beam.loop_start = 0.18
	_beam.loop_ping_pong = true
	_beam.auto_free = false
	_beam.billboard = true
	_beam.distortion = 0.0
	_beam.edge_softness = 0.14
	_beam.camera_offset = 0.35
	_beam.position = Vector3(0.0, height * 0.44, 0.0)
	add_child(_beam)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "SoftSpotlightBounce"
	_light.light_color = Color(1.0, 0.88, 0.62)
	_light.light_energy = bounce_energy
	_light.omni_range = radius * 3.6
	_light.omni_attenuation = 1.25
	_light.position = Vector3(0.0, 0.85, 0.0)
	_light.shadow_enabled = false
	add_child(_light)


func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_light):
		_light.light_energy = bounce_energy + bounce_swing * sin(_clock * 2.1)
