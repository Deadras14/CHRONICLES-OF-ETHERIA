class_name Phase2ValidationTest
extends SceneTree

var _failures: PackedStringArray = []
var _checks: int = 0
var _test_root: Node3D
var manager: Node


func _initialize() -> void:
	print("=== PHASE 2 AUTOMATED VALIDATION ===")
	_run.call_deferred()


func _run() -> void:
	_test_root = Node3D.new()
	_test_root.name = "Phase2TestRoot"
	root.add_child(_test_root)

	_check_configs()
	_check_identity_and_registry()
	_check_rate_limiter_and_validator()
	await _check_spawner()
	await _check_network_manager_loopback()

	_report()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("  [FAIL] " + message)
	return condition


func _check_configs() -> void:
	print("\n[1] ServerConfig & ClientConfig")
	var sc := ServerConfig.new()
	_check(sc.is_valid(), "Default ServerConfig must be valid")
	_check(sc.bind_address == "127.0.0.1" and sc.port == 7777, "Default server bind/port must be 127.0.0.1:7777")

	var sc_cli := ServerConfig.from_sources(PackedStringArray(["--port=7820", "--bind-address=0.0.0.0", "--max-players=16"]))
	_check(sc_cli.is_valid() and sc_cli.port == 7820 and sc_cli.bind_address == "0.0.0.0" and sc_cli.max_players == 16, "ServerConfig CLI parsing failed")

	var sc_bad := ServerConfig.from_sources(PackedStringArray(["--port=99999"]))
	_check(not sc_bad.is_valid(), "Invalid server port must fail validation")

	var cc := ClientConfig.new()
	_check(cc.is_valid(), "Default ClientConfig must be valid")
	_check(ClientConfig.should_auto_connect(PackedStringArray(["--server=127.0.0.1"])), "should_auto_connect must detect --server")
	_check(not ClientConfig.should_auto_connect(PackedStringArray([])), "should_auto_connect must be false without flags/env")

	var cc_bad := ClientConfig.from_sources(PackedStringArray(["--server=bad host"]))
	_check(not cc_bad.is_valid(), "ClientConfig with whitespace host must fail validation")


func _check_identity_and_registry() -> void:
	print("\n[2] PlayerIdentity & ConnectionRegistry")
	var id1 := PlayerIdentity.create(2, 1001, "  Hero\nOne  ")
	_check(id1.is_valid(), "Valid PlayerIdentity expected")
	_check(id1.display_name == "Hero One", "Display name sanitization failed: " + id1.display_name)

	var id_blank := PlayerIdentity.create(3, 1002, "   ")
	_check(id_blank.display_name == "Wanderer 3", "Blank display name fallback failed: " + id_blank.display_name)

	var reg := ConnectionRegistry.new()
	_check(reg.add(id1), "Registry add id1 failed")
	_check(not reg.add(id1), "Duplicate peer/network_id must be rejected")
	_check(reg.add(id_blank), "Registry add id_blank failed")
	_check(reg.count() == 2, "Registry count expected 2")
	_check(reg.get_by_network_id(1001) == id1, "Registry lookup by network_id failed")
	var removed := reg.remove_by_peer(2)
	_check(removed == id1 and reg.count() == 1 and not reg.has_network_id(1001), "Registry removal failed")


func _check_rate_limiter_and_validator() -> void:
	print("\n[3] InputRateLimiter & PlayerInputValidator")
	var limiter := InputRateLimiter.new(3)
	_check(limiter.allow(1000) and limiter.allow(1100) and limiter.allow(1200), "Rate limiter should allow up to limit")
	_check(not limiter.allow(1300), "Rate limiter should block 4th message inside 1s window")
	_check(limiter.allow(2100), "Rate limiter should allow again after window expires")

	var valid_payload := {"seq": 5, "move_x": 0.6, "move_y": -0.8, "sprint": true, "jump": false, "camera_yaw": 1.25}
	var res := PlayerInputValidator.validate(valid_payload, 4)
	_check(bool(res.get("valid", false)), "Valid input payload rejected: " + str(res.get("error", "")))

	var stale_res := PlayerInputValidator.validate(valid_payload, 5)
	_check(not bool(stale_res.get("valid", true)) and stale_res.get("error") == "stale_sequence", "Stale sequence must be rejected")

	var bad_move := {"seq": 6, "move_x": 5.0, "move_y": 0.0, "sprint": false, "jump": false, "camera_yaw": 0.0}
	var bad_res := PlayerInputValidator.validate(bad_move, 5)
	_check(not bool(bad_res.get("valid", true)), "Out-of-range move must be rejected")

	var nan_move := {"seq": 6, "move_x": NAN, "move_y": 0.0, "sprint": false, "jump": false, "camera_yaw": 0.0}
	_check(not bool(PlayerInputValidator.validate(nan_move, 5).get("valid", true)), "NAN move must be rejected")


func _check_spawner() -> void:
	print("\n[4] PlayerSpawner & Authority Modes")
	var spawner := PlayerSpawner.new()
	var id_srv := PlayerIdentity.create(10, 2001, "ServerHero")
	var p_srv := spawner.spawn_player(_test_root, id_srv, PlayerController.AuthorityMode.SERVER_SIMULATION, Transform3D(Basis.IDENTITY, Vector3(1, 0, 1)))
	await process_frame
	_check(p_srv != null and p_srv.authority_mode == PlayerController.AuthorityMode.SERVER_SIMULATION, "Server player spawn failed")
	_check(p_srv != null and p_srv.get_camera_rig() != null and not p_srv.get_camera_rig().is_camera_active(), "Server player camera must be inactive")
	_check(p_srv != null and p_srv.get_player_input() != null and not p_srv.get_player_input().is_input_enabled(), "Server player input must be disabled")
	_check(spawner.despawn_player(p_srv), "Player despawn failed")
	await process_frame


func _check_network_manager_loopback() -> void:
	print("\n[5] NetworkManager Loopback & Authority")
	manager = root.get_node_or_null("/root/NetworkManager")
	if not _check(manager != null, "NetworkManager autoload must be available in tree"):
		return

	var world_scene := load("res://scenes/world/player_test_arena.tscn") as PackedScene
	var server_world := world_scene.instantiate() as Node3D
	_test_root.add_child(server_world)

	var sc := ServerConfig.new()
	sc.port = 7825
	sc.bind_address = "127.0.0.1"
	var start_err: Error = manager.start_server(sc, server_world, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 6)))
	_check(start_err == OK and manager.is_server_running(), "NetworkManager.start_server failed")

	# Simulate handshake + input authority through ServerHost directly in single-tree loopback
	var host: ServerHost = manager.get("server_host") as ServerHost
	_check(host != null, "ServerHost missing on NetworkManager")
	if host != null:
		host.handle_peer_connected(2)
		host.handle_hello(2, {"protocol_version": ServerHost.PROTOCOL_VERSION, "display_name": "PeerTwo"})
		host.handle_peer_connected(3)
		host.handle_hello(3, {"protocol_version": ServerHost.PROTOCOL_VERSION, "display_name": "PeerThree"})
		_check(host.get_player_count() == 2, "Expected 2 spawned players on server, got %d" % host.get_player_count())

		var p2 := host.get_player(2)
		var p3 := host.get_player(3)
		_check(p2 != null and p3 != null, "Both server player instances must exist")
		if p2 != null and p3 != null:
			_check(p2.global_position.distance_to(p3.global_position) > 0.5, "Spawn ring must separate players")
			var start_pos := p2.global_position
			host.handle_input(2, {"seq": 1, "move_x": 0.0, "move_y": -1.0, "sprint": true, "jump": false, "camera_yaw": 0.0})
			for _i in 15:
				await physics_frame
			_check(p2.global_position.distance_to(start_pos) > 0.3, "Peer 2 should move after valid server input")
			# Invalid input from peer 2 (overspeed move_x=9.0) must be rejected
			var rejected_before := int(host.get_stats().get("inputs_rejected", 0))
			host.handle_input(2, {"seq": 2, "move_x": 9.0, "move_y": 0.0, "sprint": true, "jump": false, "camera_yaw": 0.0})
			var rejected_after := int(host.get_stats().get("inputs_rejected", 0))
			_check(rejected_after == rejected_before + 1, "Invalid movement input must be rejected by server")

		# Disconnect peer 2, verify peer 3 remains
		host.handle_peer_disconnected(2)
		_check(host.get_player_count() == 1 and host.get_player(3) != null, "Peer 3 must remain after peer 2 disconnects")

	var snap: Dictionary = manager.get_status_snapshot()
	_check(snap.get("mode") == "server" and snap.has("server") and snap.has("client"), "get_status_snapshot shape invalid")

	manager.stop_server("test_complete")
	_check(not manager.is_server_running(), "Server must stop cleanly")
	server_world.queue_free()


func _report() -> void:
	print("\n=== SUMMARY ===")
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.size() > 0:
		print("RESULT: FAILED")
		for f in _failures:
			print("  - " + f)
		quit(1)
	else:
		print("RESULT: ALL TESTS PASSED")
		quit(0)
