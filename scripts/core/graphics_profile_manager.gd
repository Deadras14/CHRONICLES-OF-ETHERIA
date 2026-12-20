class_name GraphicsProfileManager
extends RefCounted

## Cross-platform Graphics & Performance Profile Manager (Low / Medium / High).
## Adjusts 3D render scale, shadows, view distance, MSAA, environment effects,
## and particle density while preserving gameplay readability on PC and Android.

const CFG_PATH := "user://graphics_settings.cfg"

const PROFILES := {
	"low": {
		"label": "Low (Battery / Entry Mobile)",
		"render_scale": 0.65,
		"shadows": false,
		"view_distance": 75.0,
		"msaa": Viewport.MSAA_DISABLED,
		"glow": false,
		"fog": false,
		"particle_ratio": 0.35,
	},
	"medium": {
		"label": "Medium (Balanced Mobile / Laptop)",
		"render_scale": 0.85,
		"shadows": true,
		"view_distance": 130.0,
		"msaa": Viewport.MSAA_2X,
		"glow": true,
		"fog": true,
		"particle_ratio": 0.65,
	},
	"high": {
		"label": "High (Desktop / Flagship)",
		"render_scale": 1.0,
		"shadows": true,
		"view_distance": 240.0,
		"msaa": Viewport.MSAA_4X,
		"glow": true,
		"fog": true,
		"particle_ratio": 1.0,
	},
}

static var _current_profile: String = ""


static func get_default_profile() -> String:
	return "medium" if OS.get_name() == "Android" else "high"


static func get_current_profile() -> String:
	if _current_profile.is_empty():
		var cfg := ConfigFile.new()
		if cfg.load(CFG_PATH) == OK:
			_current_profile = str(cfg.get_value("graphics", "profile", get_default_profile())).to_lower()
		if not PROFILES.has(_current_profile):
			_current_profile = get_default_profile()
	return _current_profile


static func apply_profile(profile_id: String, tree: SceneTree, persist: bool = true) -> Dictionary:
	var pid := profile_id.to_lower().strip_edges()
	if not PROFILES.has(pid):
		pid = get_default_profile()
	_current_profile = pid
	var spec: Dictionary = PROFILES[pid]

	if tree != null and tree.root != null:
		var vp := tree.root
		vp.scaling_3d_scale = float(spec["render_scale"])
		vp.msaa_3d = int(spec["msaa"])

		for node in tree.root.find_children("*", "DirectionalLight3D", true, false):
			var dl := node as DirectionalLight3D
			if dl != null:
				dl.shadow_enabled = bool(spec["shadows"])
		for node in tree.root.find_children("*", "Camera3D", true, false):
			var cam := node as Camera3D
			if cam != null:
				cam.far = float(spec["view_distance"])
		for node in tree.root.find_children("*", "WorldEnvironment", true, false):
			var we := node as WorldEnvironment
			if we != null and we.environment != null:
				we.environment.glow_enabled = bool(spec["glow"])
				we.environment.fog_enabled = bool(spec["fog"])
		for node in tree.root.find_children("*", "GPUParticles3D", true, false):
			var gp := node as GPUParticles3D
			if gp != null:
				gp.amount_ratio = float(spec["particle_ratio"])

	if persist:
		var cfg := ConfigFile.new()
		cfg.load(CFG_PATH)
		cfg.set_value("graphics", "profile", pid)
		cfg.save(CFG_PATH)
	return spec
