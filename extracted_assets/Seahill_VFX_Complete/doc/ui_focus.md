# UI focus

Use this effect to guide attention to one HUD control during a tutorial. It
tracks the target Control as it moves or resizes and never intercepts input.

```gdscript
const UIFocus = preload("res://addons/seahill_vfx/effects/ui_focus/ui_focus.gd")

var focus := UIFocus.attach(action_button, UIFocus.Shape.ROUNDED_RECT)
focus.colour = Color(1.0, 0.76, 0.32, 1.0)
focus.padding = 17.0
# On completion: UIFocus.detach(action_button)
```

Available silhouettes are `ROUNDED_RECT`, `CIRCLE`, `PILL`, and `RECT`. The
size always comes from the target Control; only choose the silhouette that
matches its styled shape. Use `custom_corner_radius` for a project-specific
rounded rectangle. `intensity`, `padding`, and `colour` can be adjusted on the
returned effect.

The rendering is procedural and uses no textures or editor plugins. The focus
comprises a soft gold halo, a thin animated rim sweep, two sparkling corner
marks, and a few orbiting motes. It is presentation only; tutorial state, input
and action availability remain owned by the game.
