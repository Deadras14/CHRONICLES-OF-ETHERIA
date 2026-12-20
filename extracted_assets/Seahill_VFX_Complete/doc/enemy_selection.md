# Enemy Selection Ring

The enemy selection ring is a persistent, ground-level focus mark for the
currently selected hostile. It communicates selection only; the game owns
target choice, combat, hit testing and lifetime.

## Visual direction

A thin crimson ring sits flat around the enemy's feet. Twelve broken arc
segments breathe gently, with small rune cuts and one warm highlight sweeping
around the perimeter. A few embers drift irregularly around the edge and fade
in place. The ring remains readable at an isometric angle without filling the
ground with a red disc or covering the creature's feet.

![Enemy selection ring concept](assets/enemy_selection_concept_01.png)

## Use in a game

Copy `addons/seahill_vfx` into the project's `addons` directory. Create one
ring for the selected enemy and free it when selection changes:

```gdscript
const EnemyRing = preload("res://addons/seahill_vfx/effects/enemy_selection/enemy_selection_ring.gd")

var selected_ring: Node3D

func show_enemy_selection(enemy: Node3D) -> void:
	clear_enemy_selection()
	if enemy == null:
		return
	selected_ring = EnemyRing.create(Color(1.0, 0.075, 0.045), 0.58)
	enemy.add_child(selected_ring)
	selected_ring.position = Vector3(0.0, 0.0, 0.0) # Actor origin should be at its feet.

func clear_enemy_selection() -> void:
	if is_instance_valid(selected_ring):
		selected_ring.queue_free()
	selected_ring = null
```

The effect follows the actor because it is parented to it. If the actor's
origin is not on the ground, adjust the local Y position. Tune `radius` for
creature size, `colour` for faction/target semantics, `glow` for scene
brightness and `pulse_speed` for pacing. It does not select enemies itself.

## Showcase

Choose **Enemy selection ring** in the interactive preview. It keeps one
practice target visible while hiding the caster, so the ring's placement can
be judged against a creature silhouette.
