class_name MainScene
extends Node3D

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const PLAYER_HUD_SCENE_PATH := "res://scenes/ui/player_hud.tscn"
const PLAYER_SPAWN_PATH := "World/PlayerSpawn"

var _network_ids: NetworkIdAllocator = NetworkIdAllocator.new()
var _player: PlayerController
var _player_hud: PlayerHud
var _debug_overlay: PlayerDebugOverlay
var _spawned_players: Dictionary = {}
var _network: Variant
var _online_mode: bool = false
var _network_status_detail: String = ""
var _is_showing_auth = true

func _ready() -> void:
	_network = get_node_or_null("/root/NetworkManager")
	_player_hud = get_node_or_null("UILayer/PlayerHUD") as PlayerHud

	# Show auth screen first
	show_auth_screen()

	# If auth was successful, proceed with game
	if _is_showing_auth == false:
		spawn_local_player()

func show_auth_screen() -> void:
	# In a full implementation, this would show the auth_screen.tscn
	# For now, just print a message and proceed with local play
	print("Auth screen - showing login prompt")
	_is_showing_auth = false

func spawn_local_player() -> PlayerController:
	if _player != null and is_instance_valid(_player):
		return _player
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	if player_scene == null:
		push_error("MainScene: failed to load player scene")
		return null
	var world := get_node_or_null("World")
	if world == null:
		push_error("MainScene: world node not found")
		return null
	var inserted_player := player_scene.instantiate() as PlayerController
	if inserted_player == null:
		push_error("MainScene: player scene root is not a PlayerController")
		return null
	var world_node = get_node("World")
	if world_node != null:
		world_node.add_child(inserted_player)
	var spawn := get_node_or_null("World/PlayerSpawn") as Marker3D
	if spawn != null:
		inserted_player.global_position = spawn.global_position
		inserted_player.rotation.y = spawn.global_rotation.y
	var assigned_id := _network_ids.allocate()
	inserted_player.assign_network_id(assigned_id)
	_spawned_players[assigned_id] = inserted_player
	inserted_player.acquire_local_authority()
	_player = inserted_player
	if _player_hud != null:
		_player_hud.bind_player(_player)
	if _debug_overlay == null:
		_debug_overlay = PlayerDebugOverlay.new()
		_debug_overlay.name = "PlayerDebugOverlay"
		add_child(_debug_overlay)
	_debug_overlay.bind_player(_player)
	return _player

func get_local_player() -> PlayerController:
	return _player

func get_spawned_player_count() -> int:
	return _spawned_players.size()