extends RefCounted
## Optional visual presets keyed to Jadefrost's current spell names. No game dependencies.
const Effects = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const FireBolt = preload("res://addons/seahill_vfx/effects/fire_bolt/fire_bolt.gd")
const Frost = preload("res://addons/seahill_vfx/effects/ray_of_frost/ray_of_frost.gd")
const SacredFlame = preload("res://addons/seahill_vfx/effects/sacred_flame/sacred_flame.gd")
const MagicMissile = preload("res://addons/seahill_vfx/effects/magic_missile/magic_missile.gd")
const BurningHands = preload("res://addons/seahill_vfx/effects/burning_hands/burning_hands.gd")
const Thunderwave = preload("res://addons/seahill_vfx/effects/thunderwave/thunderwave.gd")
const PoisonSpray = preload("res://addons/seahill_vfx/effects/poison_spray/poison_spray.gd")
const ChillTouch = preload("res://addons/seahill_vfx/effects/chill_touch/chill_touch.gd")
const ViciousMockery = preload("res://addons/seahill_vfx/effects/vicious_mockery/vicious_mockery.gd")
const HoldPerson = preload("res://addons/seahill_vfx/effects/hold_person/hold_person.gd")
const RaySickness = preload("res://addons/seahill_vfx/effects/ray_of_sickness/ray_of_sickness.gd")
const HealingWord = preload("res://addons/seahill_vfx/effects/healing_word/healing_word.gd")
const CureWounds = preload("res://addons/seahill_vfx/effects/cure_wounds/cure_wounds.gd")
const Shield = preload("res://addons/seahill_vfx/effects/shield/shield.gd")
const MageArmor = preload("res://addons/seahill_vfx/effects/mage_armor/mage_armor.gd")
const ShieldOfFaith = preload("res://addons/seahill_vfx/effects/shield_of_faith/shield_of_faith.gd")
const Bless = preload("res://addons/seahill_vfx/effects/bless/bless.gd")
const HuntersMark = preload("res://addons/seahill_vfx/effects/hunters_mark/hunters_mark.gd")
const DivineSmite = preload("res://addons/seahill_vfx/effects/divine_smite/divine_smite.gd")
const GuidingBolt = preload("res://addons/seahill_vfx/effects/guiding_bolt/guiding_bolt.gd")
const ScorchingRay = preload("res://addons/seahill_vfx/effects/scorching_ray/scorching_ray.gd")
const FaerieFire = preload("res://addons/seahill_vfx/effects/faerie_fire/faerie_fire.gd")
const Command = preload("res://addons/seahill_vfx/effects/command/command.gd")
const Suggestion = preload("res://addons/seahill_vfx/effects/suggestion/suggestion.gd")
const Compositions = preload("res://addons/seahill_vfx/spell_compositions.gd")
const FireballFlipbook = preload("res://addons/seahill_vfx/effects/fireball/fireball_flipbook.gd")
const LightningBoltEffect = preload("res://addons/seahill_vfx/effects/lightning_bolt/lightning_bolt.gd")
const PRESETS := {
	"fire_bolt": ["ray", "fire", Color(1.0, 0.35, 0.08)],
	"ray_of_frost": ["ray", "cold", Color(0.35, 0.85, 1.0)],
	"poison_spray": ["ray", "poison", Color(0.45, 0.95, 0.2)],
	"ray_of_sickness": ["ray", "poison", Color(0.45, 0.95, 0.2)],
	"guiding_bolt": ["ray", "radiant", Color(1.0, 0.9, 0.35)],
	"scorching_ray": ["rays", "fire", Color(1.0, 0.4, 0.1)],
	"magic_missile": ["rays", "force", Color(0.4, 0.8, 1.0)],
	"sacred_flame": ["sky", "radiant", Color(1.0, 0.9, 0.4)],
	"burning_hands": ["cone", "fire", Color(1.0, 0.4, 0.1)],
	"thunderwave": ["cube", "thunder", Color(0.5, 0.8, 1.0)],
	"faerie_fire": ["sky_cube", "radiant", Color(0.75, 0.45, 1.0)],
	"chill_touch": ["impact", "necrotic", Color(0.65, 0.35, 0.9)],
	"vicious_mockery": ["impact", "psychic", Color(0.95, 0.35, 0.8)],
	"hold_person": ["status", "force", Color(0.45, 0.8, 1.0)],
	"command": ["status", "radiant", Color(1.0, 0.85, 0.4)],
	"suggestion": ["status", "psychic", Color(0.9, 0.5, 1.0)],
	"healing_word": ["status", "radiant", Color(0.4, 1.0, 0.6)],
	"cure_wounds": ["status", "radiant", Color(0.4, 1.0, 0.6)],
	"shield": ["status", "force", Color(0.4, 0.8, 1.0)],
	"mage_armor": ["status", "force", Color(0.4, 0.8, 1.0)],
	"shield_of_faith": ["status", "radiant", Color(1.0, 0.85, 0.4)],
	"bless": ["status", "radiant", Color(1.0, 0.85, 0.4)],
	"hunters_mark": ["status", "force", Color(0.45, 0.9, 0.4)],
	"divine_smite": ["impact", "radiant", Color(1.0, 0.85, 0.4)],
	# Below here there is no bespoke script: the key is a row, and the beats come
	# from spell_compositions.gd. Adding a spell this way costs a line, not a file.
	"fireball": ["blast", "fire", Color(1.0, 0.42, 0.06)],
	"lightning_bolt": ["bolt", "lightning", Color(0.62, 0.82, 1.0)],
	"concentration": ["tether", "force", Color(0.42, 0.76, 1.0)],
}

## Returns false for unknown keys. Call only when the presentation should play;
## on_hit=false suppresses target impacts, but does not resolve hit or saving
## throws. `subject` is the actor a lingering effect must keep tracking; pass
## null (or leave it out) for anything aimed at a fixed point.
static func play(parent: Node, key: String, origin: Vector3, target: Vector3, size := 3.0, on_hit := true, source_style := "wizard", subject: Node3D = null) -> bool:
	if not PRESETS.has(key):
		return false
	if key == "fire_bolt":
		FireBolt.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "ray_of_frost":
		Frost.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "magic_missile":
		MagicMissile.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "burning_hands":
		BurningHands.spawn(parent, origin, target - origin, size)
	elif key == "thunderwave":
		Thunderwave.spawn(parent, origin, target - origin, size)
	elif key == "poison_spray":
		PoisonSpray.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "chill_touch":
		ChillTouch.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "vicious_mockery":
		ViciousMockery.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 1.15, on_hit)
	elif key == "hold_person":
		HoldPerson.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "ray_of_sickness":
		RaySickness.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "healing_word":
		HealingWord.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "cure_wounds":
		CureWounds.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "sacred_flame":
		SacredFlame.spawn(parent, target, on_hit)
	elif key == "shield":
		Shield.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "mage_armor":
		MageArmor.spawn(parent, origin + Vector3.UP * 0.9)
	elif key == "shield_of_faith":
		ShieldOfFaith.spawn(parent, target + Vector3.UP * 0.9, on_hit)
	elif key == "bless":
		Bless.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "hunters_mark":
		HuntersMark.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "divine_smite":
		DivineSmite.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "guiding_bolt":
		GuidingBolt.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "scorching_ray":
		ScorchingRay.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "faerie_fire":
		FaerieFire.spawn(parent, origin + Vector3.UP * 1.15, target, size, on_hit)
	elif key == "command":
		Command.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "suggestion":
		Suggestion.spawn(parent, origin + Vector3.UP * 1.15, target + Vector3.UP * 0.9, on_hit)
	elif key == "fireball":
		FireballFlipbook.spawn(parent, origin, target, size)
	elif key == "lightning_bolt":
		LightningBoltEffect.spawn(parent, origin, target, size)
	else:
		Compositions.play(parent, key, origin, target, size, on_hit, PRESETS[key][2], subject)
	return true
