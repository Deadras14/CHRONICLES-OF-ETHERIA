class_name SeahillEffectAnchor
extends Node3D
## Keeps an effect tied to an actor that moves, instead of to the position the
## spell was cast at. Effects that linger (a mark, a ward, a concentration
## tether) must follow their subject or they read as a mistake the moment the
## subject takes a step; a one-shot burst at a point on the ground does not need
## this. Add it as a child of the effect's own root, not of the actor, so the
## actor's death cannot strand the visual.
##
##	var anchor := SeahillEffectAnchor.track(scene, enemy, Vector3.UP * 1.1)
##	mark.position = anchor.point()
##	anchor.on_frame = func(delta): redraw(anchor.point())
##	anchor.released.connect(...)   # when the subject leaves the tree
##	anchor.release()               # stop tracking and free
##
## An effect that was never attached uses pinned() so it still gets the frame
## hook and the same lifetime rules.

signal released

## The actor being followed. Cleared when it leaves the tree.
var subject: Node3D
## Offset from the subject's origin, in the subject's own frame.
var offset := Vector3.ZERO
## The position this anchor last handed out, in world coordinates.
var current := Vector3.ZERO
## Called once per frame with delta while the anchor is alive, after the subject
## has been sampled. Use it to rebuild geometry that spans a moving point.
var on_frame: Callable
## Movement threshold in world units, so a stationary subject costs nothing.
var epsilon := 0.01

var _released := false
var _pinned := false


## Follow `to_follow`. A null subject pins the anchor to `at` instead.
static func track(parent: Node, to_follow: Node3D, at := Vector3.ZERO) -> SeahillEffectAnchor:
	var anchor := SeahillEffectAnchor.new()
	anchor.name = "EffectAnchor"
	anchor.offset = at
	parent.add_child(anchor)
	if to_follow == null or not is_instance_valid(to_follow):
		anchor._pinned = true
		anchor.current = at
	else:
		anchor.subject = to_follow
		anchor.current = anchor._subject_point()
	anchor.global_position = anchor.current
	return anchor


## An anchor fixed to a world position.
static func pinned(parent: Node, world_point: Vector3) -> SeahillEffectAnchor:
	return track(parent, null, world_point)


## The subject's live world position, or the last known one once it is gone.
func point() -> Vector3:
	return current


## Stop following and free the anchor. Safe to call twice.
func release(seconds := 0.0) -> void:
	if _released:
		return
	_released = true
	subject = null
	if seconds <= 0.0:
		queue_free()
	else:
		get_tree().create_timer(seconds).timeout.connect(queue_free)


func _process(delta: float) -> void:
	if _released:
		return
	if not _pinned:
		if subject == null or not is_instance_valid(subject) or not subject.is_inside_tree():
			# The actor died or the scene changed: report it once, then let the
			# owner decide whether the effect ends or stays where it was.
			_released = true
			subject = null
			released.emit()
			return
		var next := _subject_point()
		if next.distance_to(current) >= epsilon:
			current = next
			global_position = current
	if on_frame.is_valid():
		on_frame.call(delta)


func _subject_point() -> Vector3:
	if subject == null or not is_instance_valid(subject):
		return current
	return subject.global_position + (subject.global_transform.basis * offset)
