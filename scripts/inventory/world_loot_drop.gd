class_name WorldLootDrop
extends Node3D

## 3D collectible loot drop spawned when monsters die.
## Combines BinbunVFX (LootDropVfx) + KayKit Dungeon Pack 3D models.
## Can be collected by the player walking near it or by an active PetCompanion.

signal collected(drop_info: Dictionary, collector_name: String)

const MODEL_PATHS := {
	"zeny": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/coin_stack_medium.gltf",
	"zeny_large": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/coin_stack_large.gltf",
	"potion_hp": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/bottle_A_labeled_green.gltf",
	"potion_mp": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/bottle_B_brown.gltf",
	"item": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/key.gltf",
	"equipment": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/chest.gltf",
	"equipment_rare": "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/chest_gold.gltf",
}

const RARITY_COLORS := {
	"common": Color(0.88, 0.90, 0.94),
	"uncommon": Color(0.35, 0.92, 0.48),
	"rare": Color(0.32, 0.68, 1.0),
	"epic": Color(0.78, 0.42, 1.0),
	"legendary": Color(1.0, 0.78, 0.24),
}

var drop_kind: String = "zeny" # zeny, potion, item, equipment
var item_id: String = ""
var item_name: String = "Zeny"
var rarity: String = "common"
var quantity: int = 1
var zeny_amount: int = 0

var _player_ref: Node3D
var _inv_ref: InventoryManager
var _quest_ref: QuestManager
var _visual: Node3D
var _label: Label3D
var _age: float = 0.0
var _collected: bool = false
var _spin_t: float = 0.0


func setup(info: Dictionary, player_node: Node3D, inv: InventoryManager, quest_mgr: QuestManager) -> void:
	drop_kind = str(info.get("kind", "zeny"))
	item_id = str(info.get("item_id", ""))
	item_name = str(info.get("item_name", "Zeny"))
	rarity = str(info.get("rarity", "common")).to_lower()
	quantity = maxi(int(info.get("quantity", 1)), 1)
	zeny_amount = maxi(int(info.get("zeny", 0)), 0)
	_player_ref = player_node
	_inv_ref = inv
	_quest_ref = quest_mgr
	add_to_group("world_loot_drops")
	_build_visual()


func _build_visual() -> void:
	LootDropVfx.spawn_world_loot_drop(self, Vector3.ZERO, rarity, true, 0.0)
	if rarity in ["rare", "epic", "legendary"]:
		LootDropVfx.spawn_world_loot_drop(self, Vector3(0.0, 0.25, 0.0), rarity, false, 0.0)

	var model_key := "zeny"
	match drop_kind:
		"zeny":
			model_key = "zeny_large" if zeny_amount >= 100 else "zeny"
		"potion":
			model_key = "potion_mp" if "mp" in item_id or "mana" in item_id else "potion_hp"
		"equipment":
			model_key = "equipment_rare" if rarity in ["rare", "epic", "legendary"] else "equipment"
		_:
			model_key = "item"

	_visual = Node3D.new()
	_visual.name = "LootVisual"
	add_child(_visual)
	var mpath := str(MODEL_PATHS.get(model_key, MODEL_PATHS["zeny"]))
	if ResourceLoader.exists(mpath):
		var scn := load(mpath) as PackedScene
		if scn != null:
			var inst := scn.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * (0.55 if drop_kind == "equipment" else 0.72)
				_visual.add_child(inst)

	_label = Label3D.new()
	_label.name = "LootLabel"
	_label.position = Vector3(0.0, 1.05, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 24
	_label.pixel_size = 0.006
	_label.outline_size = 7
	_label.modulate = RARITY_COLORS.get(rarity, Color.WHITE)
	if drop_kind == "zeny":
		_label.text = "+%d Zeny" % zeny_amount
	else:
		var rtag := "[%s] " % rarity.capitalize() if rarity in ["rare", "epic", "legendary"] else ""
		_label.text = "%s%s%s" % [rtag, item_name, (" x%d" % quantity) if quantity > 1 else ""]
	add_child(_label)


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	_spin_t += delta
	if _visual != null:
		_visual.rotation.y += delta * 1.8
		_visual.position.y = 0.14 + sin(_spin_t * 3.2) * 0.08
	if _age >= 45.0:
		queue_free()
		return
	# Small pickup grace delay (0.45s) so pop-out effect is visible before auto-pickup
	if _age < 0.45:
		return
	if _player_ref != null and is_instance_valid(_player_ref):
		var flat := Vector2(_player_ref.global_position.x - global_position.x, _player_ref.global_position.z - global_position.z)
		if flat.length() <= 1.7:
			collect("You")


func is_collected() -> bool:
	return _collected


func is_ready_for_pickup() -> bool:
	return not _collected and _age >= 0.45


func collect(collector_name: String = "You") -> bool:
	if _collected:
		return false
	_collected = true
	remove_from_group("world_loot_drops")

	if drop_kind == "zeny" and zeny_amount > 0:
		if _quest_ref != null:
			_quest_ref.grant_rewards(0, zeny_amount)
		var gw := get_node_or_null("/root/AuthGateway")
		if gw != null and gw.get("selected_character") is Dictionary:
			var ch: Dictionary = gw.get("selected_character")
			ch["gold"] = int(ch.get("gold", 0)) + zeny_amount
	elif not item_id.is_empty() and _inv_ref != null:
		_inv_ref.add_item(item_id, quantity)

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.play_sfx("coin" if drop_kind == "zeny" else "click")

	collected.emit({
		"kind": drop_kind,
		"item_id": item_id,
		"item_name": item_name,
		"rarity": rarity,
		"quantity": quantity,
		"zeny": zeny_amount,
	}, collector_name)
	queue_free()
	return true


static func roll_drops_for_monster(monster: DungeonMonster) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	if monster == null:
		return drops
	var lv := maxi(monster.monster_level, 1)
	var is_boss := monster.is_boss or monster.classification in ["boss", "mini_boss"]
	var is_elite := monster.is_elite or monster.classification in ["elite", "rare", "strong"]

	# 1. Zeny drop (always)
	var zeny := maxi(monster.gold_reward, 8 + lv * 5)
	if is_boss:
		zeny *= 4
	elif is_elite:
		zeny *= 2
	drops.append({
		"kind": "zeny",
		"item_name": "Zeny",
		"rarity": "uncommon" if zeny >= 100 else "common",
		"zeny": zeny,
	})

	# 2. Potion drop
	if is_boss or is_elite or randf() < 0.55:
		var pot_id := "potion_health_minor" if randf() < 0.6 else "potion_mana_minor"
		if lv >= 15:
			pot_id = "potion_hp_greater" if pot_id == "potion_health_minor" else "potion_mp_greater"
		elif lv >= 6:
			pot_id = "potion_hp_lesser" if pot_id == "potion_health_minor" else "potion_mp_lesser"
		var pot_item := ItemCatalog.get_item(pot_id)
		if pot_item != null:
			drops.append({
				"kind": "potion",
				"item_id": pot_item.item_id,
				"item_name": pot_item.item_name,
				"rarity": pot_item.rarity,
				"quantity": 2 if is_boss else 1,
			})

	# 3. Material / Item drop
	if is_boss or is_elite or randf() < 0.60:
		var mat_pool := ["mat_iron_ore", "mat_copper_ore", "mat_healing_herb", "mat_silver_ore", "mat_enhance_stone"]
		if lv >= 10 or is_boss:
			mat_pool = ["mat_silver_ore", "mat_gold_ore", "mat_magical_herb", "mat_enhance_stone"]
		var mat_id: String = mat_pool[randi() % mat_pool.size()]
		var mat_item := ItemCatalog.get_item(mat_id)
		if mat_item != null:
			drops.append({
				"kind": "item",
				"item_id": mat_item.item_id,
				"item_name": mat_item.item_name,
				"rarity": mat_item.rarity,
				"quantity": 2 if is_boss else 1,
			})

	# 4. Rare Equipment drop (guaranteed on boss, 35% on elite, 15% on normal)
	var eq_chance := 1.0 if is_boss else (0.35 if is_elite else 0.15)
	if randf() < eq_chance:
		var rare_pool: Array[ItemData] = []
		for it in ItemCatalog.get_all_items():
			if it.category in ["weapon", "armor", "accessory"] and it.rarity in ["rare", "epic"]:
				if is_boss or it.rarity == "rare":
					rare_pool.append(it)
		if not rare_pool.is_empty():
			var eq: ItemData = rare_pool[randi() % rare_pool.size()]
			drops.append({
				"kind": "equipment",
				"item_id": eq.item_id,
				"item_name": eq.item_name,
				"rarity": eq.rarity,
				"quantity": 1,
			})
	return drops


static func spawn_drops_for_monster(
	world_parent: Node3D,
	monster: DungeonMonster,
	player_node: Node3D,
	inv: InventoryManager,
	quest_mgr: QuestManager
) -> Array[Node3D]:
	var spawned: Array[Node3D] = []
	if world_parent == null or not is_instance_valid(world_parent) or monster == null:
		return spawned
	var rolled := roll_drops_for_monster(monster)
	var origin := monster.global_position
	var count := rolled.size()
	for i in range(count):
		var drop := WorldLootDrop.new()
		world_parent.add_child(drop)
		var angle := (TAU / float(maxi(count, 1))) * float(i) + randf_range(-0.35, 0.35)
		var radius := randf_range(0.75, 1.45)
		var target_pos := origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		drop.global_position = origin + Vector3(0.0, 0.5, 0.0)
		drop.setup(rolled[i], player_node, inv, quest_mgr)
		var tw := drop.create_tween()
		tw.tween_property(drop, "global_position", target_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		spawned.append(drop)
	return spawned
