# Tutorial Species Spotlight

The tutorial spotlight is a reusable world-space focus effect for drawing
attention to a species, waypoint or other tutorial objective. It presents a
location only; tutorial state, target choice and lesson progression remain
owned by the game.

## Visual direction

The effect layers an irregular jade-and-gold runic focus on the ground, a soft
descending light column, a slowly turning jade beacon, an expanding pulse and
individually drifting motes. The ground glyphs breathe and break into organic
leaf-like marks, while the light and motes move at different speeds to avoid a
rigid, synchronized look.

![Tutorial species spotlight concept](assets/tutorial_spotlight_concept_01.png)

## Use in a game

Copy the `addons/seahill_vfx` directory into the project's `addons` folder.
Create the spotlight at the focused actor's ground position:

```gdscript
const Spotlight = preload("res://addons/seahill_vfx/effects/tutorial_spotlight/tutorial_spotlight.gd")

var spotlight := Spotlight.create()
spotlight.radius = 0.9
spotlight.height = 3.2
get_tree().current_scene.add_child(spotlight)
spotlight.global_position = species.global_position
```

For a moving species, parent the spotlight to its `Node3D` and set the local
position to the feet/origin. Free it when the lesson focus changes. `colour`,
`radius`, `height`, `show_crystal` and `show_beam` can be adjusted per game.

The default color is jade green with warm gold runes. This is designed to read
on a dark or neutral floor; check contrast on the actual map and lower the
ground effect opacity in the shader if the rune layer competes with terrain.

## Showcase

Open the Seahill VFX project and choose **Tutorial species spotlight** in the
interactive preview. It uses a procedural mossback creature so the beam scale,
target silhouette and ground radius can be judged together.
