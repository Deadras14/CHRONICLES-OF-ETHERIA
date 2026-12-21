class_name PetCompanion
extends Node3D

## 3D Pet Companion that follows the player, plays verified FBX animations,
## executes cooldown-gated companion skills with VFX, and displays a rarity nameplate.

signal skill_triggered(pet_name: String, skill_name: String, role: String)

const PET_ANIMS := {
	"slime": {"idle": "Armature|Slime_Idle", "move": "Armature|Slime_Walk", "attack": "Armature|Slime_Attack", "mode": "bounce", "height": 0.0},
	"frog": {"idle": "Armature|Frog_Idle", "move": "Armature|Frog_Jump", "attack": "Armature|Frog_Attack", "mode": "hop", "height": 0.0},
	"rat": {"idle": "Armature|Rat_Idle", "move": "Armature|Rat_Run", "attack": "Armature|Rat_Attack", "mode": "walk", "height": 0.0},
	"bat": {"idle": "BatArmature|Bat_Flying", "move": "BatArmature|Bat_Flying", "attack": "BatArmature|Bat_Attack", "mode": "fly", "height": 1.45},
	"wasp": {"idle": "Armature|Wasp_Flying", "move": "Armature|Wasp_Flying", "attack": "Armature|Wasp_Attack", "mode": "fly", "height": 1.25},
	"spider": {"idle": "HumanArmature|Spider_Idle", "move": "HumanArmature|Spider_Walk", "attack": "HumanArmature|Spider_Attack", "mode": "walk", "height": 0.0},
	"dragon": {"idle": "DragonArmature|Dragon_Flying", "move": "DragonArmature|Dragon_Flying", "attack": "DragonArmature|Dragon_Attack", "mode": "fly", "height": 1.65},
}

var species_id: String = "pet_ember_slime"
var nickname: String = "Ember Slime"
var rarity: String = "rare"
var pet_level: int = 1
var _vfx_type: String = "slime"
var _move_mode: String = "bounce"
var _base_height: float = 0.0
var _owner_node: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _name_label: Label3D
var _skill_cd: float = 0.0
var _hover_t: float = 0.0
var _current_anim_key: String = ""
var _attack_anim_timer: float = 0.0


func setup(pet_data: Dictionary, owner_node: Node3D) -> void:
	species_id = str(pet_data.get("species_id", "pet_ember_slime"))
	var def := PetCatalog.get_pet(species_id)
	nickname = str(pet_data.get("nickname", def["name"]))
	if nickname.is_empty():
		nickname = str(def["name"])
	rarity = str(pet_data.get("rarity", def["rarity"]))
	pet_level = clampi(int(pet_data.get("level", 1)), 1, 50)
	_vfx_type = str(def.get("vfx_type", "slime"))
	var anim_cfg: Dictionary = PET_ANIMS.get(_vfx_type, PET_ANIMS["slime"])
	_move_mode = str(anim_cfg.get("mode", "walk"))
	_base_height = float(anim_cfg.get("height", 0.0))
	_owner_node = owner_node
	_build_visual(def)


func _build_visual(def: Dictionary) -> void:
	var path := str(def.get("asset_path", ""))
	if ResourceLoader.exists(path):
		var scn := load(path) as PackedScene
		if scn != null:
			_model = scn.instantiate() as Node3D
			_model.name = "PetModel"
			_model.scale = Vector3.ONE * float(def.get("scale", 0.4))
			_model.position.y = _base_height
			add_child(_model)
			MonsterVisualOverhaul.enhance_monster_model(_model, _vfx_type, "elite" if rarity in ["legendary", "gm_legendary"] else "normal", def.get("tint", Color.WHITE))
			var anims := _model.find_children("*", "AnimationPlayer", true, false)
			if not anims.is_empty():
				_anim = anims[0] as AnimationPlayer
				_play_pet_anim("idle", true)

	_name_label = Label3D.new()
	_name_label.name = "PetNameplate"
	var prefix := "[GM] " if rarity == "gm_legendary" else ""
	_name_label.text = "%s%s (Lv.%d)" % [prefix, nickname, pet_level]
	_name_label.position = Vector3(0.0, _base_height + 1.25, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 22
	_name_label.outline_size = 6
	_name_label.modulate = PetCatalog.get_rarity_color(rarity)
	add_child(_name_label)


func _play_pet_anim(key: String, loop: bool = true) -> void:
	if _anim == null:
		return
	if key == _current_anim_key and _anim.is_playing():
		return
	var cfg: Dictionary = PET_ANIMS.get(_vfx_type, {})
	var anim_name := str(cfg.get(key, ""))
	if anim_name.is_empty() or not _anim.has_animation(anim_name):
		var fallback := _anim.get_animation_list()
		if fallback.is_empty():
			return
		anim_name = fallback[0]
	var res := _anim.get_animation(anim_name)
	if res != null:
		res.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim.play(anim_name, 0.12)
	_current_anim_key = key


func _find_nearby_loot_drop() -> Node3D:
	if not is_inside_tree() or _owner_node == null or not is_instance_valid(_owner_node):
		return null
	var best: Node3D
	var best_d2 := 11.0 * 11.0
	for node in get_tree().get_nodes_in_group("world_loot_drops"):
		if not (node is Node3D) or not node.has_method("collect"):
			continue
		var drop := node as Node3D
		if (drop.has_method("is_collected") and bool(drop.call("is_collected"))) or not bool(drop.call("is_ready_for_pickup")):
			continue
		var d2 := _owner_node.global_position.distance_squared_to(drop.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = drop
	return best


func _process(delta: float) -> void:
	_hover_t += delta
	_skill_cd = maxf(_skill_cd - delta, 0.0)
	_attack_anim_timer = maxf(_attack_anim_timer - delta, 0.0)
	var is_moving := false
	var loot_target := _find_nearby_loot_drop()
	if loot_target != null:
		var flat_loot := Vector3(loot_target.global_position.x - global_position.x, 0.0, loot_target.global_position.z - global_position.z)
		var ldist := flat_loot.length()
		if ldist <= 1.55:
			loot_target.call("collect", nickname)
		else:
			is_moving = true
			var move_speed := 8.8 if _move_mode == "fly" else 7.8
			global_position += flat_loot.normalized() * minf(ldist, delta * move_speed)
			rotation.y = lerp_angle(rotation.y, atan2(flat_loot.x, flat_loot.z), clampf(delta * 10.0, 0.0, 1.0))
	elif _owner_node != null and is_instance_valid(_owner_node):
		var desired := _owner_node.global_position + Vector3(-1.35, 0.0, -1.1)
		var flat := Vector3(desired.x - global_position.x, 0.0, desired.z - global_position.z)
		var dist := flat.length()
		if dist > 14.0:
			global_position = desired
		elif dist > 0.35:
			is_moving = true
			var move_speed := 7.6 if _move_mode == "fly" else 6.8
			global_position += flat.normalized() * minf(dist, delta * move_speed)
			rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), clampf(delta * 9.0, 0.0, 1.0))

	if _attack_anim_timer <= 0.0:
		_play_pet_anim("move" if is_moving else "idle", true)

	if _model != null:
		match _move_mode:
			"fly":
				var bob_speed := 3.6 if is_moving else 2.4
				var bob_amp := 0.22 if _vfx_type == "dragon" else 0.16
				_model.position.y = _base_height + sin(_hover_t * bob_speed) * bob_amp
				_model.rotation.x = lerp_angle(_model.rotation.x, 0.14 if is_moving else 0.0, clampf(delta * 6.0, 0.0, 1.0))
			"hop":
				_model.position.y = absf(sin(_hover_t * 6.2)) * 0.28 if is_moving else 0.0
				_model.rotation.x = 0.0
			"bounce":
				_model.position.y = absf(sin(_hover_t * 5.2)) * 0.18 if is_moving else absf(sin(_hover_t * 2.5)) * 0.05
				_model.rotation.x = 0.0
			_:
				_model.position.y = 0.0
				_model.rotation.x = 0.0


func get_move_mode() -> String:
	return _move_mode


func get_base_height() -> float:
	return _base_height


func trigger_companion_skill() -> bool:
	if _skill_cd > 0.0:
		return false
	var def := PetCatalog.get_pet(species_id)
	_skill_cd = float(def.get("cooldown", 10.0))
	_attack_anim_timer = 0.75
	_play_pet_anim("attack", false)
	if get_parent() is Node3D:
		var vfx_origin := global_position + Vector3(0.0, _base_height, 0.0)
		MonsterVfxLibrary.play_attack_vfx(get_parent() as Node3D, _vfx_type, vfx_origin, Vector3.FORWARD, def.get("tint", Color.GOLD), 1.8, true)
	skill_triggered.emit(nickname, str(def.get("skill_name", "Companion Pulse")), str(def.get("role", "buff")))
	return true
