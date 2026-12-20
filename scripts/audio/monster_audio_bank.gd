class_name MonsterAudioBank
extends RefCounted
## Synthesizes and caches unique, original AudioStreamWAV sound effects per
## monster species and event (idle, detect, move, attack, skill, damage, death, respawn).

const SAMPLE_RATE := 22050

const SPECIES_PROFILES := {
	"slime":       {"base_hz": 240.0, "mode": "bubble",  "noise": 0.15},
	"frog":        {"base_hz": 145.0, "mode": "croak",   "noise": 0.10},
	"rat":         {"base_hz": 1120.0,"mode": "chirp",   "noise": 0.18},
	"snake":       {"base_hz": 680.0, "mode": "hiss",    "noise": 0.72},
	"snake_angry": {"base_hz": 740.0, "mode": "hiss",    "noise": 0.78},
	"spider":      {"base_hz": 860.0, "mode": "click",   "noise": 0.35},
	"wasp":        {"base_hz": 210.0, "mode": "buzz",    "noise": 0.28},
	"bat":         {"base_hz": 1650.0,"mode": "chirp",   "noise": 0.22},
	"skeleton":    {"base_hz": 520.0, "mode": "rattle",  "noise": 0.42},
	"dragon":      {"base_hz": 78.0,  "mode": "roar",    "noise": 0.48},
}

static var _cache: Dictionary = {}


static func get_stream(monster_type: String, event_name: String) -> AudioStreamWAV:
	var key := "%s:%s" % [monster_type.to_lower(), event_name.to_lower()]
	if _cache.has(key):
		return _cache[key] as AudioStreamWAV
	var stream := _synthesize(monster_type.to_lower(), event_name.to_lower())
	_cache[key] = stream
	return stream


static func get_descriptor(monster_type: String, event_name: String) -> String:
	var prof: Dictionary = SPECIES_PROFILES.get(monster_type.to_lower(), SPECIES_PROFILES["slime"])
	return "procedural_wav:%s:%s(%.0fHz_%s)" % [monster_type.to_lower(), event_name.to_lower(), float(prof["base_hz"]), str(prof["mode"])]


static func _synthesize(monster_type: String, event_name: String) -> AudioStreamWAV:
	var prof: Dictionary = SPECIES_PROFILES.get(monster_type, SPECIES_PROFILES["slime"])
	var base_hz := float(prof["base_hz"])
	var mode := str(prof["mode"])
	var noise_amt := float(prof["noise"])

	var dur := 0.26
	var pitch_start := base_hz
	var pitch_end := base_hz
	var gain := 0.38

	match event_name:
		"idle":
			dur = 0.32
			pitch_end = base_hz * 1.08
			gain = 0.22
		"detect":
			dur = 0.28
			pitch_start = base_hz * 0.92
			pitch_end = base_hz * 1.45
			gain = 0.38
		"move":
			dur = 0.14
			pitch_end = base_hz * 0.85
			gain = 0.18
		"attack":
			dur = 0.24
			pitch_start = base_hz * 1.25
			pitch_end = base_hz * 0.70
			gain = 0.45
		"skill":
			dur = 0.42
			pitch_start = base_hz * 0.80
			pitch_end = base_hz * 1.65
			gain = 0.52
		"damage":
			dur = 0.18
			pitch_start = base_hz * 1.40
			pitch_end = base_hz * 0.80
			gain = 0.40
		"death":
			dur = 0.55
			pitch_start = base_hz * 1.05
			pitch_end = base_hz * 0.38
			gain = 0.48
		"respawn":
			dur = 0.36
			pitch_start = base_hz * 0.65
			pitch_end = base_hz * 1.30
			gain = 0.32

	var total := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	var seed_val := 1337 + monster_type.hash() + event_name.hash()

	for i in total:
		var u := float(i) / float(maxi(total, 1))
		var freq := lerpf(pitch_start, pitch_end, u)
		if mode == "bubble":
			freq += sin(u * TAU * 3.0) * 65.0
		elif mode == "buzz":
			freq += sin(u * TAU * 18.0) * 24.0
		elif mode == "rattle":
			freq *= (1.0 + 0.35 * sin(u * TAU * 9.0))
		phase += TAU * freq / float(SAMPLE_RATE)

		var tone := sin(phase)
		if mode == "buzz" or mode == "roar":
			tone = clampf(tone * 1.6, -1.0, 1.0)
		elif mode == "click" or mode == "rattle":
			tone = tone * (1.0 if fmod(u * 6.0, 1.0) < 0.45 else 0.15)

		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var n := (float(seed_val % 2000) / 1000.0) - 1.0
		var env := sin(PI * clampf(u, 0.0, 1.0)) * (1.0 - u * 0.35)
		var sample := clampf((tone * (1.0 - noise_amt) + n * noise_amt) * env * gain, -0.95, 0.95)
		var s16 := int(round(sample * 32767.0))
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
