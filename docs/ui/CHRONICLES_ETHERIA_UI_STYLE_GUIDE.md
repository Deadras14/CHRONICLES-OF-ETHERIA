# Chronicles of Etheria UI Style Guide

## Overview
This style guide defines the visual design system for the Chronicles of Etheria user interface, designed to match the KayKit Adventurers aesthetic and the game's colorful fantasy MMORPG world.

## Color Palette

### Primary Colors
- **Deep Sapphire Blue**: `#1E3264` (RGB: 30, 50, 100)
- **Midnight Navy**: `#0F192D` (RGB: 15, 25, 45)
- **Warm Antique Gold**: `#D6A546` (RGB: 210, 165, 70)
- **Soft Bronze**: `#B4825A` (RGB: 180, 130, 90)
- **Dark Teal**: `#003C3C` (RGB: 0, 60, 60)

### Accent Colors
- **Emerald Green**: `#1E783C` (RGB: 30, 120, 60)
- **Ruby Red**: `#B41E28` (RGB: 180, 30, 40)
- **Ice Blue**: `#64B4DC` (RGB: 100, 180, 220)
- **Purple**: `#783C96` (RGB: 120, 60, 150)
- **Legendary Gold**: `#FFD700` (RGB: 255, 215, 0)

### Usage Guidelines
- Primary colors dominate panel backgrounds and primary UI elements
- Accent colors are used for highlights, rarities, and special effects
- Avoid pure black (#000000) for backgrounds; use very dark navy instead
- Gold accents should be sparingly used for emphasis, not as primary colors
- The interface should feel colorful and fantasy-inspired, not muted or realistic

## Panel Design

### General Panel Specifications
- **Background**: Deep sapphire blue (`#1E3264`) with subtle texture
- **Outer Border**: Refined gold (`#D6A546`) 2px width
- **Inner Border**: Subtle teal highlight (`#1E783C`) 1px width
- **Corner Decorations**: Small fantasy motifs in gold at each corner
- **Inner Shadow**: Soft 2px shadow in dark teal (`#003C3C`)
- **Readability**: All text must be legible against the sapphire background
- **Responsive**: Panels should scale gracefully from 1280x720 to 2560x1440

### Panel Variants
1. **Main Panel**: Full-width panel with gold border and teal inner shadow
2. **Sub Panel**: Smaller panel with same design language, 1px gold border
3. **Window Panel**: Title bar panel with close/minimize buttons
4. **Inventory Panel**: Slightly larger padding, slot grid integration

### Panel Nine-Slice Specifications
- **Left/Right Border Width**: 16px
- **Top/Bottom Border Height**: 16px
- **Center Stretchable**: Yes, for panel content expansion
- **Corner Preservation**: Essential corners must remain unscaled
- **Border Image**: Sapphire background with gold border and teal inner shadow

## Button Design

### Button States
1. **Normal**: Standard appearance
2. **Hover**: Slight color change or glow effect
3. **Pressed**: Depressed appearance with inset effect
4. **Focused**: Keyboard focus outline
5. **Disabled**: 50% opacity, grayed out

### Button Specifications
- **Surfaces**: Blue-steel base with gold highlights
- **Corner Radius**: 4px for round buttons, square for wide buttons
- **Text Color**: Legible against button surface
- **Hover Color**: Lighten gold accent by 20%
- **Pressed Color**: Darken gold accent by 20%
- **Disabled Color**: 50% opacity over normal state

### Button Types
1. **Round Button** (`btn_round_*`): Circular or rounded button for actions
2. **Wide Button** (`btn_wide_*`): Full-width action button
3. **Toggle Button** (`btn_toggle_*``: On/off state buttons

### Button Nine-Slice Specifications
- **Round Buttons**: 24px border all sides
- **Wide Buttons**: 32px horizontal border, 24px vertical border
- **Toggle Buttons**: Same as round buttons with state indicators

## Inventory Slot Design

### Slot States
1. **Normal**: Empty or default item slot
2. **Hover**: Highlighted when mouse over
3. **Selected**: Currently selected item
4. **Rare**: Rare quality item slot
5. **Epic**: Epic quality item slot
6. **Legendary**: Legendary quality item slot

### Slot Specifications
- **Normal Slot**: 64x64 pixels base size, scalable
- **Rare Slot**: Same base with emerald green border accent
- **Epic Slot**: Same base with ruby red accent
- **Legendary Slot**: Same base with legendary gold accent
- **Padding**: 4px inner padding, 2px outer margin

### Slot Nine-Slice Specifications
- **Base Size**: 64x64 pixels (1x), scalable to 128x128 (2x)
- **Border Width**: 8px all sides
- **Center Stretch**: Yes for item content
- **Rare/Epic/Legend Borders**: 8px with accent color framing

## Tooltip Design

### Tooltip Specifications
- **Background**: Deep sapphire with gold border
- **Padding**: 8px internal spacing
- **Shadow**: 2px soft shadow in dark teal
- **Corner Radius**: 4px

### Tooltip Content
- **Item Name**: Large, readable font, gold for normal, accent color for rarities
- **Item Icon**: 32x32px area, centered
- **Rarity Indicator**: Small color dot or border in appropriate accent color
- **Description**: 2-3 lines of body text, dark teal on sapphire background
- **Equipment Requirements**: Small text, emerald green for requirements
- **Statistics**: Tiny text, ice blue color

## Asset Creation Priority

### High Priority (Create First)
1. Panel backgrounds (all variants)
2. Button assets (all states for both round and wide buttons)
3. Inventory slot variants (normal, rare, epic, legendary)
4. Tooltip frame and content template

### Medium Priority
5. Toggle button states (on/off)
6. Checkbox states (on/off, focused/normal)
7. Empty and filled item slots

### Lower Priority (Create Later)
8. HP/SP/EXP bar frames and fills
9. Character portrait frame
10. Minimap frame
10. Skill hotbar slots
11. Target HP bar
12. Quest tracker panel
13. Chat window
14. Character status panel
15. Inventory background
16. Equipment slot backgrounds
17. Window title bars
16. Close and minimize buttons

## Asset Organization

### Directory Structure
```
assets/ui/chronicles_etheria/
├── Panels/
│   ├── panel_main_1x.png
│   ├── panel_main_2x.png
│   ├── panel_sub_1x.png
│   ├── panel_sub_2x.png
│   ├── panel_window_1x.png
│   └── panel_inventory_1x.png
├── Buttons/
│   ├── btn_round_normal_1x.png
│   ├── btn_round_hover_1x.png
│   ├── btn_round_pressed_1x.png
│   ├── btn_wide_normal_1x.png
│   ├── btn_wide_hover_1x.png
│   ├── btn_wide_pressed_1x.png
│   ├── btn_toggle_on_1x.png
│   └── btn_toggle_off_1x.png
├── Slots/
│   ├── slot_empty_1x.png
│   ├── slot_rare_1x.png
│   ├── slot_epic_1x.png
│   └── slot_legendary_1x.png
├── Tooltips/
│   ├── tooltip_frame_1x.png
│   └── (tooltip content is generated at runtime)
├── Icons/
│   ├── fire.png (1x, 2x)
│   ├── frost.png (1x, 2x)
│   ├── gem.png (1x, 2x)
│   ├── helmet.png (1x, 2x)
│   ├── ring.png (1x, 2x)
│   ├── sword.png (1x, 2x)
│   └── (additional icons as needed)
└── Controls/
    ├── checkbox_off_normal_1x.png
    ├── checkbox_off_hover_1x.png
    ├── checkbox_off_pressed_1x.png
    ├── checkbox_on_normal_1x.png
    ├── checkbox_on_hover_1x.png
    ├── checkbox_on_pressed_1x.png
    ├── toggle_off_normal_1x.png
    ├── toggle_off_hover_1x.png
    ├── toggle_off_pressed_1x.png
    ├── toggle_on_normal_1x.png
    ├── toggle_on_hover_1x.png
    ├── toggle_on_pressed_1x.png
```

## Licensing and Attribution

### Original Assets
The original `Classic-MMO-RPG-UI-Free-Sample` assets are preserved with all original licenses. The redesigned assets are new creations based on the visual direction but do not copy copyrighted elements from the original sample.

### License Notice
- Original free sample assets: LICENSE.txt in the downloaded archive must be retained
- New Chronicles of Etheria UI assets: Custom design, free for use in Chronicles of Etheria project
- No third-party copyrighted artwork is included in the redesign

## Technical Specifications

### Godot 4.8 Implementation
- **Nine-Patch Rect (`NinePatchRect`)**: All panels and buttons use 9-slice scaling
- **Anchors**: Proper anchors for responsive layout at 1280x720, 1920x1080, 2560x1440
- **MarginContainer**: Used for consistent spacing between UI elements
- **Control Node**: All buttons and inputs inherit from Control class
- **TextureRect**: Used for background fills where nine-slice isn't required
- **ProgressBar**: Custom progress bars for HP/SP/EXP with sapphire background and gold/accent fills

### Recommended Export Presets
- **1x**: Original asset dimensions
- **2x**: Double dimensions for high-DPI displays
- **Format**: PNG with lossless compression
- **Color Space**: sRGB

### Asset Naming Convention
- Use descriptive names: `panel_main_1x.png`, `btn_round_normal_2x.png`
- Include state in name: `normal`, `hover`, `pressed`, `focused`, `disabled`
- Include rarity: `slot_empty`, `slot_rare`, `slot_epic`, `slot_legendary`
- Include button type: `btn_round`, `btn_wide`, `btn_toggle`

## Integration with Godot 4.8

### Scene Organization
- `scenes/ui/login/` - Login screen scene
- `scenes/ui/hud/` - HUD scene
- `scenes/ui/windows/` - Window scenes (status, inventory, equipment, skills, quest journal, party, guild, trading)
- `resources/ui/` - Shared resources (panels, buttons, icons)

### Scene Resources
- **PanelContainer**: Uses NinePatchRect for background
- **TextureButton**: Uses button nine-slice assets with click/hover feedback
- **ProgressBar**: Custom progress bar with sapphire background and accent fill
- **GridContainer**: For inventory grid layout
- **HBoxContainer/VBoxContainer**: For horizontal/vertical layout groups

### Control Hierarchy
1. Main UI Root (CanvasLayer)
2. Panel Containers (NinePatchRect-based)
3. Button Controls (TextureButton with nine-slice)
4. Input Controls (LineEdit, etc.)
5. Text Nodes (Label for titles, descriptions, stats)
6. Progress Bars (custom HP/SP/EXP bars)

## Color Application Examples

### Panel Background
```
#1E3264 (Deep Sapphire) as base
#D6A546 (Warm Antique Gold) 2px border
#003C3C (Dark Teal) 1px inner border
#003C3C (Dark Teal) 2px soft shadow
```

### Button Normal State
```
#1E3264 (Deep Sapphire) base
#D6A546 (Warm Antique Gold) highlight edges
#1E783C (Emerald Green) focus outline
```

### Inventory Slot Rare State
```
#1E3264 (Deep Sapphire) base
#3A8C59 (Emerald Green) border accent
```

### Tooltip Background
```
#1E3264 (Deep Sapphire) base
#D6A546 (Warm Antique Gold) 1px border
#003C3C (Dark Teal) 2px shadow
```

## Comments and Revision History

### Version 1.0 - Initial Style Guide
- Created for Chronicles of Etheria UI redesign
- Defines color palette, panel design, button design, slot design, tooltip design
- Establishes asset organization and technical specifications

### Version 1.1 - minor updates
- Minor color adjustments
- Additional asset specifications
- Updated technical specifications for Godot 4.8

---
*Style Guide generated for Chronicles of Etheria UI Redesign Project*