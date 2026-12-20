Seahill VFX — Godot 4 visual effects kit
==========================================

INSTALL AND PREVIEW

Open this folder in Godot 4.7 and press F5. Choose an effect and press Play /
replay; use Loop and Slow motion to inspect timing. The Rain option toggles weather. `JadeFrost light` restages the preview under the
game's environment, key light and snow floor, which is where contrast problems
show up; `Moving target` walks the target dummy so a lingering effect can be
checked against an actor that moves.

To use the kit in a game, copy
addons/seahill_vfx into your project's addons directory. No autoload, editor
plugin, texture pack or imported GLB is required. Authored and smoke-tested in
Godot 4.7.2; the showcase uses GL Compatibility. Other versions and renderers
have not been verified.

QUICK START

    const VFX = preload("res://addons/seahill_vfx/vfx.gd")
    const FX = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
    const Spells = preload("res://addons/seahill_vfx/spell_presets.gd")
    VFX.hit(get_tree().current_scene, target.global_position, 7)
    VFX.heal(get_tree().current_scene, target.global_position, 4)
    VFX.health(get_tree().current_scene, target.global_position, 13, 20)
    VFX.ground_burst(get_tree().current_scene, target.global_position, 2.0)
    FX.projectile(get_tree().current_scene, caster.global_position, target.global_position, "arrow", 0.3)
    Spells.play(get_tree().current_scene, "fire_bolt", caster.global_position, target.global_position)

Spells.play returns false for unknown keys. Pass on_hit=false as its sixth
argument to suppress hit-only impacts when an attack misses. Area size is in
world units. The 27 spell keys and their visual families are listed in
addons/seahill_vfx/spell_presets.gd. Presets use spell-specific compositions made from reusable procedural shapes;
they are not individual hand-authored scenes.

A spell that lingers takes the actor it must keep pointing at as the final
argument, otherwise it is pinned to the position it was cast on:

    Spells.play(scene, "concentration", caster.global_position, target.global_position, 2.0, true, "wizard", target)

The eighth argument is `subject`, and `fireball`, `lightning_bolt` and
`concentration` are composed in addons/seahill_vfx/spell_compositions.gd rather
than in a script of their own. To hold any effect on a moving actor, use the
anchor directly: SeahillEffectAnchor.track(parent, actor, Vector3.UP * 1.15)
follows the actor and emits released when it leaves the tree;
SeahillEffectAnchor.pinned(parent, point) does neither. Add a row to PRESETS and
a match arm to the compositions before writing a new effect script.

For rain, instance addons/seahill_vfx/rain.tscn under a moving actor or update
its position yourself. Configure amount, coverage, height and color in the
Inspector before it enters the tree. Call play() or stop(); stop lets existing
drops expire. Free the node when finished. Rain does not detect roofs or ground.

For a tutorial focus beacon, preload the spotlight script and add it at the
focused actor's ground position:

    const Spotlight = preload("res://addons/seahill_vfx/effects/tutorial_spotlight/tutorial_spotlight.gd")
    var focus = Spotlight.create()
    focus.radius = 0.9
    focus.height = 3.2
    get_tree().current_scene.add_child(focus)
    focus.global_position = species.global_position

Parent it to a moving actor or update its world position as that actor moves.
Free it when tutorial focus changes. See doc/tutorial_spotlight.md for controls.

For tutorial focus on a HUD control, attach the reusable shape-aware UI effect:

    const UIFocus = preload("res://addons/seahill_vfx/effects/ui_focus/ui_focus.gd")
    var focus = UIFocus.attach(button, UIFocus.Shape.ROUNDED_RECT)
    # Other profiles: UIFocus.Shape.CIRCLE, PILL or RECT.
    UIFocus.detach(button) # when the tutorial step ends

The effect follows the Control size and screen position, keeps input transparent,
and draws a softly pulsing gold rim, a traveling glint, paired corner stars and
subtle drifting motes. Set colour, intensity, padding or custom_corner_radius on
the returned effect for a project-specific fit. See doc/ui_focus.md.

For a floor route to an exit or teleport destination:

    const TravelWaypoint = preload("res://addons/seahill_vfx/effects/travel_waypoint/travel_waypoint.gd")
    var guide = TravelWaypoint.create()
    guide.length = 5.0
    get_tree().current_scene.add_child(guide)
    guide.global_position = exit_floor_position
    guide.look_at(destination_position, Vector3.UP)

The guide travels along its local -Z axis. It communicates direction only; the
game handles teleporting and destination rules. See doc/travel_waypoint.md.

For an enemy selection mark, add one ring to the selected actor and free it
when the target changes:

    const EnemyRing = preload("res://addons/seahill_vfx/effects/enemy_selection/enemy_selection_ring.gd")
    var selection = EnemyRing.create(Color(1.0, 0.075, 0.045), 0.58)
    enemy.add_child(selection)
    selection.position = Vector3.ZERO

The actor origin should be at its feet; adjust local Y if needed. The effect
follows its parent and does not choose targets or affect combat. See
doc/enemy_selection.md.

For a walk route, pass the current world-space navigation path to
`set_path(points)` and refresh it as the actor moves. The trail updates to the
route ahead and can fade on arrival with `fade_out()`. See
doc/movement_path.md.

CONTRACT

Pass a parent in the active scene tree and world coordinates. One-shot effects
free their temporary nodes. `hit()` and `heal()` display only the applied
delta; use `health()` for an explicit current-HP snapshot. The game owns
persistent health bars. These calls only display visuals: gameplay
owns targeting, dice, collision, damage and timing. Arrow flight is a visual
tween, not a physics projectile. No audio is included. Particle density and
floating text readability should be tuned for your camera and target hardware.

CC0 1.0 Universal; see LICENSE.txt. This is a prototype: visually review and
profile it in your game before release.

OPTIONAL HEALTH SIGNAL BRIDGE

For an actor exposing hp_changed(current, maximum), add this after its initial
HP has been assigned. Own the bridge as a child of the actor:

    const HealthFeedback = preload("res://addons/seahill_vfx/health_feedback.gd")
    var feedback = HealthFeedback.new()
    actor.add_child(feedback)
    feedback.configure(actor, get_tree().current_scene, actor.hp, actor.stats.max_hp)

The bridge displays the actual change between HP signals. Use `VFX.health()` when you explicitly want a floating current-HP snapshot. If
the game emits HP changes for resets or initialization, attach after setup or
filter those events in the game; the bridge cannot infer their cause.
