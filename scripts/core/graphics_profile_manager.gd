class_name GraphicsProfileManager
extends RefCounted

## Cross-platform Graphics, Hardware Auto-Detection, Resolution & Performance Manager.
## Supports Low / Medium / High profiles, Performance Mode, FPS caps (30/60/120),
## resolution presets, and hysteresis-guarded automatic performance downgrade notifications.
## Never alters combat damage, cooldowns, attack speed, or gameplay fairness.

const CFG_PATH := "user://graphics_settings.cfg"

const SUPPORTED_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1920, 1080),
	Vector2i(1600, 900),
	Vector2i(1366, 768),
	Vector2i(1280, 720),
]

const PROFILES := {
	"low": {
		"label": "Low (Low-End / Battery Saver)",
		"render_scale": 0.65,
		"shadows": false,
		"ssao": false,
		"view_distance": 75.0,
		"msaa": Viewport.MSAA_DISABLED,
		"glow": false,
		"fog": false,
		"particle_ratio": 0.30,
		"recommended_fps": 30,
		"ai_far_interval": 0.30,
	},
	"medium": {
		"label": "Medium (Standard Laptop / Mobile)",
		"render_scale": 0.85,
		"shadows": true,
		"ssao": false,
		"view_distance": 135.0,
		"msaa": Viewport.MSAA_2X,
		"glow": true,
		"fog": true,
		"particle_ratio": 0.65,
		"recommended_fps": 60,
		"ai_far_interval": 0.20,
	},
	"high": {
		"label": "High (Desktop / Flagship)",
		"render_scale": 1.0,
		"shadows": true,
		"ssao": true,
		"view_distance": 240.0,
		"msaa": Viewport.MSAA_4X,
		"glow": true,
		"fog": true,
		"particle_ratio": 1.0,
		"recommended_fps": 60,
		"ai_far_interval": 0.15,
	},
}

static var _current_profile: String = ""
static var _fps_limit: int = 60
static var _performance_mode: bool = false
static var _last_auto_adjust_ms: int = 0


static func detect_recommended_profile() -> String:
	var os_name := OS.get_name()
	var cores := OS.get_processor_count()
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	if os_name == "Android" or os_name == "iOS":
		return "low" if cores <= 4 else "medium"
	if cores <= 4 or gpu.find("intel") != -1 or gpu.find("llvmpipe") != -1:
		return "low"
	if gpu.find("apple") != -1 or gpu.find("rtx") != -1 or gpu.find("radeon") != -1 or cores >= 8:
		return "high"
	return "medium"


static func get_default_profile() -> String:
	return detect_recommended_profile()


static func get_current_profile() -> String:
	if _current_profile.is_empty():
		var cfg := ConfigFile.new()
		if cfg.load(CFG_PATH) == OK:
			_current_profile = str(cfg.get_value("graphics", "profile", get_default_profile())).to_lower()
			_fps_limit = int(cfg.get_value("graphics", "fps_limit", 60))
			_performance_mode = bool(cfg.get_value("graphics", "performance_mode", false))
		if not PROFILES.has(_current_profile):
			_current_profile = get_default_profile()
	return _current_profile


static func get_fps_limit() -> int:
	return _fps_limit


static func is_performance_mode() -> bool:
	return _performance_mode


static func set_fps_limit(limit: int, persist: bool = true) -> int:
	_fps_limit = clampi(limit, 0, 240)
	Engine.max_fps = _fps_limit
	if persist:
		var cfg := ConfigFile.new()
		cfg.load(CFG_PATH)
		cfg.set_value("graphics", "fps_limit", _fps_limit)
		cfg.save(CFG_PATH)
	return _fps_limit


static func set_performance_mode(enabled: bool, tree: SceneTree, persist: bool = true) -> Dictionary:
	_performance_mode = enabled
	if persist:
		var cfg := ConfigFile.new()
		cfg.load(CFG_PATH)
		cfg.set_value("graphics", "performance_mode", enabled)
		cfg.save(CFG_PATH)
	return apply_profile("low" if enabled else get_current_profile(), tree, false)


static func apply_resolution(size: Vector2i, tree: SceneTree) -> bool:
	if tree == null or tree.root == null or OS.get_name() == "Android":
		return false
	if size.x < 800 or size.y < 600:
		return false
	if not Engine.is_embedded_in_editor():
		DisplayServer.window_set_size(size)
	return true


static func evaluate_frame_performance(measured_fps: float, tree: SceneTree) -> Dictionary:
	## Hysteresis-guarded automatic downgrade: only steps down once per 15s
	## if sustained FPS falls below 26 FPS, and returns a notification for the player.
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_auto_adjust_ms < 15000 and _last_auto_adjust_ms > 0:
		return {"changed": false, "profile": get_current_profile(), "notice": ""}
	var cur := get_current_profile()
	if measured_fps > 0.0 and measured_fps < 26.0:
		var next_p := "medium" if cur == "high" else ("low" if cur == "medium" else "")
		if not next_p.is_empty():
			_last_auto_adjust_ms = now_ms
			apply_profile(next_p, tree, true)
			return {
				"changed": true,
				"profile": next_p,
				"notice": "Graphics quality automatically lowered to %s to maintain smooth frame rate." % next_p.to_upper(),
			}
	return {"changed": false, "profile": cur, "notice": ""}


static func apply_profile(profile_id: String, tree: SceneTree, persist: bool = true) -> Dictionary:
	var pid := profile_id.to_lower().strip_edges()
	if not PROFILES.has(pid):
		pid = get_default_profile()
	_current_profile = pid
	var spec: Dictionary = PROFILES[pid]

	if tree != null and tree.root != null:
		var vp := tree.root
		vp.scaling_3d_scale = float(spec["render_scale"])
		vp.msaa_3d = int(spec["msaa"]) as Viewport.MSAA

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
				we.environment.ssao_enabled = bool(spec["ssao"])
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
