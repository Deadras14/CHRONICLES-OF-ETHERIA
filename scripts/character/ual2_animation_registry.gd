class_name UAL2AnimationRegistry
extends RefCounted

## Centralized Universal Animation Library 2 (UAL2) Registry.
## Uses the non-root-motion Godot GLB (UAL2_Standard.glb, 65-bone humanoid rig,
## 43 verified clips) and compatible female rig (Mannequin_F.glb, 65 bones).
## License: CC0 (preserved at res://assets/animations/ual2/License.txt).

const LIBRARY_SCENE_PATH := "res://assets/animations/ual2/UAL2_Standard.glb"
const LIBRARY_RM_SCENE_PATH := "res://assets/animations/ual2/UAL2_Standard_RM.glb"
const FEMALE_RIG_SCENE_PATH := "res://assets/animations/ual2/Mannequin_F.glb"

## Verified semantic action -> UAL2_Standard.glb AnimationPlayer clip names
const SHARED_ACTIONS := {
	"combo_a": "Sword_Regular_A",
	"combo_b": "Sword_Regular_B",
	"combo_c": "Sword_Regular_C",
	"combo_full": "Sword_Regular_Combo",
	"heavy_combo": "Sword_Heavy_Combo",
	"block": "Sword_Block",
	"dash": "Sword_Dash",
	"shield_dash": "Shield_Dash",
	"shield_bash": "Shield_OneShot",
	"idle_shield": "Idle_Shield",
	"shield_break": "Idle_Shield_Break",
	"melee_hook": "Melee_Hook",
	"throw": "OverhandThrow",
	"hit_knockback": "Hit_Knockback",
	"jump_start": "NinjaJump_Start",
	"jump_idle": "NinjaJump_Idle",
	"jump_land": "NinjaJump_Land",
	"slide_start": "Slide_Start",
	"slide": "Slide",
	"slide_exit": "Slide_Exit",
	"climb": "ClimbUp_1m",
	"consume": "Consume",
	"chest_open": "Chest_Open",
	"gather_wood": "TreeChopping",
	"gather_herb": "Farm_Harvest",
	"idle_emote": "Idle_FoldArms",
	"emote_yes": "Yes",
	"emote_no": "Idle_No",
	"undead_idle": "Zombie_Idle",
	"undead_walk": "Zombie_Walk_Fwd",
	"undead_attack": "Zombie_Scratch",
}

## Class-specific preferred combat & mobility bindings (all 5 playable classes)
const CLASS_ACTION_MAP := {
	"warrior": {
		"primary_attack": "Sword_Regular_A",
		"secondary_attack": "Sword_Regular_B",
		"finisher": "Sword_Heavy_Combo",
		"defend": "Sword_Block",
		"mobility": "Shield_Dash",
		"hit": "Hit_Knockback",
	},
	"mage": {
		"primary_attack": "OverhandThrow",
		"secondary_attack": "Sword_Regular_C",
		"finisher": "Shield_OneShot",
		"defend": "Idle_Shield",
		"mobility": "NinjaJump_Start",
		"hit": "Hit_Knockback",
	},
	"archer": {
		"primary_attack": "OverhandThrow",
		"secondary_attack": "Sword_Regular_A",
		"finisher": "Sword_Dash",
		"defend": "Slide_Start",
		"mobility": "Slide",
		"hit": "Hit_Knockback",
	},
	"thief": {
		"primary_attack": "Melee_Hook",
		"secondary_attack": "Sword_Regular_B",
		"finisher": "Sword_Regular_Combo",
		"defend": "Slide_Start",
		"mobility": "NinjaJump_Start",
		"hit": "Hit_Knockback",
	},
	"cleric": {
		"primary_attack": "Sword_Regular_A",
		"secondary_attack": "Shield_OneShot",
		"finisher": "Idle_Lantern",
		"defend": "Idle_Shield",
		"mobility": "Sword_Dash",
		"hit": "Hit_Knockback",
	},
}


static func resolve_animation(class_id: String, action_key: String) -> String:
	var cid := class_id.to_lower().strip_edges()
	var akey := action_key.to_lower().strip_edges()
	if CLASS_ACTION_MAP.has(cid):
		var cmap: Dictionary = CLASS_ACTION_MAP[cid]
		if cmap.has(akey):
			return str(cmap[akey])
	return str(SHARED_ACTIONS.get(akey, ""))


static func load_animation_library() -> AnimationLibrary:
	if not ResourceLoader.exists(LIBRARY_SCENE_PATH):
		return null
	var sc := load(LIBRARY_SCENE_PATH) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate()
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var lib := AnimationLibrary.new()
	if ap != null:
		for anim_name in ap.get_animation_list():
			var anim := ap.get_animation(anim_name)
			if anim != null:
				lib.add_animation(anim_name, anim.duplicate())
	inst.free()
	return lib


static func verify_library_tracks() -> Dictionary:
	var lib := load_animation_library()
	if lib == null:
		return {"ok": false, "clip_count": 0, "missing": ["LIBRARY_LOAD_FAILED"]}
	var missing: Array[String] = []
	for k in SHARED_ACTIONS.keys():
		var clip := str(SHARED_ACTIONS[k])
		if not lib.has_animation(clip):
			missing.append(clip)
	for cid in CLASS_ACTION_MAP.keys():
		var cmap: Dictionary = CLASS_ACTION_MAP[cid]
		for akey in cmap.keys():
			var clip := str(cmap[akey])
			if not lib.has_animation(clip) and not (clip in missing):
				missing.append(clip)
	return {
		"ok": missing.is_empty(),
		"clip_count": lib.get_animation_list().size(),
		"missing": missing,
		"female_rig_exists": ResourceLoader.exists(FEMALE_RIG_SCENE_PATH),
	}
