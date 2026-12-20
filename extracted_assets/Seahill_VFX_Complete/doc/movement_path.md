# Movement Path

Movement Path is a temporary ground-level cue for a character's planned walk.
Pass it the navigation system's current route in world coordinates. Refresh
the points as the actor moves so the route ahead stays accurate and the
portion behind falls away. Navigation and movement rules remain game-owned.

## Visual direction

Bright jade footprints follow the real route in a staggered walking rhythm,
with warm gold accents on the moving arrows and destination shimmer.
Each print has a broken heel and toe, with subtle variation in spacing and
brightness. The smaller toe clusters point forward, and each print breathes
gently in place. Small arrow motes follow the route tangent toward the goal
and fade there instead of looping back to the actor. A barely visible ground haze
connects longer gaps, and the last print holds a soft destination shimmer. The
route stays close to the floor and avoids rigid rails, circles, and solid beams.

![Movement path concept](assets/movement_path_concept_01.png)

## Use in a game

Copy `addons/seahill_vfx` into the project's `addons` directory. Create the
effect once for the active walk order and pass the navigation route:

```gdscript
const MovementPath = preload("res://addons/seahill_vfx/effects/movement_path/movement_path.gd")

var route_effect: Node3D

func begin_walk() -> void:
	route_effect = MovementPath.create()
	get_tree().current_scene.add_child(route_effect)
	_refresh_route()

func _refresh_route() -> void:
	var points: PackedVector3Array = navigation_agent.get_current_navigation_path()
	if points.size() >= 2:
		points[0] = actor.global_position
		route_effect.set_path(points)

func finish_walk() -> void:
	if is_instance_valid(route_effect):
		route_effect.fade_out()
```

Refresh after navigation updates, usually around 8–12 times per second. Keep
the returned points in world coordinates; `set_path()` converts them into the
effect parent's local space. `width`, `colour`, `glow` and `flow_speed` are
configurable. Call `clear_path()` to remove it immediately or `fade_out()` on
arrival/cancel. This effect does not calculate paths or move actors.

## Showcase

Choose **Movement path** in the interactive preview. The actor walks one way
along a smooth, unobstructed bend; the cue fades before the actor resets to the
start, so the demo never reads as walking backward.

To launch directly into this preview from a terminal, run Godot with
`--path <path-to-seahill_vfx> -- --movement-path-preview`.
