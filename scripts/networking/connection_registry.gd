class_name ConnectionRegistry
extends RefCounted

var _by_peer: Dictionary = {}
var _by_network_id: Dictionary = {}


func add(identity: PlayerIdentity) -> bool:
	if identity == null or not identity.is_valid():
		return false
	if _by_peer.has(identity.peer_id):
		return false
	if _by_network_id.has(identity.network_id):
		return false
	_by_peer[identity.peer_id] = identity
	_by_network_id[identity.network_id] = identity.peer_id
	return true


func remove_by_peer(peer_id: int) -> PlayerIdentity:
	if not _by_peer.has(peer_id):
		return null
	var identity := _by_peer[peer_id] as PlayerIdentity
	_by_peer.erase(peer_id)
	if identity != null:
		_by_network_id.erase(identity.network_id)
	return identity


func has_peer(peer_id: int) -> bool:
	return _by_peer.has(peer_id)


func has_network_id(network_id: int) -> bool:
	return _by_network_id.has(network_id)


func get_by_peer(peer_id: int) -> PlayerIdentity:
	return _by_peer.get(peer_id, null) as PlayerIdentity


func get_by_network_id(network_id: int) -> PlayerIdentity:
	if not _by_network_id.has(network_id):
		return null
	return get_by_peer(int(_by_network_id[network_id]))


func get_all() -> Array[PlayerIdentity]:
	var result: Array[PlayerIdentity] = []
	for peer_id: Variant in _by_peer.keys():
		var identity := _by_peer[peer_id] as PlayerIdentity
		if identity != null:
			result.append(identity)
	result.sort_custom(func(a: PlayerIdentity, b: PlayerIdentity) -> bool: return a.peer_id < b.peer_id)
	return result


func get_peer_ids() -> Array[int]:
	var result: Array[int] = []
	for identity: PlayerIdentity in get_all():
		result.append(identity.peer_id)
	return result


func count() -> int:
	return _by_peer.size()


func clear() -> void:
	_by_peer.clear()
	_by_network_id.clear()
