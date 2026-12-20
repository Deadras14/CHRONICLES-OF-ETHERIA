class_name SeahillUIFocus
extends ColorRect
## Shape-aware tutorial focus for Control nodes. Pure canvas shader; no textures or plugins.

enum Shape { ROUNDED_RECT, CIRCLE, PILL, RECT }

const FOCUS_SHADER := preload("res://addons/seahill_vfx/effects/ui_focus/ui_focus.gdshader")
const DEFAULT_PADDING := 17.0

@export var colour := Color(1.0, 0.76, 0.32, 1.0)
@export_range(0.0, 1.5, 0.05) var intensity := 1.0
@export_range(6.0, 36.0, 1.0) var padding := DEFAULT_PADDING
@export var shape: Shape = Shape.ROUNDED_RECT
## Set to zero to use the shape default, or provide an explicit UI-canvas pixel radius.
@export_range(0.0, 128.0, 1.0) var custom_corner_radius := 0.0

var _target: Control
var _material: ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	color = Color.WHITE
	top_level = true
	z_index = 250
	_material = ShaderMaterial.new()
	_material.shader = FOCUS_SHADER
	material = _material
	_sync()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree() or not _target.is_visible_in_tree():
		visible = false
		return
	var rect := _target.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		visible = false
		return
	visible = true
	global_position = rect.position - Vector2.ONE * padding
	size = rect.size + Vector2.ONE * (padding * 2.0)
	_material.set_shader_parameter("control_size", rect.size)
	_material.set_shader_parameter("canvas_size", size)
	_material.set_shader_parameter("shape_type", int(shape))
	_material.set_shader_parameter("padding", padding)
	_material.set_shader_parameter("corner_override", custom_corner_radius)
	_material.set_shader_parameter("colour", colour)
	_material.set_shader_parameter("intensity", intensity)


## Adds one focus effect to [param control]. Shape may be ROUNDED_RECT, CIRCLE, PILL or RECT.
static func attach(control: Control, target_shape: Shape = Shape.ROUNDED_RECT) -> SeahillUIFocus:
	if not is_instance_valid(control):
		return null
	var existing := control.get_node_or_null("SeahillUIFocus")
	if existing is SeahillUIFocus:
		existing.shape = target_shape
		return existing
	var focus := SeahillUIFocus.new()
	focus.name = "SeahillUIFocus"
	focus._target = control
	focus.shape = target_shape
	control.add_child(focus)
	return focus


## Removes the focus effect from [param control], if present.
static func detach(control: Control) -> void:
	if not is_instance_valid(control):
		return
	var focus := control.get_node_or_null("SeahillUIFocus")
	if is_instance_valid(focus):
		control.remove_child(focus)
		focus.queue_free()
