# CHRONICLES OF ETHERIA — Audio Asset Guide

## Audio Buses
Configured automatically by `AudioManager` (`scripts/audio/audio_manager.gd`):
- `Master` (mute toggle)
- `Music` (persistent volume slider)
- `SFX` (persistent volume slider)
- `Ambient` (reserved for world ambience)

## Optional Drop-In Original / Licensed Audio Files
If you place licensed `.ogg` or `.wav` files at the paths below, `AudioManager` will automatically load them instead of the built-in procedural fallback synthesizer:

| Purpose | Path |
|---|---|
| Character Selection Theme | `res://assets/audio/music/character_select.ogg` (or `.wav`) |
| Character Select SFX | `res://assets/audio/sfx/ui_select.wav` |
| UI Click SFX | `res://assets/audio/sfx/ui_click.wav` |
| Character Create SFX | `res://assets/audio/sfx/character_create.wav` |
| Character Delete SFX | `res://assets/audio/sfx/character_delete.wav` |
| Enter World SFX | `res://assets/audio/sfx/enter_world.wav` |
| Warrior Selection SFX | `res://assets/audio/sfx/class_warrior.wav` |
| Mage Selection SFX | `res://assets/audio/sfx/class_mage.wav` |
| Archer Selection SFX | `res://assets/audio/sfx/class_archer.wav` |
| Thief Selection SFX | `res://assets/audio/sfx/class_thief.wav` |
| Cleric Selection SFX | `res://assets/audio/sfx/class_cleric.wav` |
