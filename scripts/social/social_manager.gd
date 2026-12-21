class_name SocialManager
extends Node

## Authoritative/synchronized MMORPG Social Manager handling Player Social Identity,
## Friends & Requests, Parties (max 5), Multi-Channel Chat, and Party Combat/Dungeon Hooks.

signal social_updated()
signal party_updated()
signal chat_message_received(msg: Dictionary)
signal social_feedback(message: String, is_error: bool)

const MAX_PARTY_SIZE := 5
const MAX_CHAT_LEN := 240
const INVITE_EXPIRE_SEC := 60.0
const LOCAL_CHAT_RANGE := 25.0
const CHAT_RATE_WINDOW := 5.0
const CHAT_RATE_LIMIT := 5

var _self_identity: Dictionary = {} # character_id, name, class_id, level, region, online, hp, max_hp, sp, max_sp, pos
var _players_by_id: Dictionary = {} # char_id -> identity dict
var _friends: Dictionary = {} # char_id -> Array[int] (friend_char_ids)
var _friend_requests: Array[Dictionary] = [] # {id, sender_id, target_id, status}
var _blocks: Dictionary = {} # blocker_id -> Array[int]
var _parties: Dictionary = {} # party_id -> {party_id, leader_id, members: Array[int]}
var _char_to_party: Dictionary = {} # char_id -> party_id
var _char_to_guild: Dictionary = {} # char_id -> guild_id
var _guild_name: String = ""
var _guild_role: String = ""
var _guild_members: Array[Dictionary] = []
var _guild_invites: Array[Dictionary] = []
var _party_invites: Array[Dictionary] = [] # {invite_id, party_id, inviter_id, target_id, status, expires_at}
var _chat_history: Array[Dictionary] = []
var _seen_msg_ids: Dictionary = {}
var _chat_timestamps: Dictionary = {} # char_id -> Array[float]
var _last_whisper_sender: String = ""
var _reports: Array[Dictionary] = []
var _seq: int = 1
var _server_chat_cursor: int = 0
var _server_poll_elapsed: float = 0.0
var _server_snapshot_in_flight: bool = false


func setup(char_data: Dictionary) -> void:
	var cid := int(char_data.get("id", 1))
	_self_identity = {
		"character_id": cid,
		"name": str(char_data.get("name", "Adventurer")),
		"class_id": str(char_data.get("class_id", "warrior")).to_lower(),
		"level": maxi(int(char_data.get("level", 1)), 1),
		"region": str(char_data.get("current_region", "Asteria")),
		"online": true,
		"hp": 100,
		"max_hp": 100,
		"sp": 40,
		"max_sp": 40,
		"pos": Vector3.ZERO,
	}
	register_player(_self_identity)
	_load_server_snapshot()
	emit_system_message("Welcome to Chronicles of Etheria, %s." % str(_self_identity["name"]))
	social_updated.emit()


func _server_post(action: String, payload: Dictionary, on_success: Callable = Callable()) -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or str(gw.get("session_token")).is_empty():
		return
	var body := payload.duplicate(true)
	body["character_id"] = get_self_id()
	gw.api_request(HTTPClient.METHOD_POST, "/api/social?action=%s" % action.uri_encode(), body,
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				social_feedback.emit(str(data.get("error", "Social action failed.")), true)
				return
			_load_server_snapshot()
			if on_success.is_valid():
				on_success.call(data)
	)


func _has_authenticated_social_backend() -> bool:
	var gw := get_node_or_null("/root/AuthGateway")
	return gw != null and gw.has_method("api_request") and not str(gw.get("session_token")).is_empty()


func _load_server_snapshot() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or str(gw.get("session_token")).is_empty():
		return
	if _server_snapshot_in_flight:
		return
	_server_snapshot_in_flight = true
	gw.api_request(HTTPClient.METHOD_GET, "/api/social?character_id=%d&since_message_id=%d" % [get_self_id(), _server_chat_cursor], {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			_server_snapshot_in_flight = false
			if not ok:
				return
			_friends[get_self_id()] = []
			_friend_requests = _friend_requests.filter(func(req: Dictionary) -> bool: return int(req.get("target_id", 0)) != get_self_id())
			for entry in data.get("friends", []):
				if not entry is Dictionary:
					continue
				var ident: Dictionary = entry.duplicate(true)
				var cid := int(ident.get("character_id", 0))
				if cid <= 0:
					continue
				_players_by_id[cid] = ident
				(_friends[get_self_id()] as Array).append(cid)
			for req in data.get("incoming_friend_requests", []):
				if req is Dictionary:
					var request: Dictionary = req.duplicate(true)
					_friend_requests.append(request)
					var sender_id := int(request.get("sender_id", 0))
					if sender_id > 0:
						_players_by_id[sender_id] = {
							"character_id": sender_id,
							"name": str(request.get("name", "Adventurer")),
							"class_id": str(request.get("class_id", "warrior")),
							"level": int(request.get("level", 1)),
							"online": bool(request.get("online", false)),
						}
			_party_invites.clear()
			for invite in data.get("incoming_party_invites", []):
				if invite is Dictionary:
					var inv: Dictionary = invite.duplicate(true)
					_party_invites.append(inv)
					var inviter_id := int(inv.get("inviter_id", 0))
					if inviter_id > 0:
						_players_by_id[inviter_id] = {
							"character_id": inviter_id,
							"name": str(inv.get("inviter_name", "Adventurer")),
							"online": bool(inv.get("online", false)),
						}
			_parties.clear()
			_char_to_party.clear()
			_char_to_guild.clear()
			_guild_members.clear()
			_guild_invites.clear()
			var guild_id := str(data.get("guild_id", ""))
			_guild_name = str(data.get("guild_name", ""))
			_guild_role = str(data.get("guild_role", ""))
			if not guild_id.is_empty():
				_char_to_guild[get_self_id()] = guild_id
			for member in data.get("guild_members", []):
				if member is Dictionary:
					var ident: Dictionary = member.duplicate(true)
					var cid := int(ident.get("character_id", 0))
					if cid > 0:
						_players_by_id[cid] = ident
						_guild_members.append(ident)
			for invite in data.get("incoming_guild_invites", []):
				if invite is Dictionary:
					var entry: Dictionary = invite.duplicate(true)
					_guild_invites.append(entry)
					var inviter_id := int(entry.get("inviter_id", 0))
					if inviter_id > 0:
						_players_by_id[inviter_id] = {
							"character_id": inviter_id,
							"name": str(entry.get("inviter_name", "Adventurer")),
						"online": bool(entry.get("online", false)),
						}
			var party_id := str(data.get("party_id", ""))
			if not party_id.is_empty():
				var members: Array[int] = []
				for entry in data.get("party_members", []):
					if entry is Dictionary:
						var ident: Dictionary = entry.duplicate(true)
						var cid := int(ident.get("character_id", 0))
						if cid > 0:
							_players_by_id[cid] = ident
							members.append(cid)
							_char_to_party[cid] = party_id
				_parties[party_id] = {"party_id": party_id, "leader_id": int(data.get("leader_id", 0)), "members": members}
			for message in data.get("messages", []):
				if message is Dictionary:
					var msg: Dictionary = message.duplicate(true)
					_server_chat_cursor = maxi(_server_chat_cursor, int(msg.get("message_id", 0)))
					deliver_chat_message(msg)
			party_updated.emit()
			social_updated.emit()
	)


func _process(delta: float) -> void:
	_server_poll_elapsed += delta
	if _server_poll_elapsed >= 2.0:
		_server_poll_elapsed = 0.0
		_load_server_snapshot()
	var now := Time.get_unix_time_from_system()
	var changed := false
	for inv in _party_invites:
		if str(inv["status"]) == "pending" and now > float(inv["expires_at"]):
			inv["status"] = "expired"
			changed = true
	if changed:
		party_updated.emit()
		social_updated.emit()


func get_self_id() -> int:
	return int(_self_identity.get("character_id", 0))


func get_self_identity() -> Dictionary:
	return _self_identity.duplicate()


func update_self_vitals(hp: int, max_hp: int, sp: int, max_sp: int, pos: Vector3) -> void:
	_self_identity["hp"] = hp
	_self_identity["max_hp"] = max_hp
	_self_identity["sp"] = sp
	_self_identity["max_sp"] = max_sp
	_self_identity["pos"] = pos
	register_player(_self_identity)


func register_player(identity: Dictionary) -> void:
	var cid := int(identity.get("character_id", 0))
	if cid <= 0:
		return
	_players_by_id[cid] = identity.duplicate()


func unregister_player(char_id: int) -> void:
	if _players_by_id.has(char_id):
		_players_by_id[char_id]["online"] = false
	if _char_to_party.has(char_id):
		leave_party(char_id)
	social_updated.emit()


func get_player_identity(char_id: int) -> Dictionary:
	return _players_by_id.get(char_id, {}).duplicate()


func find_player_by_name(player_name: String) -> Dictionary:
	var norm := player_name.strip_edges().to_lower()
	for cid in _players_by_id.keys():
		var p: Dictionary = _players_by_id[cid]
		if str(p.get("name", "")).strip_edges().to_lower() == norm:
			return p.duplicate()
	return {}


func get_nearby_players(max_dist: float = 30.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var my_id := get_self_id()
	var my_pos: Vector3 = _self_identity.get("pos", Vector3.ZERO)
	for cid in _players_by_id.keys():
		if cid == my_id:
			continue
		var p: Dictionary = _players_by_id[cid]
		if not bool(p.get("online", false)):
			continue
		var ppos: Vector3 = p.get("pos", Vector3.ZERO)
		if my_pos.distance_to(ppos) <= max_dist:
			out.append(p.duplicate())
	return out


# ======================== FRIENDS ========================

func send_friend_request(target_name: String, sender_id: int = -1) -> Dictionary:
	var sid := get_self_id() if sender_id < 0 else sender_id
	var target := find_player_by_name(target_name)
	if target.is_empty():
		if sid == get_self_id():
			var gw := get_node_or_null("/root/AuthGateway")
			if gw != null and not str(gw.get("session_token")).is_empty():
				_server_post("friend_request", {"target_name": target_name.strip_edges()})
				return {"ok": true, "pending": true}
		return _fail("Player '%s' not found." % target_name)
	if sid == get_self_id():
		_server_post("friend_request", {"target_name": target_name.strip_edges()})
	var tid := int(target["character_id"])
	if tid == sid:
		return _fail("Cannot add yourself as a friend.")
	if (_blocks.get(tid, []) as Array).has(sid):
		return _fail("Player is not accepting friend requests.")
	if (_friends.get(sid, []) as Array).has(tid):
		return _fail("Already friends with %s." % str(target["name"]))

	for r in _friend_requests:
		if str(r["status"]) == "pending":
			var a := int(r["sender_id"])
			var b := int(r["target_id"])
			if (a == sid and b == tid) or (a == tid and b == sid):
				return _fail("A pending friend request already exists.")

	var req_id := _seq
	_seq += 1
	_friend_requests.append({"id": req_id, "sender_id": sid, "target_id": tid, "status": "pending"})
	social_feedback.emit("Friend request sent to %s." % str(target["name"]), false)
	social_updated.emit()
	return {"ok": true, "request_id": req_id}


func respond_friend_request(req_id: int, accept: bool, actor_id: int = -1) -> Dictionary:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		_server_post("friend_accept" if accept else "friend_decline", {"request_id": req_id})
	for r in _friend_requests:
		if int(r["id"]) == req_id and int(r["target_id"]) == aid and str(r["status"]) == "pending":
			r["status"] = "accepted" if accept else "declined"
			if accept:
				var sid := int(r["sender_id"])
				_add_friendship_pair(aid, sid)
				social_feedback.emit("Friend request accepted!", false)
			else:
				social_feedback.emit("Friend request declined.", false)
			social_updated.emit()
			return {"ok": true, "status": r["status"]}
	return _fail("Pending friend request not found.")


func cancel_friend_request(req_id: int, actor_id: int = -1) -> Dictionary:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		_server_post("friend_cancel", {"request_id": req_id})
	for r in _friend_requests:
		if int(r["id"]) == req_id and int(r["sender_id"]) == aid and str(r["status"]) == "pending":
			r["status"] = "cancelled"
			social_updated.emit()
			return {"ok": true}
	return _fail("Outgoing friend request not found.")


func remove_friend(friend_id: int, actor_id: int = -1) -> void:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		_server_post("friend_remove", {"target_character_id": friend_id})
	if _friends.has(aid):
		(_friends[aid] as Array).erase(friend_id)
	if _friends.has(friend_id):
		(_friends[friend_id] as Array).erase(aid)
	social_updated.emit()


func block_player(target_id: int, actor_id: int = -1) -> void:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if target_id == aid or target_id <= 0:
		return
	if aid == get_self_id():
		_server_post("block_player", {"target_character_id": target_id})
	var arr: Array = _blocks.get(aid, [])
	if not arr.has(target_id):
		arr.append(target_id)
		_blocks[aid] = arr
	remove_friend(target_id, aid)


func get_friends_list(actor_id: int = -1) -> Array[Dictionary]:
	var aid := get_self_id() if actor_id < 0 else actor_id
	var out: Array[Dictionary] = []
	for fid in (_friends.get(aid, []) as Array):
		var p := get_player_identity(int(fid))
		if not p.is_empty():
			out.append(p)
	return out


func get_incoming_friend_requests(actor_id: int = -1) -> Array[Dictionary]:
	var aid := get_self_id() if actor_id < 0 else actor_id
	var out: Array[Dictionary] = []
	for r in _friend_requests:
		if int(r["target_id"]) == aid and str(r["status"]) == "pending":
			out.append(r.duplicate())
	return out


func get_incoming_party_invites(actor_id: int = -1) -> Array[Dictionary]:
	var aid := get_self_id() if actor_id < 0 else actor_id
	var out: Array[Dictionary] = []
	for invite in _party_invites:
		if int(invite.get("target_id", 0)) == aid and str(invite.get("status", "")) == "pending":
			out.append(invite.duplicate(true))
	return out


func _add_friendship_pair(a: int, b: int) -> void:
	var fa: Array = _friends.get(a, [])
	if not fa.has(b):
		fa.append(b)
	_friends[a] = fa
	var fb: Array = _friends.get(b, [])
	if not fb.has(a):
		fb.append(a)
	_friends[b] = fb


# ======================== PARTY ========================

func create_party(leader_id: int = -1) -> Dictionary:
	var lid := get_self_id() if leader_id < 0 else leader_id
	if lid == get_self_id():
		_server_post("party_create", {})
	if _char_to_party.has(lid):
		return _fail("Already in a party.")
	var pid := "pty_%d_%d" % [lid, _seq]
	_seq += 1
	_parties[pid] = {"party_id": pid, "leader_id": lid, "members": [lid]}
	_char_to_party[lid] = pid
	emit_system_message("Party formed.")
	party_updated.emit()
	social_updated.emit()
	return {"ok": true, "party_id": pid}


func invite_to_party(target_id: int, inviter_id: int = -1) -> Dictionary:
	var iid := get_self_id() if inviter_id < 0 else inviter_id
	if iid == get_self_id():
		_server_post("party_invite", {"target_character_id": target_id})
	if not _char_to_party.has(iid):
		return _fail("Create a party before inviting players.")
	var pid := str(_char_to_party[iid])
	var pty: Dictionary = _parties[pid]
	if int(pty["leader_id"]) != iid:
		return _fail("Only the party leader can invite players.")
	if (pty["members"] as Array).size() >= MAX_PARTY_SIZE:
		return _fail("Party is full (max %d)." % MAX_PARTY_SIZE)
	if _char_to_party.has(target_id):
		return _fail("Player is already in a party.")

	var inv_id := "pinv_%d" % _seq
	_seq += 1
	_party_invites.append({
		"invite_id": inv_id, "party_id": pid, "inviter_id": iid, "target_id": target_id,
		"status": "pending", "expires_at": Time.get_unix_time_from_system() + INVITE_EXPIRE_SEC,
	})
	social_feedback.emit("Party invitation sent.", false)
	party_updated.emit()
	social_updated.emit()
	return {"ok": true, "invite_id": inv_id}


func accept_party_invite(invite_id: String, actor_id: int = -1) -> Dictionary:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		if _has_authenticated_social_backend():
			_server_post("party_accept", {"invite_id": invite_id})
			return {"ok": true, "pending": true}
	if _char_to_party.has(aid):
		return _fail("Leave your current party first.")
	for inv in _party_invites:
		if str(inv["invite_id"]) == invite_id and int(inv["target_id"]) == aid and str(inv["status"]) == "pending":
			if Time.get_unix_time_from_system() > float(inv["expires_at"]):
				inv["status"] = "expired"
				return _fail("Party invitation expired.")
			var pid := str(inv["party_id"])
			if not _parties.has(pid):
				return _fail("Party no longer exists.")
			var pty: Dictionary = _parties[pid]
			if (pty["members"] as Array).size() >= MAX_PARTY_SIZE:
				return _fail("Party is full.")
			inv["status"] = "accepted"
			(pty["members"] as Array).append(aid)
			_char_to_party[aid] = pid
			emit_system_message("%s joined the party." % str(get_player_identity(aid).get("name", "Adventurer")))
			party_updated.emit()
			social_updated.emit()
			return {"ok": true, "party_id": pid}
	return _fail("Party invitation not found.")


func decline_party_invite(invite_id: String, actor_id: int = -1) -> void:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		if _has_authenticated_social_backend():
			_server_post("party_decline", {"invite_id": invite_id})
			return
	for inv in _party_invites:
		if str(inv["invite_id"]) == invite_id and int(inv["target_id"]) == aid and str(inv["status"]) == "pending":
			inv["status"] = "declined"
	party_updated.emit()
	social_updated.emit()


func kick_member(target_id: int, leader_id: int = -1) -> Dictionary:
	var lid := get_self_id() if leader_id < 0 else leader_id
	if lid == get_self_id():
		_server_post("party_kick", {"target_character_id": target_id})
	if not _char_to_party.has(lid):
		return _fail("Not in a party.")
	var pid := str(_char_to_party[lid])
	var pty: Dictionary = _parties[pid]
	if int(pty["leader_id"]) != lid or target_id == lid:
		return _fail("Cannot remove member.")
	if not (pty["members"] as Array).has(target_id):
		return _fail("Member not in party.")
	(pty["members"] as Array).erase(target_id)
	_char_to_party.erase(target_id)
	party_updated.emit()
	social_updated.emit()
	return {"ok": true}


func leave_party(actor_id: int = -1) -> Dictionary:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if aid == get_self_id():
		_server_post("party_leave", {})
	if not _char_to_party.has(aid):
		return _fail("Not in a party.")
	var pid := str(_char_to_party[aid])
	_char_to_party.erase(aid)
	if _parties.has(pid):
		var pty: Dictionary = _parties[pid]
		var mems: Array = pty["members"]
		mems.erase(aid)
		if mems.is_empty():
			_parties.erase(pid)
		elif int(pty["leader_id"]) == aid:
			pty["leader_id"] = int(mems[0])
	party_updated.emit()
	social_updated.emit()
	return {"ok": true}


func transfer_leader(new_leader_id: int, leader_id: int = -1) -> Dictionary:
	var lid := get_self_id() if leader_id < 0 else leader_id
	if lid == get_self_id():
		_server_post("party_transfer_leader", {"target_character_id": new_leader_id})
	if not _char_to_party.has(lid):
		return _fail("Not in a party.")
	var pid := str(_char_to_party[lid])
	var pty: Dictionary = _parties[pid]
	if int(pty["leader_id"]) != lid or not (pty["members"] as Array).has(new_leader_id):
		return _fail("Cannot transfer leadership.")
	pty["leader_id"] = new_leader_id
	party_updated.emit()
	social_updated.emit()
	return {"ok": true}


func disband_party(leader_id: int = -1) -> Dictionary:
	var lid := get_self_id() if leader_id < 0 else leader_id
	if lid == get_self_id():
		_server_post("party_disband", {})
	if not _char_to_party.has(lid):
		return _fail("Not in a party.")
	var pid := str(_char_to_party[lid])
	var pty: Dictionary = _parties[pid]
	if int(pty["leader_id"]) != lid:
		return _fail("Only leader can disband.")
	for m in (pty["members"] as Array):
		_char_to_party.erase(int(m))
	_parties.erase(pid)
	party_updated.emit()
	social_updated.emit()
	return {"ok": true}


func get_party_for_character(actor_id: int = -1) -> Dictionary:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if not _char_to_party.has(aid):
		return {}
	return _parties.get(str(_char_to_party[aid]), {}).duplicate(true)


func get_party_dungeon_members(actor_id: int = -1) -> Array[int]:
	var pty := get_party_for_character(actor_id)
	var out: Array[int] = []
	for m in pty.get("members", []):
		out.append(int(m))
	return out


func distribute_party_reward(xp_total: int, gold_total: int, quest_mgr: QuestManager) -> Dictionary:
	var pty := get_party_for_character()
	var count := maxi((pty.get("members", []) as Array).size(), 1)
	var xp_share := maxi(int(round(float(xp_total) / float(count))), 1)
	var gold_share := maxi(int(round(float(gold_total) / float(count))), 0)
	if quest_mgr != null:
		quest_mgr.grant_rewards(xp_share, gold_share)
	return {"xp_share": xp_share, "gold_share": gold_share, "party_size": count}


# ======================== CHAT ========================

func send_chat(channel: String, raw_content: String, target_name: String = "", sender_id: int = -1) -> Dictionary:
	var sid := get_self_id() if sender_id < 0 else sender_id
	var ch := channel.to_lower().strip_edges()
	if not ch in ["local", "global", "party", "guild", "whisper"]:
		return _fail("Invalid chat channel.")
	var text := raw_content.strip_edges()
	if text.is_empty():
		return _fail("Message cannot be empty.")
	if text.length() > MAX_CHAT_LEN:
		text = text.substr(0, MAX_CHAT_LEN)
	if sid == get_self_id() and _has_authenticated_social_backend():
		var sender := get_player_identity(sid)
		var pending_msg := {
			"channel": ch,
			"sender_id": sid,
			"sender_name": str(sender.get("name", "Adventurer")),
			"target_id": int(find_player_by_name(target_name).get("character_id", 0)),
			"party_id": str(_char_to_party.get(sid, "")),
			"content": text,
			"timestamp": Time.get_time_string_from_system().substr(0, 5),
		}
		_server_post("chat_send", {"channel": ch, "content": text, "target_name": target_name.strip_edges()},
			func(data: Dictionary) -> void:
				pending_msg["msg_id"] = "srv_%d" % int(data.get("message_id", 0))
				pending_msg["content"] = str(data.get("content", text))
				deliver_chat_message(pending_msg)
		)
		return {"ok": true, "pending": true}

	# Rate limiting
	var now := Time.get_unix_time_from_system()
	var hist: Array = _chat_timestamps.get(sid, [])
	var kept: Array = []
	for ts in hist:
		if now - float(ts) <= CHAT_RATE_WINDOW:
			kept.append(ts)
	if kept.size() >= CHAT_RATE_LIMIT:
		_chat_timestamps[sid] = kept
		return _fail("Chat rate limit exceeded. Please wait.")
	kept.append(now)
	_chat_timestamps[sid] = kept

	var party_id := ""
	if ch == "party":
		var pty := get_party_for_character(sid)
		if pty.is_empty():
			return _fail("You must be in a party to use Party chat.")
		party_id = str(pty["party_id"])
	elif ch == "guild":
		var gid := get_guild_id(sid)
		if gid.is_empty():
			return _fail("You must be in a guild to use Guild chat.")
		party_id = gid

	var target_id := 0
	if ch == "whisper":
		var t := find_player_by_name(target_name)
		if t.is_empty():
			return _fail("Whisper target '%s' is offline or not found." % target_name)
		if not bool(t.get("online", true)):
			return _fail("Whisper target '%s' is offline." % target_name)
		target_id = int(t["character_id"])
		_last_whisper_sender = str(t["name"])

	var sender := get_player_identity(sid)
	var msg_id := "msg_%d_%d" % [sid, _seq]
	_seq += 1
	var msg := {
		"msg_id": msg_id,
		"channel": ch,
		"sender_id": sid,
		"sender_name": str(sender.get("name", "Adventurer")),
		"target_id": target_id,
		"party_id": party_id,
		"content": text,
		"timestamp": Time.get_time_string_from_system().substr(0, 5),
	}
	deliver_chat_message(msg)

	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("broadcast_chat_message"):
		nm.broadcast_chat_message(ch, sid, str(msg["sender_name"]), target_id, party_id, text, msg_id)
	return {"ok": true, "message": msg}


func announce_world_boss_kill(killer_name: String, boss_name: String, boss_level: int = 1, zone_name: String = "") -> Dictionary:
	var kname := killer_name.strip_edges()
	if kname.is_empty():
		kname = "An Adventurer"
	var bname := boss_name.strip_edges()
	if bname.is_empty():
		bname = "World Boss"
	var loc_suffix := (" in %s" % zone_name.strip_edges()) if not zone_name.strip_edges().is_empty() else ""
	var text := "[BOSS SLAIN] %s defeated Lv.%d %s%s!" % [kname, maxi(boss_level, 1), bname, loc_suffix]
	var msg_id := "bosskill_%d_%d" % [Time.get_ticks_msec(), _seq]
	_seq += 1
	var msg := {
		"msg_id": msg_id,
		"channel": "global",
		"sender_id": 0,
		"sender_name": "WORLD",
		"target_id": 0,
		"party_id": "",
		"content": text,
		"timestamp": Time.get_time_string_from_system().substr(0, 5),
	}
	deliver_chat_message(msg)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("broadcast_chat_message"):
		nm.broadcast_chat_message("global", 0, "WORLD", 0, "", text, msg_id)
	return {"ok": true, "message": msg}


func set_guild_id(guild_id: String, actor_id: int = -1) -> void:
	var aid := get_self_id() if actor_id < 0 else actor_id
	if guild_id.strip_edges().is_empty():
		_char_to_guild.erase(aid)
	else:
		_char_to_guild[aid] = guild_id.strip_edges()


func get_guild_id(actor_id: int = -1) -> String:
	var aid := get_self_id() if actor_id < 0 else actor_id
	return str(_char_to_guild.get(aid, ""))


func get_guild_name() -> String:
	return _guild_name


func get_guild_role() -> String:
	return _guild_role


func get_guild_members() -> Array[Dictionary]:
	return _guild_members.duplicate(true)


func get_incoming_guild_invites() -> Array[Dictionary]:
	return _guild_invites.duplicate(true)


func create_guild(guild_name: String, emblem: String = "dawn_crest") -> Dictionary:
	var name := guild_name.strip_edges()
	if name.length() < 3 or name.length() > 36:
		return _fail("Guild name must be 3 to 36 characters.")
	if not _has_authenticated_social_backend():
		return _fail("Sign in to create a server guild.")
	var gw := get_node_or_null("/root/AuthGateway")
	gw.api_request(HTTPClient.METHOD_POST, "/api/competitive/guild/create", {
		"character_id": get_self_id(),
		"guild_name": name,
		"emblem": emblem,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			social_feedback.emit(str(data.get("error", "Guild creation failed.")), true)
			return
		_guild_name = str(data.get("name", name))
		_char_to_guild[get_self_id()] = "guild_%d" % int(data.get("guild_id", 0))
		social_feedback.emit("Guild %s created." % _guild_name, false)
		_load_server_snapshot()
	)
	return {"ok": true, "pending": true}


func invite_to_guild(target_name: String) -> Dictionary:
	if get_guild_id().is_empty():
		return _fail("Join a guild before inviting a player.")
	if get_guild_role() not in ["leader", "officer"]:
		return _fail("Only guild leaders and officers can invite players.")
	if not _has_authenticated_social_backend():
		return _fail("Sign in to invite a player to your guild.")
	var gw := get_node_or_null("/root/AuthGateway")
	gw.api_request(HTTPClient.METHOD_POST, "/api/competitive/guild/invite", {
		"character_id": get_self_id(),
		"target_name": target_name.strip_edges(),
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			social_feedback.emit(str(data.get("error", "Guild invitation failed.")), true)
			return
		social_feedback.emit("Guild invitation sent.", false)
		_load_server_snapshot()
	)
	return {"ok": true, "pending": true}


func respond_guild_invite(invite_id: int, accept: bool) -> Dictionary:
	if invite_id <= 0 or not _has_authenticated_social_backend():
		return _fail("Could not respond to this guild invitation.")
	var gw := get_node_or_null("/root/AuthGateway")
	gw.api_request(HTTPClient.METHOD_POST, "/api/competitive/guild/respond", {
		"character_id": get_self_id(),
		"invite_id": invite_id,
		"accept": accept,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			social_feedback.emit(str(data.get("error", "Guild invitation response failed.")), true)
			return
		social_feedback.emit("Guild invitation accepted." if accept else "Guild invitation declined.", false)
		_load_server_snapshot()
	)
	return {"ok": true, "pending": true}


func leave_guild() -> Dictionary:
	if get_guild_id().is_empty():
		return _fail("You are not in a guild.")
	if not _has_authenticated_social_backend():
		return _fail("Sign in to leave your guild.")
	var gw := get_node_or_null("/root/AuthGateway")
	gw.api_request(HTTPClient.METHOD_POST, "/api/competitive/guild/leave", {"character_id": get_self_id()},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				social_feedback.emit(str(data.get("error", "Could not leave guild.")), true)
				return
			social_feedback.emit("Guild disbanded." if bool(data.get("guild_disbanded", false)) else "You left the guild.", false)
			_load_server_snapshot()
	)
	return {"ok": true, "pending": true}


func transfer_guild_leadership(target_character_id: int) -> Dictionary:
	if get_guild_role() != "leader" or target_character_id <= 0:
		return _fail("Only the guild leader can transfer leadership.")
	if not _has_authenticated_social_backend():
		return _fail("Sign in to transfer guild leadership.")
	var gw := get_node_or_null("/root/AuthGateway")
	gw.api_request(HTTPClient.METHOD_POST, "/api/competitive/guild/transfer", {
		"character_id": get_self_id(),
		"target_character_id": target_character_id,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			social_feedback.emit(str(data.get("error", "Could not transfer guild leadership.")), true)
			return
		social_feedback.emit("Guild leadership transferred.", false)
		_load_server_snapshot()
	)
	return {"ok": true, "pending": true}


func get_last_whisper_sender() -> String:
	return _last_whisper_sender


func report_player(target_name: String, reason: String) -> Dictionary:
	var t := find_player_by_name(target_name)
	var row := {"target": target_name, "target_id": int(t.get("character_id", 0)), "reason": reason.strip_edges(), "ts": Time.get_unix_time_from_system()}
	_reports.append(row)
	social_feedback.emit("Reported %s for review." % target_name, false)
	return {"ok": true, "report": row}


func deliver_chat_message(msg: Dictionary) -> bool:
	var mid := str(msg.get("msg_id", ""))
	if not mid.is_empty() and _seen_msg_ids.has(mid):
		return false
	if not mid.is_empty():
		_seen_msg_ids[mid] = true

	var ch := str(msg.get("channel", "global"))
	var my_id := get_self_id()
	if ch == "party":
		var my_pty := str(_char_to_party.get(my_id, ""))
		if my_pty.is_empty() or my_pty != str(msg.get("party_id", "")):
			return false
	elif ch == "guild":
		var my_g := get_guild_id(my_id)
		if my_g.is_empty() or my_g != str(msg.get("party_id", "")):
			return false
	elif ch == "whisper":
		var tid := int(msg.get("target_id", 0))
		var sid := int(msg.get("sender_id", 0))
		if my_id != tid and my_id != sid:
			return false
		if my_id == tid:
			_last_whisper_sender = str(msg.get("sender_name", ""))
	elif ch == "local":
		var sid := int(msg.get("sender_id", 0))
		if sid != my_id:
			var sp := get_player_identity(sid)
			var my_pos: Vector3 = _self_identity.get("pos", Vector3.ZERO)
			var s_pos: Vector3 = sp.get("pos", Vector3.ZERO)
			if my_pos.distance_to(s_pos) > LOCAL_CHAT_RANGE:
				return false

	_chat_history.append(msg)
	if _chat_history.size() > 100:
		_chat_history.pop_front()
	chat_message_received.emit(msg)
	return true


func emit_system_message(text: String) -> void:
	var msg := {
		"msg_id": "sys_%d" % _seq,
		"channel": "system",
		"sender_id": 0,
		"sender_name": "SYSTEM",
		"target_id": 0,
		"party_id": "",
		"content": text,
		"timestamp": Time.get_time_string_from_system().substr(0, 5),
	}
	_seq += 1
	deliver_chat_message(msg)


func get_chat_history() -> Array[Dictionary]:
	return _chat_history.duplicate()


func _fail(msg: String) -> Dictionary:
	social_feedback.emit(msg, true)
	return {"ok": false, "message": msg}
