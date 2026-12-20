class_name PlayerInteractor
extends Marker3D

## Detects nearby Interactable targets from the player's InteractionOrigin marker
## and triggers interaction requests safely without coupling to NPC/quest logic.

signal focused_interactable_changed(target: Interactable)
signal interaction_triggered(target: Interactable)

@export var interaction_distance: float = 2.6
@export var interaction_mask: int = 4

var _owner_actor: Node3D
var _focused: Interactable


func _ready() -> void:
	_owner_actor = get_parent() as Node3D


func get_focused_interactable() -> Interactable:
	if _focused != null and not is_instance_valid(_focused):
		_set_focused(null)
	return _focused


func get_interaction_distance() -> float:
	return interaction_distance


func set_interaction_distance(distance: float) -> void:
	interaction_distance = maxf(distance, 0.2)


func find_nearest_interactable() -> Interactable:
	if not is_inside_tree() or get_world_3d() == null:
		return null
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return null
	var shape := SphereShape3D.new()
	shape.radius = maxf(interaction_distance, 0.2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = global_transform
	query.collision_mask = interaction_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var results := space_state.intersect_shape(query, 16)
	var best: Interactable = null
	var best_dist_sq := INF
	for hit in results:
		var collider: Variant = hit.get("collider", null)
		if not (collider is Interactable):
			continue
		var candidate := collider as Interactable
		if not candidate.can_interact(_owner_actor):
			continue
		var dist_sq := global_position.distance_squared_to(candidate.global_position)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = candidate
	return best


func refresh_focus() -> Interactable:
	var nearest := find_nearest_interactable()
	_set_focused(nearest)
	return _focused


func try_interact() -> bool:
	var target := refresh_focus()
	if target == null:
		return false
	var actor: Node = _owner_actor if _owner_actor != null else self
	var accepted := target.interact(actor)
	if accepted:
		interaction_triggered.emit(target)
	return accepted


func _set_focused(target: Interactable) -> void:
	if _focused == target:
		return
	_focused = target
	focused_interactable_changed.emit(_focused)
