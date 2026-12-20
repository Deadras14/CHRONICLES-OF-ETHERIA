class_name PublicEventManager
extends Node
## Server-authoritative Open-World Public Event Manager.
## Supports registration, activation, late-joiner state sync, participant tracking,
## completion/failure, duplicate reward prevention, and cleanup.

signal event_started(snapshot: Dictionary)
signal event_updated(snapshot: Dictionary)
signal event_completed(snapshot: Dictionary, rewards: Array[String])
signal event_failed(snapshot: Dictionary, reason: String)

const EVENT_CATALOG := {
	"evt_void_corruption": {
		"event_id": "evt_void_corruption",
		"title": "Void Corruption",
		"description": "Purge Void-corrupted creatures and seal the rift near the Northern Bridge.",
		"location_name": "Northern Bridge Ridge",
		"pos": Vector3(-14.0, 0.0, -28.0),
		"objective_label": "Corrupted Targets Purged",
		"goal": 4,
		"duration": 180.0,
		"xp_reward": 450,
		"gold_reward": 140,
		"item_reward": "mat_enhance_stone",
	},
	"evt_protect_caravan": {
		"event_id": "evt_protect_caravan",
		"title": "Protect the Caravan",
		"description": "Defend Merchant Pip's supply caravan from frontier raiders.",
		"location_name": "East Frontier Road",
		"pos": Vector3(24.0, 0.0, -10.0),
		"objective_label": "Raiders Repelled",
		"goal": 3,
		"duration": 160.0,
		"xp_reward": 420,
		"gold_reward": 160,
		"item_reward": "potion_health_minor",
	},
	"evt_ancient_ruins": {
		"event_id": "evt_ancient_ruins",
		"title": "Ancient Ruins Discovery",
		"description": "Activate the dormant runes and defeat the ruin guardian.",
		"location_name": "Sunken Frontier Shrine",
		"pos": Vector3(-28.0, 0.0, -18.0),
		"objective_label": "Runes & Guardians Cleared",
		"goal": 3,
		"duration": 200.0,
		"xp_reward": 480,
		"gold_reward": 150,
		"item_reward": "mat_iron_ore",
	},
	"evt_monster_invasion": {
		"event_id": "evt_monster_invasion",
		"title": "Monster Invasion",
		"description": "Repel monster waves advancing toward Asteria's South Gate.",
		"location_name": "Asteria Outer Gate",
		"pos": Vector3(0.0, 0.0, 26.0),
		"objective_label": "Invasion Waves Cleared",
		"goal": 5,
		"duration": 180.0,
		"xp_reward": 520,
		"gold_reward": 180,
		"item_reward": "mat_protect_stone",
	},
}

var _active_event: Dictionary = {}
var _participants: Dictionary = {} # char_id -> contribution
var _claimed_runs: Dictionary = {} # "run_id:char_id" -> true
var _seq: int = 1


func _process(delta: float) -> void:
	if _active_event.is_empty() or str(_active_event.get("state", "")) != "active":
		return
	var rem := float(_active_event["time_remaining"]) - delta
	_active_event["time_remaining"] = maxf(rem, 0.0)
	if rem <= 0.0:
		fail_event("Event timer expired before objectives were completed.")


func activate_event(event_id: String) -> Dictionary:
	if not EVENT_CATALOG.has(event_id):
		return {"ok": false, "message": "Unknown event_id."}
	if not _active_event.is_empty() and str(_active_event.get("state", "")) == "active":
		return {"ok": false, "message": "An event is already active."}
	var def: Dictionary = EVENT_CATALOG[event_id]
	var run_id := "%s_run_%d" % [event_id, _seq]
	_seq += 1
	_participants.clear()
	_active_event = {
		"run_id": run_id,
		"event_id": event_id,
		"title": def["title"],
		"description": def["description"],
		"location_name": def["location_name"],
		"pos": def["pos"],
		"objective_label": def["objective_label"],
		"progress": 0,
		"goal": int(def["goal"]),
		"time_remaining": float(def["duration"]),
		"state": "active",
		"participants": [],
	}
	var snap := get_active_event_snapshot()
	event_started.emit(snap)
	return {"ok": true, "snapshot": snap}


func register_participant(char_id: int) -> void:
	if char_id <= 0 or _active_event.is_empty() or str(_active_event.get("state", "")) != "active":
		return
	if not _participants.has(char_id):
		_participants[char_id] = 0
		var plist: Array = _active_event["participants"]
		if not plist.has(char_id):
			plist.append(char_id)


func record_objective_progress(char_id: int, amount: int = 1) -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("state", "")) != "active":
		return {"ok": false, "message": "No active event."}
	if char_id <= 0 or amount <= 0:
		return {"ok": false, "message": "Invalid progress update."}
	register_participant(char_id)
	_participants[char_id] = int(_participants.get(char_id, 0)) + amount
	var cur := mini(int(_active_event["progress"]) + amount, int(_active_event["goal"]))
	_active_event["progress"] = cur
	var snap := get_active_event_snapshot()
	event_updated.emit(snap)

	if cur >= int(_active_event["goal"]):
		_complete_active_event()
	return {"ok": true, "snapshot": snap}


func _complete_active_event() -> void:
	_active_event["state"] = "completed"
	var def: Dictionary = EVENT_CATALOG.get(str(_active_event["event_id"]), {})
	var rewards: Array[String] = [
		"+%d XP" % int(def.get("xp_reward", 400)),
		"+%d Gold" % int(def.get("gold_reward", 120)),
	]
	var iid := str(def.get("item_reward", ""))
	if not iid.is_empty():
		var it := ItemCatalog.get_item(iid)
		if it != null:
			rewards.append(it.item_name)
	event_completed.emit(get_active_event_snapshot(), rewards)


func fail_event(reason: String) -> void:
	if _active_event.is_empty() or str(_active_event.get("state", "")) != "active":
		return
	_active_event["state"] = "failed"
	event_failed.emit(get_active_event_snapshot(), reason)


func claim_event_reward(char_id: int, inv: InventoryManager = null, quest_mgr: QuestManager = null) -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("state", "")) != "completed":
		return {"ok": false, "message": "Event not completed."}
	if int(_participants.get(char_id, 0)) <= 0:
		return {"ok": false, "message": "Character did not participate in this event."}
	var run_id := str(_active_event["run_id"])
	var dedup := "%s:%d" % [run_id, char_id]
	if _claimed_runs.has(dedup):
		return {"ok": false, "message": "Event reward already claimed."}
	_claimed_runs[dedup] = true

	var def: Dictionary = EVENT_CATALOG.get(str(_active_event["event_id"]), {})
	var xp := int(def.get("xp_reward", 400))
	var gold := int(def.get("gold_reward", 120))
	if quest_mgr != null:
		quest_mgr.grant_rewards(xp, gold)
	var iid := str(def.get("item_reward", ""))
	if inv != null and not iid.is_empty() and inv.can_add_item(iid, 1):
		inv.add_item(iid, 1)
	return {"ok": true, "xp": xp, "gold": gold, "item": iid, "run_id": run_id}


func handle_player_disconnect(char_id: int) -> void:
	# Preserve participant contribution so reconnect or other players are unaffected
	if _active_event.is_empty():
		return
	var plist: Array = _active_event.get("participants", [])
	plist.erase(char_id)


func cleanup_event() -> void:
	_active_event.clear()
	_participants.clear()


func get_active_event_snapshot() -> Dictionary:
	return _active_event.duplicate(true)
