class_name FlipbookVFX
extends Node3D
## Plays a grid-packed VFX flipbook texture on a camera-facing additive quad.

const FLIPBOOK_SHADER := preload("res://addons/seahill_vfx/shaders/flipbook_vfx.gdshader")

@export var flipbook_texture: Texture2D
@export var cols: int = 8
@export var rows: int = 8
@export var duration: float = 1.2
@export var effect_size: float = 4.0
@export var intensity: float = 1.5
## Above 1.0 thin glow stays translucent instead of becoming an opaque additive
## sheet. Set it on anything that loops over something the player must read, like
## the tutorial beacon; leave the default for one-shot casts.
@export var alpha_gamma: float = 1.0
@export var tint: Color = Color.WHITE
@export var loop: bool = false
@export var loop_start: float = 0.0
@export var loop_ping_pong: bool = false
@export var auto_free: bool = true
@export var billboard: bool = true
@export var delay: float = 0.0
@export var roll_angle: float = 0.0
@export var seed: float = 0.0
@export var distortion: float = 0.018
@export var edge_softness: float = 0.22
@export var camera_offset: float = 0.0

var _mesh_instance: MeshInstance3D
var _material: ShaderMaterial
var _elapsed: float = 0.0


func _ready() -> void:
	_build_quad()
	_sync_material()
	if delay > 0.0 and _mesh_instance != null:
		_mesh_instance.visible = false


func _process(delta: float) -> void:
	if _material == null:
		return
	_elapsed += delta
	if _elapsed < delay:
		return
	if _mesh_instance != null and not _mesh_instance.visible:
		_mesh_instance.visible = true
	var play_elapsed := _elapsed - delay
	var safe_duration := maxf(duration, 0.01)
	if play_elapsed >= safe_duration:
		if loop:
			var start_p := clampf(loop_start, 0.0, 0.95)
			var span := maxf(1.0 - start_p, 0.05)
			var loop_dur := safe_duration * span
			var extra := play_elapsed - safe_duration
			if loop_ping_pong:
				var cycle := fmod(extra, loop_dur * 2.0)
				var u := cycle / loop_dur
				var progress := (1.0 - u * span) if u <= 1.0 else (start_p + (u - 1.0) * span)
				_material.set_shader_parameter("progress", clampf(progress, 0.0, 1.0))
			else:
				var progress := start_p + (fmod(extra, loop_dur) / loop_dur) * span
				_material.set_shader_parameter("progress", clampf(progress, 0.0, 1.0))
			return
		else:
			_material.set_shader_parameter("progress", 1.0)
			if auto_free:
				queue_free()
			return
	_material.set_shader_parameter("progress", clampf(play_elapsed / safe_duration, 0.0, 1.0))


func fade_out(fade_seconds: float, fade_delay: float = 0.0) -> void:
	if _material == null:
		return
	var fade := create_tween()
	if fade_delay > 0.0:
		fade.tween_interval(fade_delay)
	fade.tween_method(func(value: float):
		if _material != null:
			_material.set_shader_parameter("intensity", value)
	, intensity, 0.0, maxf(fade_seconds, 0.01))


func _build_quad() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(effect_size, effect_size)

	_material = ShaderMaterial.new()
	_material.shader = FLIPBOOK_SHADER

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = quad
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)


func _sync_material() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("flipbook_tex", flipbook_texture)
	_material.set_shader_parameter("cols", maxi(cols, 1))
	_material.set_shader_parameter("rows", maxi(rows, 1))
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("intensity", intensity)
	_material.set_shader_parameter("alpha_gamma", alpha_gamma)
	_material.set_shader_parameter("billboard", billboard)
	_material.set_shader_parameter("roll_angle", roll_angle)
	_material.set_shader_parameter("seed", seed)
	_material.set_shader_parameter("distortion", distortion)
	_material.set_shader_parameter("edge_softness", edge_softness)
	_material.set_shader_parameter("camera_offset", camera_offset)
	_material.set_shader_parameter("progress", 0.0)


## Instantiates and plays a flipbook VFX at world_pos under parent.
static func play(
	parent: Node,
	texture: Texture2D,
	world_pos: Vector3,
	size: float = 4.0,
	p_cols: int = 8,
	p_rows: int = 8,
	p_duration: float = 1.2
) -> Node3D:
	var vfx := new()
	vfx.flipbook_texture = texture
	vfx.effect_size = size
	vfx.cols = p_cols
	vfx.rows = p_rows
	vfx.duration = p_duration
	parent.add_child(vfx)
	if vfx.is_inside_tree():
		vfx.global_position = world_pos
	else:
		vfx.position = world_pos
	return vfx
