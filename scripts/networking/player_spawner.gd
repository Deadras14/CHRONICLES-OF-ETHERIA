class_name PlayerSpawner
extends RefCounted

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"

var _scene: PackedScene


func _init(scene: PackedScene = null) -> void:
	_scene = scene


func spawn_player(parent: Node, identity: PlayerIdentity, authority_mode: int, spawn_transform: Transform3D) -> PlayerController:
	if parent == null or identity == null or not identity.is_valid():
		return null
	var scene := _get_scene()
	if scene == null:
		return null
	var player := scene.instantiate() as PlayerController
	if player == null:
		return null
	player.name = "Player_%d" % identity.peer_id
	player.initial_network_id = identity.network_id
	player.local_player = false
	parent.add_child(player)
	player.assign_network_id(identity.network_id)
	player.global_position = spawn_transform.origin
	player.global_rotation = spawn_transform.basis.get_euler()
	player.set_character_identity(identity.display_name, 1, player.get_character_class())
	player.set_account_role(identity.account_role)
	if authority_mode == PlayerController.AuthorityMode.LOCAL_PREDICTION:
		player.acquire_local_authority()
	else:
		player.set_authority_mode(authority_mode)
	return player


func despawn_player(player: PlayerController) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.get_parent() != null:
		player.get_parent().remove_child(player)
	player.queue_free()
	return true


func get_scene() -> PackedScene:
	return _get_scene()


func _get_scene() -> PackedScene:
	if _scene == null:
		_scene = load(PLAYER_SCENE_PATH) as PackedScene
	return _scene
