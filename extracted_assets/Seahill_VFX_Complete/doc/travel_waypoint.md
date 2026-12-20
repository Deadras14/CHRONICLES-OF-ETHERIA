# Travel Waypoint

The travel waypoint is a floor-level directional guide for exits, teleport
points and other destinations. Its route follows local **-Z**. The caller
chooses the destination and owns travel rules; this effect only communicates
direction.

## Visual direction

Two fine, slightly wandering jade and amber filaments run along the floor and
fade at the source. Small rune stitches and an irregular sigil gather near the
destination. One brighter arrowhead glides along the route while loose sparks
move at different speeds close to the ground. The route stays legible without
turning into a bright painted stripe or a row of identical arrows.

![Travel waypoint concept](assets/travel_waypoint_concept_01.png)

## Use in a game

Copy `addons/seahill_vfx` into the project's `addons` directory. Place the
effect at the source and orient its local **-Z** axis toward the destination:

```gdscript
const TravelWaypoint = preload("res://addons/seahill_vfx/effects/travel_waypoint/travel_waypoint.gd")

var guide := TravelWaypoint.create()
guide.length = 5.0
guide.width = 1.65
guide.travel_speed = 1.0
get_tree().current_scene.add_child(guide)
guide.global_position = exit_floor_position
guide.look_at(destination_position, Vector3.UP)
```

Set the effect's position and orientation after adding it to the active scene.
For a fixed exit, leave it there until the exit is removed. For a moving
destination, update its transform as the game state changes, then free it when
the cue is no longer needed. `colour`, `length`, `width`, `travel_speed` and
`show_destination_sigil` are configurable. The effect does not teleport,
detect arrival, or create a collision area.

## Showcase

Choose **Travel waypoint** in the interactive showcase. The view hides the
combat dummies and points the floor guide through a stone gate to a softly lit
destination.
