class_name PlayerDebugOverlay
extends CanvasLayer

## Optional lightweight development overlay (toggle with F3) kept separate from gameplay.

@export var start_visible: bool = false
@export var toggle_key: Key = KEY_F3

var _player: PlayerController
var _panel: PanelContainer
var _label: Label


func _ready() -> void:
	layer = 20
	_build_ui()
	_panel.visible = start_visible


func bind_player(player: PlayerController) -> void:
	_player = player


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(18, 18)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.055, 0.1, 0.82)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.85, 0.71, 0.43, 0.65)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.corner_radius_bottom_left = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82, 1.0))
	_panel.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == toggle_key:
			_panel.visible = not _panel.visible
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	if _player == null or not is_instance_valid(_player):
		_label.text = "Player Debug (F3): no player bound"
		return
	var speed := _player.get_current_speed()
	var grounded := _player.is_on_floor()
	var pres := _player.get_presentation()
	var anim_state := pres.get_current_state() if pres != null else "None"
	var rig := _player.get_camera_rig()
	var cam_dist := rig.get_distance() if rig != null else 0.0
	var interactor := _player.get_interactor()
	var focused := interactor.get_focused_interactable() if interactor != null else null
	var target_text := focused.get_interaction_prompt() if focused != null else "None"
	_label.text = "PLAYER DEBUG (F3)\nSpeed: %.2f m/s\nGrounded: %s\nAnimation: %s\nCamera Dist: %.2f m\nInteractable: %s" % [
		speed,
		str(grounded),
		anim_state,
		cam_dist,
		target_text,
	]
