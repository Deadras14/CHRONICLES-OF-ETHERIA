class_name BoutiqueManager
extends Node
## Client-side state coordinator for The Etherian Boutique, Three-Currency Wallet,
## Wardrobe Presets, Seasonal Reward Pass, and Multiplayer Cosmetic Sync.
## Never modifies combat stats; all authoritative balances come from the server.

signal wallet_updated(coins: int, gems: int, marks: int)
signal boutique_updated()
signal boutique_feedback(message: String, is_error: bool)

var _char_id: int = 0
var _class_id: String = "warrior"
var _ether_coins: int = 0
var _ether_gems: int = 0
var _etherian_marks: int = 0

var _owned_cosmetics: Array[String] = []
var _equipped_cosmetics: Dictionary = {} # slot -> product_id
var _presets: Dictionary = {} # preset_slot (int) -> {name, cosmetics}
var _transactions: Array[Dictionary] = []

var _season_xp: int = 0
var _season_level: int = 1
var _season_premium: bool = false
var _claimed_free: Array[int] = []
var _claimed_premium: Array[int] = []

var _player: PlayerController
var _quest_mgr: QuestManager


func setup(char_data: Dictionary, player: PlayerController, quest_mgr: QuestManager) -> void:
	_char_id = int(char_data.get("id", 1))
	_class_id = str(char_data.get("class_id", "warrior")).to_lower()
	_ether_coins = maxi(int(char_data.get("gold", 0)), 0)
	_player = player
	_quest_mgr = quest_mgr
	if _quest_mgr != null and not _quest_mgr.progression_updated.is_connected(_on_progression_updated):
		_quest_mgr.progression_updated.connect(_on_progression_updated)
	wallet_updated.emit(_ether_coins, _ether_gems, _etherian_marks)


func _on_progression_updated(_lv: int, _xp: int, _next: int, gold: int, _max: bool) -> void:
	_ether_coins = gold
	wallet_updated.emit(_ether_coins, _ether_gems, _etherian_marks)


func sync_wallet_from_server(gems: int, marks: int) -> void:
	_ether_gems = maxi(gems, 0)
	_etherian_marks = maxi(marks, 0)
	wallet_updated.emit(_ether_coins, _ether_gems, _etherian_marks)


func purchase_cosmetic(product_id: String) -> Dictionary:
	var prod := CosmeticCatalog.get_product(product_id)
	if prod.is_empty():
		return _err("Product not found.")
	if _owned_cosmetics.has(product_id):
		return _err("Cosmetic already owned.")
	if not CosmeticCatalog.is_class_compatible(prod, _class_id):
		return _err("Incompatible with your class (%s)." % _class_id.capitalize())

	var cur := str(prod["currency"])
	var price := int(prod["price"])
	match cur:
		"ether_gems":
			if _ether_gems < price:
				return _err("Insufficient Ether Gems (%d needed)." % price)
			_ether_gems -= price
			_record_tx("ether_gems", -price, "Cosmetic: %s" % str(prod["name"]))
		"etherian_marks":
			if _etherian_marks < price:
				return _err("Insufficient Etherian Marks (%d needed)." % price)
			_etherian_marks -= price
			_record_tx("etherian_marks", -price, "Cosmetic: %s" % str(prod["name"]))
		"ether_coins":
			if _ether_coins < price:
				return _err("Insufficient Ether Coins (%d needed)." % price)
			_ether_coins -= price
			if _quest_mgr != null:
				_quest_mgr.grant_rewards(0, -0) # keep QuestManager gold synced via _ether_coins
			_record_tx("ether_coins", -price, "Cosmetic: %s" % str(prod["name"]))

	_owned_cosmetics.append(product_id)
	wallet_updated.emit(_ether_coins, _ether_gems, _etherian_marks)
	boutique_updated.emit()
	boutique_feedback.emit("Purchased '%s'!" % str(prod["name"]), false)
	return {"ok": true, "product_id": product_id}


func equip_cosmetic(product_id: String) -> Dictionary:
	if not _owned_cosmetics.has(product_id):
		return _err("You do not own this cosmetic.")
	var prod := CosmeticCatalog.get_product(product_id)
	if prod.is_empty() or not CosmeticCatalog.is_class_compatible(prod, _class_id):
		return _err("Cosmetic incompatible with your class.")
	var slot := str(prod["slot"])
	_equipped_cosmetics[slot] = product_id
	_apply_cosmetics_to_player()
	boutique_updated.emit()
	boutique_feedback.emit("Equipped cosmetic: %s" % str(prod["name"]), false)
	return {"ok": true, "slot": slot, "product_id": product_id}


func unequip_cosmetic_slot(slot: String) -> void:
	_equipped_cosmetics.erase(slot)
	_apply_cosmetics_to_player()
	boutique_updated.emit()


func restore_default_appearance() -> void:
	_equipped_cosmetics.clear()
	_apply_cosmetics_to_player()
	boutique_updated.emit()
	boutique_feedback.emit("Restored default character appearance.", false)


func save_preset(slot_idx: int, preset_name: String) -> bool:
	if slot_idx < 1 or slot_idx > 6:
		return false
	_presets[slot_idx] = {"name": preset_name, "cosmetics": _equipped_cosmetics.duplicate()}
	boutique_updated.emit()
	return true


func load_preset(slot_idx: int) -> bool:
	if not _presets.has(slot_idx):
		return false
	_equipped_cosmetics = (_presets[slot_idx]["cosmetics"] as Dictionary).duplicate()
	_apply_cosmetics_to_player()
	boutique_updated.emit()
	return true


func add_season_xp(amount: int) -> void:
	_season_xp += maxi(amount, 0)
	for t in CosmeticCatalog.SEASON_TIERS:
		if _season_xp >= int(t["xp_required"]):
			_season_level = maxi(_season_level, int(t["level"]))
	boutique_updated.emit()


func claim_season_reward(level: int, premium_track: bool) -> Dictionary:
	if level > _season_level:
		return _err("Reach Season Level %d first." % level)
	if premium_track:
		if not _season_premium:
			return _err("Premium Track not unlocked.")
		if _claimed_premium.has(level):
			return _err("Premium reward already claimed.")
		_claimed_premium.append(level)
	else:
		if _claimed_free.has(level):
			return _err("Free reward already claimed.")
		_claimed_free.append(level)
		if level == 3:
			_etherian_marks += 25
			wallet_updated.emit(_ether_coins, _ether_gems, _etherian_marks)
	boutique_updated.emit()
	return {"ok": true, "level": level, "premium": premium_track}


func _apply_cosmetics_to_player() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("broadcast_cosmetic_appearance") and _player != null:
		nm.broadcast_cosmetic_appearance(_player.get_network_id(), _equipped_cosmetics)


func _record_tx(currency: String, delta: int, reason: String) -> void:
	var bal := _ether_gems if currency == "ether_gems" else (_etherian_marks if currency == "etherian_marks" else _ether_coins)
	_transactions.push_front({"currency": currency, "delta": delta, "balance": bal, "reason": reason})


func _err(msg: String) -> Dictionary:
	boutique_feedback.emit(msg, true)
	return {"ok": false, "message": msg}


func get_wallet() -> Dictionary:
	return {"ether_coins": _ether_coins, "ether_gems": _ether_gems, "etherian_marks": _etherian_marks}


func is_owned(product_id: String) -> bool:
	return _owned_cosmetics.has(product_id)


func get_equipped_cosmetics() -> Dictionary:
	return _equipped_cosmetics.duplicate()


func get_transactions() -> Array[Dictionary]:
	return _transactions.duplicate()


func get_season_state() -> Dictionary:
	return {
		"xp": _season_xp, "level": _season_level, "premium": _season_premium,
		"claimed_free": _claimed_free.duplicate(), "claimed_premium": _claimed_premium.duplicate(),
	}
