extends Node

## Manages Godot AudioServer buses (Master, Music, SFX, Ambient),
## persistent volume/mute preferences, original character-selection music with
## smooth fade-in/fade-out and anti-restart logic, and UI/interaction SFX.

signal settings_changed()
signal music_state_changed(state_name: String, track_id: String)

enum MusicState {
	LOGIN,
	CHARACTER_SELECTION,
	TOWN,
	EXPLORATION,
	COMBAT,
	ELITE_COMBAT,
	DUNGEON,
	BOSS_BATTLE,
	VICTORY,
	DEFEAT,
}

const PREFS_PATH := "user://audio_prefs.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const AMBIENT_BUS := "Ambient"
const UI_BUS := "UI"
const COMBAT_BUS := "Combat"
const SKILLS_BUS := "Skills"
const ENVIRONMENT_BUS := "Environment"
const MONSTERS_BUS := "Monsters"
const MOUNTS_BUS := "Mounts"

const EXTERNAL_LOGIN_MUSIC := [
	"res://assets/audio/music/login_theme.ogg",
	"res://assets/audio/music/login_theme.wav",
]

const EXTERNAL_CHAR_SELECT_MUSIC := [
	"res://assets/audio/music/character_select.ogg",
	"res://assets/audio/music/character_select.wav",
]

const MAP_MUSIC_PATHS := {
	"asteria": [
		"res://assets/audio/music/asteria_world.ogg",
		"res://assets/audio/music/asteria_world.wav",
	],
	"first_frontier": [
		"res://assets/audio/music/asteria_world.ogg",
		"res://assets/audio/music/asteria_world.wav",
	],
	"beginner_meadow": [
		"res://assets/audio/music/asteria_world.ogg",
		"res://assets/audio/music/asteria_world.wav",
	],
	"forgotten_catacombs": [
		"res://assets/audio/music/forgotten_catacombs.ogg",
		"res://assets/audio/music/forgotten_catacombs.wav",
	],
}

const EXTERNAL_SFX := {
	"select": "res://assets/audio/sfx/ui_select.wav",
	"click": "res://assets/audio/sfx/ui_click.wav",
	"create": "res://assets/audio/sfx/character_create.wav",
	"delete": "res://assets/audio/sfx/character_delete.wav",
	"enter_world": "res://assets/audio/sfx/enter_world.wav",
	"class_warrior": "res://assets/audio/sfx/class_warrior.wav",
	"class_mage": "res://assets/audio/sfx/class_mage.wav",
	"class_archer": "res://assets/audio/sfx/class_archer.wav",
	"class_thief": "res://assets/audio/sfx/class_thief.wav",
	"class_cleric": "res://assets/audio/sfx/class_cleric.wav",
}

var master_volume: float = 1.0
var music_volume: float = 0.75
var sfx_volume: float = 0.85
var ambient_volume: float = 0.80
var ui_volume: float = 0.85
var music_muted: bool = false
var muted: bool = false

var _music_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _current_track_id: String = ""
var _current_map_id: String = ""
var _music_state: MusicState = MusicState.LOGIN
var _music_tween: Tween
var _sfx_cache: Dictionary = {}
var _has_external_login_track: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	_ensure_players()
	load_preferences()
	_apply_bus_volumes()


func _ensure_audio_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS, AMBIENT_BUS, UI_BUS, COMBAT_BUS, SKILLS_BUS, ENVIRONMENT_BUS, MONSTERS_BUS, MOUNTS_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _ensure_players() -> void:
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "MusicPlayer"
		_music_player.bus = MUSIC_BUS
		_music_player.volume_db = -80.0
		add_child(_music_player)
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "SfxPlayer"
		_sfx_player.bus = SFX_BUS
		add_child(_sfx_player)
	if _ui_player == null:
		_ui_player = AudioStreamPlayer.new()
		_ui_player.name = "UiPlayer"
		_ui_player.bus = UI_BUS
		add_child(_ui_player)
	if _ambient_player == null:
		_ambient_player = AudioStreamPlayer.new()
		_ambient_player.name = "AmbientPlayer"
		_ambient_player.bus = AMBIENT_BUS
		add_child(_ambient_player)


func load_preferences() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.75)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
		ambient_volume = clampf(float(cfg.get_value("audio", "ambient_volume", 0.80)), 0.0, 1.0)
		ui_volume = clampf(float(cfg.get_value("audio", "ui_volume", 0.85)), 0.0, 1.0)
		music_muted = bool(cfg.get_value("audio", "music_muted", false))
		muted = bool(cfg.get_value("audio", "muted", false))


func save_preferences() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambient_volume", ambient_volume)
	cfg.set_value("audio", "ui_volume", ui_volume)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "muted", muted)
	cfg.save(PREFS_PATH)


func set_ui_volume(linear: float) -> void:
	ui_volume = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_music_muted(is_muted: bool) -> void:
	music_muted = is_muted
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_music_volume(linear: float) -> void:
	music_volume = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_sfx_volume(linear: float) -> void:
	sfx_volume = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_ambient_volume(linear: float) -> void:
	ambient_volume = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_apply_bus_volumes()
	save_preferences()
	settings_changed.emit()


func _apply_bus_volumes() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
		AudioServer.set_bus_volume_db(master_idx, -80.0 if master_volume <= 0.001 else linear_to_db(master_volume))
	var music_idx := AudioServer.get_bus_index(MUSIC_BUS)
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, music_muted)
		AudioServer.set_bus_volume_db(music_idx, -80.0 if music_volume <= 0.001 else linear_to_db(music_volume))
	var sfx_idx := AudioServer.get_bus_index(SFX_BUS)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, -80.0 if sfx_volume <= 0.001 else linear_to_db(sfx_volume))
	var ui_idx := AudioServer.get_bus_index(UI_BUS)
	if ui_idx >= 0:
		AudioServer.set_bus_volume_db(ui_idx, -80.0 if ui_volume <= 0.001 else linear_to_db(ui_volume))
	var amb_idx := AudioServer.get_bus_index(AMBIENT_BUS)
	if amb_idx >= 0:
		AudioServer.set_bus_volume_db(amb_idx, -80.0 if ambient_volume <= 0.001 else linear_to_db(ambient_volume))


func play_login_music(fade_seconds: float = 1.4) -> void:
	_ensure_players()
	_music_state = MusicState.LOGIN
	_stop_ambient()
	if _current_track_id == "login_lobby" and _music_player.playing:
		_fade_music_to(0.0, 0.5)
		music_state_changed.emit(get_music_state_name(), _current_track_id)
		return
	var stream := _load_login_stream()
	if stream == null:
		return
	_crossfade_to_track("login_lobby", stream, fade_seconds, 0.45)


func play_character_select_music(fade_seconds: float = 1.2) -> void:
	_ensure_players()
	_music_state = MusicState.CHARACTER_SELECTION
	_stop_ambient()
	if _current_track_id == "login_lobby" and _music_player.playing:
		_fade_music_to(0.0, 0.5)
		music_state_changed.emit(get_music_state_name(), _current_track_id)
		return
	var stream := _load_login_stream()
	if stream == null:
		return
	_crossfade_to_track("login_lobby", stream, fade_seconds, 0.45)


func play_map_music(map_id: String, fade_seconds: float = -1.0) -> void:
	_ensure_players()
	var mid := map_id.to_lower().strip_edges()
	var entry := WorldMusicRegistry.get_map_entry(mid)
	if entry.is_empty() or not bool(entry.get("playable", false)):
		_current_map_id = ""
		_stop_ambient()
		fade_out_music(0.6)
		return
	_current_map_id = mid
	var st_str := str(entry.get("default_state", "EXPLORATION"))
	_music_state = MusicState.TOWN if st_str == "TOWN" else (MusicState.DUNGEON if st_str == "DUNGEON" else MusicState.EXPLORATION)
	_play_map_ambient(entry)
	var track_id := "map_" + mid
	if _current_track_id == track_id and _music_player.playing:
		_fade_music_to(float(entry.get("volume_db", 0.0)), 0.5)
		music_state_changed.emit(get_music_state_name(), _current_track_id)
		return
	var stream := _load_first_existing(entry.get("bgm_paths", []))
	if stream == null:
		stream = _synthesize_fantasy_lobby_theme()
	var f_out := float(entry.get("fade_out_sec", 2.0)) if fade_seconds < 0.0 else maxf(fade_seconds * 0.4, 0.1)
	var f_in := float(entry.get("fade_in_sec", 3.0)) if fade_seconds < 0.0 else maxf(fade_seconds, 0.1)
	_crossfade_to_track(track_id, stream, f_in, f_out)


func enter_combat(is_elite: bool = false, is_boss: bool = false, boss_id: String = "") -> void:
	_ensure_players()
	var next_state := MusicState.BOSS_BATTLE if is_boss else (MusicState.ELITE_COMBAT if is_elite else MusicState.COMBAT)
	var track_id := "boss_" + (boss_id if not boss_id.is_empty() else "battle") if is_boss else ("elite_combat" if is_elite else ("dungeon_combat" if _current_map_id == "forgotten_catacombs" else "combat"))
	if _music_state == next_state and _current_track_id == track_id and _music_player.playing:
		return # Never restart on repeated attacks
	_music_state = next_state
	var paths: Array = WorldMusicRegistry.SPECIAL_TRACKS.get(track_id, WorldMusicRegistry.SPECIAL_TRACKS["combat"])
	var stream := _load_first_existing(paths)
	if stream == null:
		stream = _synthesize_fantasy_lobby_theme()
	_crossfade_to_track(track_id, stream, 0.8, 0.4)


func exit_combat(victory: bool = false) -> void:
	if victory:
		_music_state = MusicState.VICTORY
		var v_stream := _load_first_existing(WorldMusicRegistry.SPECIAL_TRACKS["victory"])
		if v_stream == null:
			v_stream = _synthesize_fantasy_lobby_theme()
		_crossfade_to_track("victory", v_stream, 0.25, 0.2)
		if is_inside_tree():
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				if _music_state == MusicState.VICTORY and not _current_map_id.is_empty():
					play_map_music(_current_map_id, 1.0)
			)
		return
	if not _current_map_id.is_empty():
		play_map_music(_current_map_id, 1.0)


func play_defeat_transition() -> void:
	_ensure_players()
	_music_state = MusicState.DEFEAT
	var d_stream := _load_first_existing(WorldMusicRegistry.SPECIAL_TRACKS["defeat"])
	if d_stream == null:
		fade_out_music(0.5)
		music_state_changed.emit(get_music_state_name(), "defeat")
		return
	_crossfade_to_track("defeat", d_stream, 0.2, 0.2)


func on_respawn_completed(map_id: String) -> void:
	play_map_music(map_id if not map_id.is_empty() else "asteria", 1.0)


func get_music_state() -> MusicState:
	return _music_state


func get_music_state_name() -> String:
	return str(MusicState.keys()[_music_state])


func _play_map_ambient(entry: Dictionary) -> void:
	if _ambient_player == null:
		return
	var amb := _load_first_existing(entry.get("ambient_paths", []))
	if amb != null:
		_ambient_player.stream = amb
		if not _ambient_player.playing:
			_ambient_player.play()
	else:
		_stop_ambient()


func _stop_ambient() -> void:
	if _ambient_player != null and _ambient_player.playing:
		_ambient_player.stop()


func _load_first_existing(paths: Array) -> AudioStream:
	for p in paths:
		var sp := str(p)
		if not sp.is_empty() and ResourceLoader.exists(sp):
			var loaded := load(sp) as AudioStream
			if loaded != null:
				return loaded
	return null


func _crossfade_to_track(track_id: String, stream: AudioStream, fade_in_sec: float, fade_out_sec: float = 0.45) -> void:
	_current_track_id = track_id
	music_state_changed.emit(get_music_state_name(), _current_track_id)
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -42.0, maxf(fade_out_sec, 0.05))
		_music_tween.tween_callback(func() -> void:
			if _music_player != null:
				_music_player.stream = stream
				_music_player.volume_db = -42.0
				_music_player.play()
				_fade_music_to(0.0, fade_in_sec)
		)
	else:
		_music_player.stream = stream
		_music_player.volume_db = -42.0
		_music_player.play()
		_fade_music_to(0.0, fade_in_sec)


func get_current_track_id() -> String:
	return _current_track_id


func has_external_login_soundtrack() -> bool:
	return _has_external_login_track


func _load_login_stream() -> AudioStream:
	for path in EXTERNAL_LOGIN_MUSIC:
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				_has_external_login_track = true
				return loaded
	for path in EXTERNAL_CHAR_SELECT_MUSIC:
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				_has_external_login_track = true
				return loaded
	_has_external_login_track = false
	return _synthesize_fantasy_lobby_theme()


func fade_out_music(fade_seconds: float = 0.65) -> void:
	if _music_player == null or not _music_player.playing:
		_current_track_id = ""
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -45.0, maxf(fade_seconds, 0.05))
	_music_tween.tween_callback(func() -> void:
		if _music_player != null:
			_music_player.stop()
		_current_track_id = ""
	)


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func get_active_music_player_count() -> int:
	var count := 0
	for child in get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).bus == MUSIC_BUS:
			count += 1
	return count


func play_sfx(sfx_id: String) -> void:
	_ensure_players()
	var stream := _get_sfx_stream(sfx_id)
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.play()


func play_class_sfx(class_id: String) -> void:
	var key := "class_" + class_id.to_lower()
	if EXTERNAL_SFX.has(key):
		play_sfx(key)
	else:
		play_sfx("select")


func _fade_music_to(target_db: float, duration: float) -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", target_db, maxf(duration, 0.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _load_character_select_stream() -> AudioStream:
	for path in EXTERNAL_CHAR_SELECT_MUSIC:
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				return loaded
	return _synthesize_fantasy_lobby_theme()


func _get_sfx_stream(sfx_id: String) -> AudioStream:
	if _sfx_cache.has(sfx_id):
		return _sfx_cache[sfx_id] as AudioStream
	var ext_path: String = str(EXTERNAL_SFX.get(sfx_id, ""))
	if not ext_path.is_empty() and ResourceLoader.exists(ext_path):
		var loaded := load(ext_path) as AudioStream
		if loaded != null:
			_sfx_cache[sfx_id] = loaded
			return loaded
	var synth := _synthesize_ui_sfx(sfx_id)
	_sfx_cache[sfx_id] = synth
	return synth


func _synthesize_fantasy_lobby_theme() -> AudioStreamWAV:
	# Original looping 16-second D-minor cinematic fantasy pad & soft piano arpeggio (22050 Hz, 16-bit mono)
	const SAMPLE_RATE := 22050
	const DURATION := 16.0
	var total := int(SAMPLE_RATE * DURATION)
	var data := PackedByteArray()
	data.resize(total * 2)

	# 4-bar progression: Dm9 -> Bbmaj7 -> Gm7 -> Asus4 (4s each)
	var chords := [
		[146.83, 220.00, 261.63, 329.63],
		[116.54, 174.61, 220.00, 293.66],
		[98.00, 146.83, 174.61, 233.08],
		[110.00, 164.81, 220.00, 293.66],
	]

	for i in total:
		var t := float(i) / float(SAMPLE_RATE)
		var bar := int(t / 4.0) % 4
		var bar_t := fmod(t, 4.0)
		var chord: Array = chords[bar]

		# Warm string pad with gentle breathing swell
		var pad_env := sin(PI * clampf(bar_t / 4.0, 0.0, 1.0)) * 0.65 + 0.35
		var pad := 0.0
		for f in chord:
			pad += sin(TAU * float(f) * t) * 0.10
			pad += sin(TAU * (float(f) * 0.5) * t) * 0.06

		# Soft bell-like piano arpeggio note every 1.0s
		var note_idx := int(bar_t) % 4
		var note_t := fmod(bar_t, 1.0)
		var note_freq := float(chord[note_idx]) * 2.0
		var piano_env := exp(-note_t * 3.6) * minf(note_t / 0.015, 1.0)
		var piano := (sin(TAU * note_freq * t) + 0.35 * sin(TAU * note_freq * 2.0 * t)) * piano_env * 0.16

		# Seamless loop cross-envelope at very start/end
		var loop_env := minf(t / 0.15, 1.0) * minf((DURATION - t) / 0.15, 1.0)
		var sample := clampf((pad * pad_env + piano) * loop_env, -0.95, 0.95)
		var s16 := int(sample * 32767.0)
		data.encode_s16(i * 2, s16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	wav.data = data
	return wav


func _synthesize_ui_sfx(sfx_id: String) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	var dur := 0.18
	var f0 := 520.0
	var f1 := 780.0
	match sfx_id:
		"select":
			dur = 0.14
			f0 = 587.33
			f1 = 880.0
		"click":
			dur = 0.08
			f0 = 440.0
			f1 = 520.0
		"create":
			dur = 0.42
			f0 = 440.0
			f1 = 880.0
		"delete":
			dur = 0.28
			f0 = 329.63
			f1 = 196.0
		"enter_world":
			dur = 0.55
			f0 = 293.66
			f1 = 587.33
		"class_warrior":
			dur = 0.24
			f0 = 155.0
			f1 = 220.0
		"class_mage":
			dur = 0.28
			f0 = 520.0
			f1 = 780.0
		"class_archer":
			dur = 0.20
			f0 = 620.0
			f1 = 420.0
		"class_thief":
			dur = 0.16
			f0 = 440.0
			f1 = 260.0
		"class_cleric":
			dur = 0.34
			f0 = 587.3
			f1 = 880.0

	var total := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var freq := lerpf(f0, f1, u)
		var env := minf(t / 0.008, 1.0) * exp(-u * 4.5)
		var sig := (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 1.5 * t)) * env * 0.28
		data.encode_s16(i * 2, int(clampf(sig, -0.95, 0.95) * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
