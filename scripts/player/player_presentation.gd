class_name PlayerPresentation
extends Node3D

signal state_changed(state_name: String)

const EXPECTED_ANIMATIONS: Array[String] = [
	"Idle",
	"Walking_A",
	"Running_A",
	"Jump_Start",
	"Jump_Idle",
	"Jump_Land",
]

const LOOPING_ANIMATIONS: Array[String] = [
	"Idle",
	"Walking_A",
	"Running_A",
	"Jump_Idle",
]

const VISIBLE_HAND_MESHES: Array[String] = [
	"1H_Sword",
	"Round_Shield",
]

const STATE_ANIMATIONS := {
	"Idle": "Idle",
	"Walk": "Walking_A",
	"Run": "Running_A",
	"Jump": "Jump_Start",
	"Fall": "Jump_Idle",
	"Land": "Jump_Land",
}

const FALLBACK_ANIMATION := "Idle"
const RUN_SPEED_THRESHOLD := 4.5
const WALK_SPEED_THRESHOLD := 0.2
const JUMP_VELOCITY_THRESHOLD := 0.25

@export var model_path: NodePath = ^"Model"
@export var run_speed_threshold: float = RUN_SPEED_THRESHOLD
@export var walk_speed_threshold: float = WALK_SPEED_THRESHOLD
@export var jump_velocity_threshold: float = JUMP_VELOCITY_THRESHOLD
@export var land_lock_duration: float = 0.18

var _model: Node3D
var _animation_player: AnimationPlayer
var _skeleton: Skeleton3D
var _tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _current_state: String = "Idle"
var _land_lock: float = 0.0
var _initialized: bool = false
var _action_lock_token: int = 0
var _in_skill_action: bool = false
var _mounted_visual: bool = false
var _pre_mount_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	setup()


func setup() -> void:
	if _initialized:
		return
	_model = get_node_or_null(model_path) as Node3D
	if _model == null:
		push_warning("PlayerPresentation: model node not found at %s" % model_path)
		return
	_animation_player = _model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_skeleton = _model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if _animation_player == null:
		push_warning("PlayerPresentation: AnimationPlayer not found in model")
		return
	_configure_looping_animations()
	_configure_weapon_visibility()
	_build_animation_tree()
	_initialized = true
	request_state("Idle")


func _configure_looping_animations() -> void:
	for animation_name in LOOPING_ANIMATIONS:
		if not _animation_player.has_animation(animation_name):
			continue
		var animation: Animation = _animation_player.get_animation(animation_name)
		if animation != null:
			animation.loop_mode = Animation.LOOP_LINEAR


func _configure_weapon_visibility() -> void:
	if _skeleton == null:
		return
	for attachment_name in ["handslot_l", "handslot_r"]:
		var attachment := _skeleton.find_child(attachment_name, true, false) as BoneAttachment3D
		if attachment == null:
			continue
		for child in attachment.get_children():
			if child is MeshInstance3D:
				var mesh_instance := child as MeshInstance3D
				mesh_instance.visible = VISIBLE_HAND_MESHES.has(String(mesh_instance.name))


func _build_animation_tree() -> void:
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	add_child(_tree)
	var root := AnimationNodeStateMachine.new()
	for state_name in STATE_ANIMATIONS.keys():
		var animation_name := _resolve_animation_name(String(STATE_ANIMATIONS[state_name]))
		_add_state(root, String(state_name), animation_name)
	_add_transitions(root)
	_tree.tree_root = root
	_tree.anim_player = _tree.get_path_to(_animation_player)
	_tree.active = true
	_playback = _tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _playback != null:
		_playback.start("Idle")


func _add_state(root: AnimationNodeStateMachine, state_name: String, animation_name: String) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = animation_name
	root.add_node(state_name, node, Vector2.ZERO)


func _add_transitions(root: AnimationNodeStateMachine) -> void:
	var pairs: Array[Array] = [
		["Idle", "Walk"], ["Idle", "Run"], ["Idle", "Jump"],
		["Walk", "Idle"], ["Walk", "Run"], ["Walk", "Jump"],
		["Run", "Idle"], ["Run", "Walk"], ["Run", "Jump"],
		["Jump", "Fall"], ["Jump", "Land"], ["Jump", "Idle"],
		["Fall", "Land"], ["Fall", "Idle"],
		["Land", "Idle"], ["Land", "Walk"], ["Land", "Run"],
	]
	for pair in pairs:
		var from_state: String = pair[0]
		var to_state: String = pair[1]
		var transition := AnimationNodeStateMachineTransition.new()
		transition.xfade_time = 0.12
		transition.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_DISABLED
		root.add_transition(from_state, to_state, transition)


func _resolve_animation_name(animation_name: String) -> String:
	if _animation_player != null and _animation_player.has_animation(animation_name):
		return animation_name
	return FALLBACK_ANIMATION


func play_skill_action(anim_name: String, blend_in: float = 0.10, max_dur: float = 1.25) -> float:
	if not _initialized or _animation_player == null or not _animation_player.has_animation(anim_name):
		return 0.0
	var anim := _animation_player.get_animation(anim_name)
	var dur := 0.85
	if anim != null:
		anim.loop_mode = Animation.LOOP_NONE
		dur = clampf(anim.length, 0.40, max_dur)
	_in_skill_action = true
	if _tree != null:
		_tree.active = false
	_animation_player.play(anim_name, blend_in)
	_action_lock_token += 1
	var token := _action_lock_token
	if is_inside_tree():
		get_tree().create_timer(dur).timeout.connect(func() -> void:
			if token != _action_lock_token or not is_instance_valid(self):
				return
			_in_skill_action = false
			if _tree != null:
				_tree.active = true
				if _playback != null:
					_playback.travel(_current_state)
		)
	return dur


var _cosmetic_wings_node: Node3D


func equip_cosmetic_wings(asset_path: String = "res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb") -> bool:
	unequip_cosmetic_wings()
	if asset_path.is_empty() or not ResourceLoader.exists(asset_path):
		return false
	var scn := load(asset_path) as PackedScene
	if scn == null:
		return false
	var inst := scn.instantiate() as Node3D
	if inst == null:
		return false
	inst.name = "EquippedCosmeticWings"
	inst.scale = Vector3.ONE * 1.9
	inst.position = Vector3(0.0, 0.15, -0.25)
	inst.rotation_degrees = Vector3.ZERO
	var idle_tw := inst.create_tween().set_loops()
	idle_tw.tween_property(inst, "rotation_degrees:x", 2.8, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle_tw.tween_property(inst, "rotation_degrees:x", -2.2, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _skeleton != null:
		var ba: BoneAttachment3D = null
		for candidate: String in ["chest", "Chest", "spine", "Spine", "torso", "Torso"]:
			var idx := _skeleton.find_bone(candidate)
			if idx >= 0:
				ba = BoneAttachment3D.new()
				ba.name = "CosmeticWingsAttachment"
				ba.bone_name = _skeleton.get_bone_name(idx)
				_skeleton.add_child(ba)
				ba.add_child(inst)
				_cosmetic_wings_node = ba
				return true
		_skeleton.add_child(inst)
	else:
		add_child(inst)
	_cosmetic_wings_node = inst
	return true


func unequip_cosmetic_wings() -> void:
	if _cosmetic_wings_node != null and is_instance_valid(_cosmetic_wings_node):
		_cosmetic_wings_node.queue_free()
	_cosmetic_wings_node = null


func get_weapon_muzzle_position(slot_name: String = "handslot_r") -> Vector3:
	if _skeleton != null:
		var ba := _skeleton.find_child(slot_name, true, false) as BoneAttachment3D
		if ba != null:
			return ba.global_position + Vector3(0.0, 0.18, 0.0)
	return global_position + Vector3(0.0, 1.05, 0.0)


func update_state(horizontal_speed: float, vertical_velocity: float, on_floor: bool, delta: float) -> String:
	if not _initialized:
		return _current_state
	if _mounted_visual:
		request_state("Idle")
		return _current_state
	var next_state := "Idle"
	if not on_floor:
		_land_lock = 0.0
		if vertical_velocity > jump_velocity_threshold:
			next_state = "Jump"
		else:
			next_state = "Fall"
	elif _land_lock > 0.0:
		_land_lock = maxf(_land_lock - delta, 0.0)
		if _land_lock > 0.0:
			next_state = "Land"
		else:
			next_state = _locomotion_state(horizontal_speed)
	else:
		next_state = _locomotion_state(horizontal_speed)
	request_state(next_state)
	return _current_state


func set_mounted_visual(mounted: bool, saddle_height: float = 1.0) -> void:
	if mounted:
		if not _mounted_visual:
			_pre_mount_position = position
		_mounted_visual = true
		_mount_saddle_offset = maxf(saddle_height - 0.65, 0.0)
		position = _pre_mount_position + Vector3(0.0, _mount_saddle_offset, 0.0)
		request_state("Idle")
	else:
		_mounted_visual = false
		_mount_saddle_offset = 0.0
		position = _pre_mount_position


var _mount_saddle_offset: float = 0.0


func set_mounted_y_offset(hover_y: float) -> void:
	if _mounted_visual:
		position = _pre_mount_position + Vector3(0.0, _mount_saddle_offset + hover_y, 0.0)


func _locomotion_state(horizontal_speed: float) -> String:
	if horizontal_speed > run_speed_threshold:
		return "Run"
	if horizontal_speed > walk_speed_threshold:
		return "Walk"
	return "Idle"


func notify_landed() -> void:
	if not _initialized:
		return
	_land_lock = land_lock_duration
	request_state("Land")


func request_state(state_name: String) -> void:
	if not _initialized or state_name == _current_state:
		return
	if not STATE_ANIMATIONS.has(state_name):
		return
	_current_state = state_name
	var animation_name := _resolve_animation_name(String(STATE_ANIMATIONS[state_name]))
	if _playback != null:
		_playback.travel(state_name)
	elif _animation_player != null:
		if _animation_player.current_animation != animation_name:
			_animation_player.play(animation_name)
		_animation_player.seek(0.0, true)
	state_changed.emit(state_name)


func get_current_state() -> String:
	return _current_state


func is_initialized() -> bool:
	return _initialized


func get_animation_player() -> AnimationPlayer:
	return _animation_player


func get_animation_tree() -> AnimationTree:
	return _tree


func get_state_playback() -> AnimationNodeStateMachinePlayback:
	return _playback


func get_state_animation(state_name: String) -> String:
	return String(STATE_ANIMATIONS.get(state_name, FALLBACK_ANIMATION))


func get_missing_expected_animations() -> Array[String]:
	var missing: Array[String] = []
	if _animation_player == null:
		return missing.duplicate()
	for animation_name in EXPECTED_ANIMATIONS:
		if not _animation_player.has_animation(animation_name):
			missing.append(animation_name)
	return missing


func get_available_state_names() -> Array[String]:
	var names: Array[String] = []
	for state_name in STATE_ANIMATIONS.keys():
		names.append(String(state_name))
	return names
