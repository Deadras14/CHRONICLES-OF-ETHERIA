class_name InventoryManager
extends Node

## Manages character inventory (24 slots), stacking, sorting, equipment slots (10),
## class/level validation, consumable usage, and PlayerController stat/appearance sync.

signal inventory_changed()
signal equipment_changed()
signal stats_updated(stats: Dictionary)
signal inventory_feedback(message: String, is_error: bool)
signal legendary_acquired(item: ItemData, enhancement_level: int)
signal enhancement_finished(succeeded: bool, item_id: String, new_level: int, message: String)

const DEFAULT_CAPACITY := 24
const CONSUMABLE_COOLDOWN := 1.0

var capacity: int = DEFAULT_CAPACITY
var _class_id: String = "warrior"
var _allocated_primary_stats: Dictionary = {}
var _level: int = 1
var _slots: Array = [] # Array of null or {item_id: String, quantity: int, instance_id: String, enhancement_level: int}
var _equipped: Dictionary = {} # slot_name -> {item_id: String, instance_id: String, enhancement_level: int}
var _player: PlayerController
var _consumable_cd: float = 0.0
var _enhance_in_flight: bool = false
var _next_instance_seq: int = 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("inventory_manager")
	_rng.randomize()


func setup(char_data: Dictionary, player: PlayerController = null) -> void:
	_player = player
	var role := str(char_data.get("account_role", char_data.get("role", "player"))).to_lower().strip_edges()
	capacity = 64 if role in ["gm", "game_master", "developer"] else DEFAULT_CAPACITY
	_class_id = str(char_data.get("class_id", "warrior")).to_lower()
	_level = clampi(int(char_data.get("level", 1)), 1, 100)
	_allocated_primary_stats.clear()
	for stat_key in ["str", "agi", "vit", "int", "dex", "luk"]:
		_allocated_primary_stats[stat_key] = maxi(0, int(char_data.get("stat_" + stat_key, 5)) - 5)
	_slots.resize(capacity)
	for i in capacity:
		_slots[i] = null
	_equipped.clear()

	# Load persisted inventory/equipment from character dict if present; otherwise starter kit
	var saved_inv: Variant = char_data.get("inventory_items", null)
	var saved_eq: Variant = char_data.get("equipped_items", null)
	if saved_inv is Array and not (saved_inv as Array).is_empty():
		for entry in (saved_inv as Array):
			if entry is Dictionary:
				var idx := int(entry.get("slot_index", -1))
				var iid := str(entry.get("item_id", ""))
				var qty := int(entry.get("quantity", 1))
				var inst_id := str(entry.get("instance_id", _alloc_instance_id()))
				var enh := clampi(int(entry.get("enhancement_level", 0)), 0, EnhancementRules.MAX_ENHANCEMENT)
				if idx >= 0 and idx < capacity and ItemCatalog.get_item(iid) != null and qty > 0:
					_slots[idx] = {"item_id": iid, "quantity": qty, "instance_id": inst_id, "enhancement_level": enh}
	else:
		_grant_starter_kit()

	if saved_eq is Dictionary:
		for sname in (saved_eq as Dictionary).keys():
			var val: Variant = saved_eq[sname]
			var iid := str(val.get("item_id", "")) if val is Dictionary else str(val)
			var inst_id := str(val.get("instance_id", _alloc_instance_id())) if val is Dictionary else _alloc_instance_id()
			var enh := clampi(int(val.get("enhancement_level", 0)) if val is Dictionary else 0, 0, EnhancementRules.MAX_ENHANCEMENT)
			if ItemCatalog.get_item(iid) != null:
				_equipped[str(sname)] = {"item_id": iid, "instance_id": inst_id, "enhancement_level": enh}

	_sync_player_stats_and_visuals(true)
	inventory_changed.emit()
	equipment_changed.emit()


func _process(delta: float) -> void:
	if _consumable_cd > 0.0:
		_consumable_cd = maxf(_consumable_cd - delta, 0.0)


func set_level(new_level: int) -> void:
	_level = clampi(new_level, 1, 100)
	_sync_player_stats_and_visuals()


func get_slot(idx: int) -> Dictionary:
	if idx < 0 or idx >= capacity or _slots[idx] == null:
		return {}
	return _slots[idx] as Dictionary


func get_equipped() -> Dictionary:
	return _equipped.duplicate()


func get_used_slot_count() -> int:
	var c := 0
	for s in _slots:
		if s != null:
			c += 1
	return c


func can_add_item(item_id: String, quantity: int = 1) -> bool:
	var item := ItemCatalog.get_item(item_id)
	if item == null or quantity <= 0:
		return false
	var rem := quantity
	if item.max_stack > 1:
		for s in _slots:
			if s != null and str(s["item_id"]) == item_id:
				var space := item.max_stack - int(s["quantity"])
				if space > 0:
					rem -= space
					if rem <= 0:
						return true
	for s in _slots:
		if s == null:
			rem -= item.max_stack
			if rem <= 0:
				return true
	return false


func add_item(item_id: String, quantity: int = 1) -> bool:
	var item := ItemCatalog.get_item(item_id)
	if item == null or quantity <= 0 or not can_add_item(item_id, quantity):
		if item != null and not can_add_item(item_id, quantity):
			inventory_feedback.emit("Inventory is full! Could not receive %s." % item.item_name, true)
		return false

	var rem := quantity
	if item.max_stack > 1:
		for i in capacity:
			if _slots[i] != null and str(_slots[i]["item_id"]) == item_id:
				var cur := int(_slots[i]["quantity"])
				var add := mini(rem, item.max_stack - cur)
				if add > 0:
					_slots[i]["quantity"] = cur + add
					rem -= add
				if rem <= 0:
					break
	while rem > 0:
		var free_idx := _find_first_free_slot()
		if free_idx < 0:
			break
		var put := mini(rem, item.max_stack)
		_slots[free_idx] = {
			"item_id": item_id,
			"quantity": put,
			"instance_id": _alloc_instance_id(),
			"enhancement_level": 0,
		}
		rem -= put

	_persist_to_gateway()
	inventory_changed.emit()
	if item.rarity == "legendary":
		legendary_acquired.emit(item, 0)
	return true


func get_item_count(item_id: String) -> int:
	var total := 0
	for s in _slots:
		if s != null and str(s["item_id"]) == item_id:
			total += int(s["quantity"])
	return total


func consume_item_by_id(item_id: String, needed: int) -> bool:
	if needed <= 0:
		return true
	if get_item_count(item_id) < needed:
		return false
	var rem := needed
	for i in capacity:
		if rem <= 0:
			break
		if _slots[i] != null and str(_slots[i]["item_id"]) == item_id:
			var q := int(_slots[i]["quantity"])
			var take := mini(rem, q)
			remove_item_at(i, take)
			rem -= take
	return rem == 0


func remove_item_at(slot_idx: int, quantity: int = 1) -> bool:
	if slot_idx < 0 or slot_idx >= capacity or _slots[slot_idx] == null or quantity <= 0:
		return false
	var cur := int(_slots[slot_idx]["quantity"])
	if cur < quantity:
		return false
	if cur == quantity:
		_slots[slot_idx] = null
	else:
		_slots[slot_idx]["quantity"] = cur - quantity
	_persist_to_gateway()
	inventory_changed.emit()
	return true


func sort_inventory() -> void:
	var non_empty: Array[Dictionary] = []
	for s in _slots:
		if s != null:
			non_empty.append(s as Dictionary)
	non_empty.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia := ItemCatalog.get_item(str(a["item_id"]))
		var ib := ItemCatalog.get_item(str(b["item_id"]))
		if ia == null or ib == null:
			return false
		if ia.category != ib.category:
			return ia.category < ib.category
		var ra := ItemCatalog.get_rarity_rank(ia.rarity)
		var rb := ItemCatalog.get_rarity_rank(ib.rarity)
		if ra != rb:
			return ra > rb
		return ia.item_name < ib.item_name
	)
	for i in capacity:
		if i < non_empty.size():
			_slots[i] = non_empty[i]
		else:
			_slots[i] = null
	_persist_to_gateway()
	inventory_changed.emit()


func equip_from_slot(slot_idx: int, preferred_slot: String = "") -> bool:
	var entry := get_slot(slot_idx)
	if entry.is_empty():
		return false
	var item := ItemCatalog.get_item(str(entry["item_id"]))
	if item == null or item.equip_slot.is_empty():
		inventory_feedback.emit("This item cannot be equipped.", true)
		return false
	if _level < item.min_level:
		inventory_feedback.emit("Requires Level %d to equip %s." % [item.min_level, item.item_name], true)
		return false
	if not item.allowed_classes.is_empty() and not item.allowed_classes.has(_class_id):
		inventory_feedback.emit("%s cannot equip %s." % [_class_id.capitalize(), item.item_name], true)
		return false

	var target_slot := item.equip_slot
	if (target_slot == "ring_1" or target_slot == "ring_2") and (preferred_slot == "ring_1" or preferred_slot == "ring_2"):
		target_slot = preferred_slot

	_server_sync("equip", {"slot_index": slot_idx, "equip_slot": target_slot})
	var prev_entry: Variant = _equipped.get(target_slot, null)
	_equipped[target_slot] = {
		"item_id": item.item_id,
		"instance_id": str(entry.get("instance_id", _alloc_instance_id())),
		"enhancement_level": int(entry.get("enhancement_level", 0)),
	}
	if prev_entry == null:
		_slots[slot_idx] = null
	else:
		_slots[slot_idx] = {
			"item_id": str(prev_entry["item_id"]),
			"quantity": 1,
			"instance_id": str(prev_entry.get("instance_id", _alloc_instance_id())),
			"enhancement_level": int(prev_entry.get("enhancement_level", 0)),
		}

	_sync_player_stats_and_visuals()
	_persist_to_gateway()
	inventory_changed.emit()
	equipment_changed.emit()
	var enh := int(_equipped[target_slot]["enhancement_level"])
	inventory_feedback.emit("Equipped %s%s." % [item.item_name, (" +%d" % enh) if enh > 0 else ""], false)
	return true


func unequip_slot(slot_name: String) -> bool:
	if not _equipped.has(slot_name):
		return false
	var eq_entry: Dictionary = _equipped[slot_name]
	var free_idx := _find_first_free_slot()
	if free_idx < 0:
		inventory_feedback.emit("Inventory is full! Cannot unequip.", true)
		return false
	_equipped.erase(slot_name)
	_server_sync("unequip", {"equip_slot": slot_name})
	_slots[free_idx] = {
		"item_id": str(eq_entry["item_id"]),
		"quantity": 1,
		"instance_id": str(eq_entry.get("instance_id", _alloc_instance_id())),
		"enhancement_level": int(eq_entry.get("enhancement_level", 0)),
	}
	_sync_player_stats_and_visuals()
	_persist_to_gateway()
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func enhance_item(
	slot_idx: int,
	equip_slot: String,
	use_protection: bool,
	use_lucky: bool,
	quest_mgr: QuestManager = null,
	forced_roll: int = -1
) -> Dictionary:
	var target_entry: Dictionary = {}
	var is_equipped := not equip_slot.is_empty()
	if is_equipped:
		if not _equipped.has(equip_slot):
			return {"ok": false, "message": "No item in equipment slot."}
		target_entry = _equipped[equip_slot]
	else:
		target_entry = get_slot(slot_idx)
		if target_entry.is_empty():
			return {"ok": false, "message": "Inventory slot is empty."}

	var item_id := str(target_entry.get("item_id", ""))
	var item := ItemCatalog.get_item(item_id)
	if item == null or item.equip_slot.is_empty():
		return {"ok": false, "message": "This item cannot be enhanced."}

	var cur_enh := int(target_entry.get("enhancement_level", 0))
	if cur_enh >= EnhancementRules.MAX_ENHANCEMENT:
		return {"ok": false, "message": "Already at maximum +10 enhancement."}

	var tier := EnhancementRules.get_next_tier(cur_enh)
	var stones_needed := int(tier["stones"])
	var gold_cost := int(tier["gold"])
	if get_item_count("mat_enhance_stone") < stones_needed:
		return {"ok": false, "message": "Need %d Enhancement Stone(s)." % stones_needed}
	if use_protection and get_item_count("mat_protect_stone") < 1:
		return {"ok": false, "message": "No Enhancement Protection Stone available."}
	if use_lucky and get_item_count("mat_lucky_charm") < 1:
		return {"ok": false, "message": "No Lucky Enhancement Charm available."}

	var gw := get_node_or_null("/root/AuthGateway")
	var cur_gold := quest_mgr.get_gold() if quest_mgr != null else (int(gw.selected_character.get("gold", 0)) if gw != null and gw.selected_character is Dictionary else 99999)
	if cur_gold < gold_cost:
		return {"ok": false, "message": "Need %d Gold (have %d)." % [gold_cost, cur_gold]}
	if gw != null and gw.has_method("api_request") and gw.get("selected_character") is Dictionary and not str(gw.get("session_token")).is_empty():
		if _enhance_in_flight:
			return {"ok": false, "message": "Enhancement request is still processing."}
		var char_data: Dictionary = gw.get("selected_character")
		var char_id := int(char_data.get("id", char_data.get("character_id", 0)))
		if char_id <= 0:
			return {"ok": false, "message": "No active character."}
		_enhance_in_flight = true
		gw.api_request(HTTPClient.METHOD_POST, "/api/inventory?action=enhance", {
			"character_id": char_id, "slot_index": slot_idx, "equip_slot": equip_slot,
			"use_protection": use_protection, "use_lucky": use_lucky,
		}, func(ok: bool, code: int, data: Dictionary) -> void:
			_enhance_in_flight = false
			if not ok:
				var message := str(data.get("error", "Enhancement failed (code %d)." % code))
				inventory_feedback.emit("Server: %s" % message, true)
				enhancement_finished.emit(false, item_id, cur_enh, message)
				return
			var new_level := int(data.get("enhancement_level", cur_enh))
			var succeeded := bool(data.get("succeeded", false))
			var message := "Enhancement Succeeded! %s is now +%d!" % [item.item_name, new_level] if succeeded else "Enhancement Failed! %s remained at +%d." % [item.item_name, new_level]
			if is_equipped:
				var eq: Dictionary = _equipped.get(equip_slot, {})
				if not eq.is_empty():
					eq["enhancement_level"] = new_level
					_equipped[equip_slot] = eq
			else:
				var bag: Dictionary = get_slot(slot_idx)
				if not bag.is_empty():
					bag["enhancement_level"] = new_level
					_slots[slot_idx] = bag
			var authoritative_gold := int(data.get("gold_remaining", cur_gold - gold_cost))
			char_data["gold"] = authoritative_gold
			gw.set("selected_character", char_data)
			if quest_mgr != null:
				quest_mgr.set_authoritative_gold(authoritative_gold)
			_sync_player_stats_and_visuals()
			reload_from_server()
			inventory_changed.emit()
			equipment_changed.emit()
			enhancement_finished.emit(succeeded, item_id, new_level, message)
			inventory_feedback.emit(message, not succeeded)
		)
		return {"ok": true, "pending": true, "message": "Enhancement request sent to server."}

	# Consume materials & gold
	consume_item_by_id("mat_enhance_stone", stones_needed)
	if use_protection:
		consume_item_by_id("mat_protect_stone", 1)
	if use_lucky:
		consume_item_by_id("mat_lucky_charm", 1)
	if quest_mgr != null:
		quest_mgr._gold = maxi(quest_mgr._gold - gold_cost, 0)
		quest_mgr._emit_progression()
	if gw != null and gw.selected_character is Dictionary:
		gw.selected_character["gold"] = maxi(cur_gold - gold_cost, 0)

	var chance := int(tier["success_pct"]) + (EnhancementRules.LUCKY_CHARM_BONUS_PCT if use_lucky else 0)
	chance = mini(chance, 100)
	var roll := forced_roll if forced_roll >= 0 else _rng.randi_range(0, 99)
	var succeeded := roll < chance
	var new_enh := cur_enh
	var msg := ""
	if succeeded:
		new_enh = cur_enh + 1
		msg = "Enhancement Succeeded! %s is now +%d!" % [item.item_name, new_enh]
	else:
		if bool(tier["downgrade_on_fail"]) and not use_protection and cur_enh > 0:
			new_enh = cur_enh - 1
			msg = "Enhancement Failed! %s dropped to +%d." % [item.item_name, new_enh]
		else:
			msg = "Enhancement Failed! %s remained at +%d%s." % [item.item_name, cur_enh, " (Protected)" if use_protection else ""]

	target_entry["enhancement_level"] = new_enh
	if is_equipped:
		_equipped[equip_slot] = target_entry
	else:
		_slots[slot_idx] = target_entry

	_sync_player_stats_and_visuals()
	_persist_to_gateway()
	inventory_changed.emit()
	equipment_changed.emit()
	enhancement_finished.emit(succeeded, item_id, new_enh, msg)
	inventory_feedback.emit(msg, not succeeded)
	return {"ok": true, "succeeded": succeeded, "from_level": cur_enh, "enhancement_level": new_enh, "message": msg}


func use_consumable(slot_idx: int) -> bool:
	if _consumable_cd > 0.0:
		inventory_feedback.emit("Consumable on cooldown (%.1fs)." % _consumable_cd, true)
		return false
	var entry := get_slot(slot_idx)
	if entry.is_empty():
		return false
	var item := ItemCatalog.get_item(str(entry["item_id"]))
	if item == null or item.category != "consumable":
		inventory_feedback.emit("Item is not consumable.", true)
		return false
	if _player == null:
		inventory_feedback.emit("No active character to apply consumable.", true)
		return false
	if _player.is_dead():
		inventory_feedback.emit("Cannot use potions while dead.", true)
		return false

	var need_hp := item.heal_hp > 0 and _player.get_hit_points() < _player.get_max_hit_points()
	var need_sp := item.heal_sp > 0 and _player.get_skill_points() < _player.get_max_skill_points()
	if not need_hp and not need_sp:
		inventory_feedback.emit("HP and SP are already full.", true)
		return false

	if item.heal_hp > 0:
		_player.set_vitals(
			mini(_player.get_hit_points() + item.heal_hp, _player.get_max_hit_points()),
			_player.get_max_hit_points(),
			_player.get_skill_points(),
			_player.get_max_skill_points()
		)
	if item.heal_sp > 0:
		_player.set_vitals(
			_player.get_hit_points(),
			_player.get_max_hit_points(),
			mini(_player.get_skill_points() + item.heal_sp, _player.get_max_skill_points()),
			_player.get_max_skill_points()
		)

	_consumable_cd = CONSUMABLE_COOLDOWN
	_server_sync("use", {"slot_index": slot_idx})
	remove_item_at(slot_idx, 1)
	inventory_feedback.emit("Used %s." % item.item_name, false)
	return true


func use_quick_potion(kind: String) -> bool:
	var k := kind.to_lower().strip_edges()
	for idx in range(capacity):
		var entry := get_slot(idx)
		if entry.is_empty():
			continue
		var item := ItemCatalog.get_item(str(entry["item_id"]))
		if item == null or item.category != "consumable":
			continue
		if (k == "hp" and item.heal_hp > 0) or (k == "mp" and item.heal_sp > 0):
			return use_consumable(idx)
	inventory_feedback.emit("No %s potion available in inventory." % k.to_upper(), true)
	return false


func get_computed_stats() -> Dictionary:
	return StatCalculator.compute_stats(_class_id, _level, _equipped, _allocated_primary_stats)


func apply_gm_legendary_loadout(authoritative_role: String) -> bool:
	var rl := authoritative_role.to_lower().strip_edges()
	if rl != "game_master" and rl != "developer":
		return false
	var wpn_id := "wpn_excalibur_legendary"
	var off_id := "off_aegis_shield_legendary"
	match _class_id:
		"mage":
			wpn_id = "wpn_astral_staff_legendary"
			off_id = "off_arcane_grimoire_legendary"
		"archer":
			wpn_id = "wpn_starfall_bow_legendary"
			off_id = "off_windrunner_quiver_legendary"
		"thief":
			wpn_id = "wpn_eclipse_daggers_legendary"
			off_id = "off_shadow_dirk_legendary"
		"cleric":
			wpn_id = "wpn_seraphic_mace_legendary"
			off_id = "off_radiant_censer_legendary"

	var slot_map := {
		"main_hand": wpn_id,
		"off_hand": off_id,
		"head": "arm_sovereign_helm_legendary",
		"chest": "arm_sovereign_chest_legendary",
		"legs": "arm_sovereign_legs_legendary",
		"hands": "arm_sovereign_gloves_legendary",
		"feet": "armor_golden_royal_boots",
		"belt": "arm_sovereign_belt_legendary",
		"cape": "arm_sovereign_cape_legendary",
		"necklace": "acc_celestial_amulet",
		"ring_1": "acc_sovereign_ring_l_legendary",
		"ring_2": "acc_sovereign_ring_r_legendary",
	}
	var changed := false
	for slot_name in slot_map.keys():
		var iid := str(slot_map[slot_name])
		var item := ItemCatalog.get_item(iid)
		if item == null:
			continue
		var cur: Dictionary = _equipped.get(slot_name, {})
		if str(cur.get("item_id", "")) == iid and int(cur.get("enhancement_level", 0)) >= 10:
			continue
		_equipped[slot_name] = {
			"item_id": iid,
			"quantity": 1,
			"instance_id": _alloc_instance_id(),
			"enhancement_level": 10,
		}
		changed = true
	if changed:
		_persist_to_gateway()
		_sync_player_stats_and_visuals(true)
		equipment_changed.emit()
		inventory_changed.emit()
	else:
		_update_equipped_weapon_meshes()
	return true


func _grant_starter_kit() -> void:
	add_item("potion_health_minor", 3)
	add_item("potion_mana_minor", 2)
	add_item("potion_recovery_basic", 1)
	match _class_id:
		"warrior":
			add_item("wpn_iron_sword", 1)
			add_item("off_oak_shield", 1)
			add_item("arm_iron_helm", 1)
		"mage":
			add_item("wpn_apprentice_staff", 1)
			add_item("off_arcane_tome", 1)
			add_item("arm_veil_robe", 1)
		"archer":
			add_item("wpn_ranger_crossbow", 1)
			add_item("arm_frontier_chest", 1)
		"thief":
			add_item("wpn_shadow_dagger", 1)
			add_item("off_twin_dagger", 1)
		"cleric":
			add_item("wpn_sanctuary_staff", 1)
			add_item("off_oak_shield", 1)
			add_item("arm_veil_robe", 1)
	add_item("acc_frontier_ring", 1)
	add_item("mat_iron_ore", 4)
	add_item("mat_enhance_stone", 8)
	add_item("mat_protect_stone", 2)
	add_item("mat_lucky_charm", 2)


func _alloc_instance_id() -> String:
	var id := "inst_%d_%d" % [Time.get_ticks_msec(), _next_instance_seq]
	_next_instance_seq += 1
	return id


func _find_first_free_slot() -> int:
	for i in capacity:
		if _slots[i] == null:
			return i
	return -1


func _sync_player_stats_and_visuals(fill_vitals: bool = false) -> void:
	var stats := get_computed_stats()
	stats_updated.emit(stats)
	if _player == null or not is_instance_valid(_player):
		return
	var total: Dictionary = stats["total"]
	var new_max_hp := int(total["hp"])
	var new_max_sp := int(total["sp"])
	var cur_hp := new_max_hp if fill_vitals else mini(_player.get_hit_points(), new_max_hp)
	var cur_sp := new_max_sp if fill_vitals else mini(_player.get_skill_points(), new_max_sp)
	_player.set_vitals(cur_hp, new_max_hp, cur_sp, new_max_sp)
	_player.run_speed = float(total["move_speed"])
	_update_equipped_weapon_meshes()


func _update_equipped_weapon_meshes() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var visual := _player.get_node_or_null("Visual")
	var model: Node3D = visual.get_node_or_null("Model") as Node3D if visual != null else null
	if model == null:
		return
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return

	var wanted_meshes: Array[String] = []
	for slot_name in ["main_hand", "off_hand"]:
		if _equipped.has(slot_name):
			var eq_val: Variant = _equipped[slot_name]
			var iid := str(eq_val.get("item_id", "")) if eq_val is Dictionary else str(eq_val)
			var it := ItemCatalog.get_item(iid)
			if it != null:
				wanted_meshes.append_array(it.visual_meshes)
	if not wanted_meshes.is_empty():
		for attach_name in ["handslot_l", "handslot_r"]:
			var attach := skel.find_child(attach_name, true, false) as BoneAttachment3D
			if attach == null:
				continue
			for child in attach.get_children():
				if child is MeshInstance3D:
					(child as MeshInstance3D).visible = wanted_meshes.has(String(child.name))

	EquipmentAppearanceManager.apply_equipped_appearance(model, _equipped)


## Sends an inventory action to the authoritative backend (PostgreSQL). The local change is
## applied optimistically; if the server REJECTS a rule (400/403/409) the local state is
## replaced by the server's state. A 404 (slot unknown to server) is logged as a desync and
## NOT auto-reverted, because locally-granted loot is not yet server-tracked (see tracker).
func _server_sync(action: String, body: Dictionary) -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or not (gw.get("selected_character") is Dictionary):
		return
	var char_id := int((gw.get("selected_character") as Dictionary).get("id", (gw.get("selected_character") as Dictionary).get("character_id", 0)))
	if char_id <= 0:
		return
	var payload := body.duplicate()
	payload["character_id"] = char_id
	gw.api_request(HTTPClient.METHOD_POST, "/api/inventory?action=%s" % action, payload,
		func(ok: bool, code: int, data: Dictionary) -> void:
			if ok:
				return
			var msg := str(data.get("error", "Server rejected %s (code %d)" % [action, code]))
			if code == 404:
				push_warning("[INVENTORY_SYNC] %s desync (not tracked by server): %s" % [action, msg])
				return
			if code == 0:
				push_warning("[INVENTORY_SYNC] %s not delivered (network): %s" % [action, msg])
				return
			inventory_feedback.emit("Server: %s" % msg, true)
			reload_from_server()
	)


func reload_from_server() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var char_id := int(ch.get("id", ch.get("character_id", 0)))
	if char_id <= 0:
		return
	gw.api_request(HTTPClient.METHOD_GET, "/api/inventory?character_id=%d" % char_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				return
			_slots.clear()
			_slots.resize(capacity)
			for i in capacity:
				_slots[i] = null
			for entry in data.get("items", []):
				if entry is Dictionary:
					var idx := int(entry.get("slot_index", -1))
					var iid := str(entry.get("item_id", ""))
					if idx >= 0 and idx < capacity and ItemCatalog.get_item(iid) != null:
						_slots[idx] = {
							"item_id": iid, "quantity": int(entry.get("quantity", 1)),
							"instance_id": str(entry.get("instance_id", _alloc_instance_id())),
							"enhancement_level": clampi(int(entry.get("enhancement_level", 0)), 0, EnhancementRules.MAX_ENHANCEMENT),
						}
			_equipped.clear()
			var eq: Variant = data.get("equipped", {})
			if eq is Dictionary:
				for sname in (eq as Dictionary).keys():
					var v: Variant = eq[sname]
					if v is Dictionary and ItemCatalog.get_item(str(v.get("item_id", ""))) != null:
						_equipped[str(sname)] = {
							"item_id": str(v["item_id"]), "instance_id": str(v.get("instance_id", _alloc_instance_id())),
							"enhancement_level": clampi(int(v.get("enhancement_level", 0)), 0, EnhancementRules.MAX_ENHANCEMENT),
						}
			_sync_player_stats_and_visuals()
			_persist_to_gateway()
			inventory_changed.emit()
			equipment_changed.emit()
	)


func _persist_to_gateway() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var arr := []
	for i in capacity:
		if _slots[i] != null:
			arr.append({
				"slot_index": i,
				"item_id": _slots[i]["item_id"],
				"quantity": _slots[i]["quantity"],
				"instance_id": _slots[i].get("instance_id", ""),
				"enhancement_level": _slots[i].get("enhancement_level", 0),
			})
	ch["inventory_items"] = arr
	ch["equipped_items"] = _equipped.duplicate(true)
