class_name CombatVfxDirector
extends RefCounted

## Next-Generation 5-stage MMORPG Combat VFX Director
## (Preparation -> Activation -> Release -> Impact -> Dissipation).
## Reuses custom ShaderMaterials and optimized GPUParticles3D, with zero permanent leaks.

const SHADER_WAVE := "res://assets/shaders/combat_energy_wave.gdshader"
const SHADER_RUNE := "res://assets/shaders/combat_rune_circle.gdshader"
const SHADER_PROJ := "res://assets/shaders/combat_projectile_core.gdshader"
const NOISE_TEX := "res://addons/reeboo_vfx/textures/noise_soft.png"
const REEBOO_BUFF_GAIN := "res://addons/reeboo_vfx/status_effects/buff_gain.tscn"

static var _s_wave: Shader
static var _s_rune: Shader
static var _s_proj: Shader
static var _noise: Texture2D
static var _quad_cache: Dictionary = {}


static func play_skill(
	parent: Node3D,
	skill: SkillData,
	caster_origin: Vector3,
	muzzle_pos: Vector3,
	target_pos: Vector3,
	caster_node: Node3D = null,
	travel_time_override: float = -1.0
) -> void:
	if parent == null or not is_instance_valid(parent) or skill == null:
		return
	_ensure_resources()

	var flat_dir := _flat_dir(caster_origin, target_pos)
	var yaw := atan2(flat_dir.x, flat_dir.z)

	match skill.skill_id:
		# ======================== WARRIOR ========================
		"warrior_basic":
			_spawn_prep_glint(parent, muzzle_pos, Color(1.0, 0.55, 0.22), 0.14)
			_spawn_slash_arc(parent, caster_origin, yaw, Color(1.0, 0.42, 0.14), Color(1.0, 0.85, 0.35), 2.1, 20.0, 0.26)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.20), 12, 0.12)
		"warrior_power_strike":
			_spawn_prep_glint(parent, muzzle_pos, Color(1.0, 0.32, 0.12), 0.24)
			_spawn_slash_arc(parent, caster_origin, yaw, Color(1.0, 0.22, 0.08), Color(1.0, 0.78, 0.22), 3.1, 78.0, 0.36, 0.08)
			_spawn_rune_circle(parent, target_pos, Color(1.0, 0.32, 0.12), Color(1.0, 0.75, 0.25), 2.8, 0.70, 0.16)
			_spawn_shockwave_ring(parent, target_pos, Color(1.0, 0.35, 0.12), 3.0, 0.45, 0.16)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 0.4, 0), Color(1.0, 0.45, 0.15), 22, 0.16)
		"warrior_whirlwind":
			var anchor := caster_node if caster_node != null and is_instance_valid(caster_node) else parent
			var local_pos := Vector3.ZERO if anchor == caster_node else caster_origin
			_spawn_whirlwind_vfx(anchor, local_pos, Color(1.0, 0.48, 0.16), Color(1.0, 0.82, 0.32), 2.8, 0.75)
		"warrior_shield_guard":
			_spawn_rune_circle(parent, caster_origin, Color(0.35, 0.72, 1.0), Color(1.0, 0.86, 0.38), 1.7, 1.2, 0.0)
			_spawn_barrier_dome(parent, caster_origin, Color(0.38, 0.76, 1.0), Color(0.95, 0.88, 0.45), 1.15, 1.1)
		"warrior_cleave", "warrior_meteor_slash", "warrior_heavy_slash", "warrior_armor_break":
			_spawn_prep_glint(parent, muzzle_pos, skill.accent_color, 0.16)
			_spawn_slash_arc(parent, caster_origin, yaw, skill.accent_color, Color(1.0, 0.85, 0.35), 3.3, 45.0, 0.34)
			_spawn_shockwave_ring(parent, target_pos, skill.accent_color, 3.2, 0.45, 0.10)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 0.9, 0), skill.accent_color, 22, 0.10)
		"warrior_earth_shatter", "warrior_blade_storm", "warrior_judgment":
			var w_anchor := caster_node if caster_node != null and is_instance_valid(caster_node) else parent
			var w_local := Vector3.ZERO if w_anchor == caster_node else caster_origin
			_spawn_whirlwind_vfx(w_anchor, w_local, skill.accent_color, Color(1.0, 0.88, 0.35), 3.6, 0.85)
			_spawn_rune_circle(parent, caster_origin, skill.accent_color, Color(1.0, 0.82, 0.25), 4.2, 1.1, 0.0)
			_spawn_shockwave_ring(parent, caster_origin, skill.accent_color, 4.5, 0.50, 0.08)
			_spawn_shockwave_ring(parent, caster_origin, Color(1.0, 0.85, 0.32), 5.0, 0.55, 0.22)
			_spawn_impact_sparks(parent, caster_origin + Vector3(0, 0.8, 0), skill.accent_color, 30, 0.12)

		# ======================== MAGE ========================
		"mage_bolt":
			_spawn_prep_glint(parent, muzzle_pos, Color(0.32, 0.84, 1.0), 0.14)
			var t_time := travel_time_override if travel_time_override > 0.0 else 0.28
			_spawn_energy_projectile(parent, muzzle_pos, target_pos + Vector3(0, 1.0, 0), Color(0.85, 0.96, 1.0), Color(0.28, 0.72, 1.0), 0.22, t_time, false)
		"mage_fireball":
			_spawn_prep_glint(parent, muzzle_pos, Color(1.0, 0.45, 0.12), 0.20)
			var t_time := travel_time_override if travel_time_override > 0.0 else 0.34
			_spawn_energy_projectile(parent, muzzle_pos, target_pos + Vector3(0, 0.9, 0), Color(1.0, 0.88, 0.42), Color(1.0, 0.28, 0.08), 0.34, t_time, true)
		"mage_arcane_burst":
			_spawn_rune_circle(parent, caster_origin, Color(0.52, 0.32, 1.0), Color(0.35, 0.88, 1.0), 3.6, 0.95, 0.0)
			_spawn_shockwave_ring(parent, caster_origin, Color(0.58, 0.38, 1.0), 3.5, 0.45, 0.08)
			_spawn_shockwave_ring(parent, caster_origin, Color(0.32, 0.88, 1.0), 4.0, 0.50, 0.22)
			_spawn_impact_sparks(parent, caster_origin + Vector3(0, 1.0, 0), Color(0.65, 0.45, 1.0), 24, 0.10)
		"mage_frost_nova":
			_spawn_rune_circle(parent, caster_origin, Color(0.38, 0.92, 1.0), Color(0.90, 0.98, 1.0), 3.8, 1.15, 0.0)
			_spawn_shockwave_ring(parent, caster_origin, Color(0.45, 0.95, 1.0), 4.0, 0.55, 0.06)
			_spawn_frost_crystals(parent, caster_origin, 3.0, 1.05)
		"mage_meteor_storm", "mage_astral_cataclysm":
			_spawn_rune_circle(parent, target_pos, skill.accent_color, Color(1.0, 0.85, 0.35), 4.8, 1.35, 0.0)
			for off in [Vector3.ZERO, Vector3(1.6, 0, 1.2), Vector3(-1.5, 0, -1.1)]:
				_spawn_divine_column(parent, target_pos + off, skill.accent_color, 0.75)
			_spawn_shockwave_ring(parent, target_pos, skill.accent_color, 4.8, 0.55, 0.08)
			_spawn_shockwave_ring(parent, target_pos, Color(1.0, 0.82, 0.32), 5.2, 0.65, 0.24)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 1.0, 0), skill.accent_color, 32, 0.12)
		"mage_blizzard", "mage_thunderstorm", "mage_void_explosion":
			var m_center := caster_origin if skill.kind == "nova" else target_pos
			_spawn_rune_circle(parent, m_center, skill.accent_color, Color.WHITE, 4.5, 1.25, 0.0)
			_spawn_shockwave_ring(parent, m_center, skill.accent_color, 4.6, 0.55, 0.06)
			_spawn_frost_crystals(parent, m_center, 3.6, 1.1)
			_spawn_impact_sparks(parent, m_center + Vector3(0, 1.0, 0), skill.accent_color, 28, 0.10)

		# ======================== ARCHER ========================
		"archer_quick_shot":
			_spawn_prep_glint(parent, muzzle_pos, Color(0.35, 0.95, 0.55), 0.10)
			var t_time := travel_time_override if travel_time_override > 0.0 else 0.22
			_spawn_arrow_projectile(parent, muzzle_pos, target_pos + Vector3(0, 1.0, 0), Color(0.35, 0.95, 0.55), t_time, false)
		"archer_piercing_arrow":
			_spawn_prep_glint(parent, muzzle_pos, Color(0.95, 0.88, 0.32), 0.18)
			var t_time := travel_time_override if travel_time_override > 0.0 else 0.24
			_spawn_arrow_projectile(parent, muzzle_pos, target_pos + Vector3(0, 1.0, 0), Color(0.95, 0.88, 0.32), t_time, true)
		"archer_multi_shot":
			var dist := maxf(caster_origin.distance_to(target_pos), 4.0)
			var t_time := travel_time_override if travel_time_override > 0.0 else 0.24
			for ang in [-14.0, 0.0, 14.0]:
				var dir := flat_dir.rotated(Vector3.UP, deg_to_rad(ang))
				_spawn_arrow_projectile(parent, muzzle_pos, caster_origin + dir * dist + Vector3(0, 1.0, 0), Color(0.32, 0.92, 0.58), t_time, false)
		"archer_evasive_step":
			_spawn_shockwave_ring(parent, caster_origin, Color(0.35, 0.95, 0.60), 2.0, 0.38, 0.0)
			_spawn_shadow_afterimage(parent, caster_origin, yaw, Color(0.35, 0.95, 0.65, 0.45), 0.45)
		"archer_phantom_volley":
			var p_dist := maxf(caster_origin.distance_to(target_pos), 6.0)
			var p_time := travel_time_override if travel_time_override > 0.0 else 0.24
			for ang in [-20.0, -10.0, 0.0, 10.0, 20.0]:
				var dir := flat_dir.rotated(Vector3.UP, deg_to_rad(ang))
				_spawn_arrow_projectile(parent, muzzle_pos, caster_origin + dir * p_dist + Vector3(0, 1.0, 0), skill.accent_color, p_time, ang == 0.0)
		"archer_arrow_rain", "archer_storm_arrows", "archer_celestial_barrage", "archer_explosive_arrow":
			_spawn_rune_circle(parent, target_pos, skill.accent_color, Color(0.95, 0.92, 0.45), 4.4, 1.15, 0.0)
			for off in [Vector3(0.45, 5.5, 0.35), Vector3(1.2, 5.8, 0.9), Vector3(-1.1, 5.4, -0.8)]:
				_spawn_arrow_projectile(parent, target_pos + off, target_pos + Vector3(off.x * 0.4, 0.2, off.z * 0.4), skill.accent_color, 0.26, true)
			_spawn_shockwave_ring(parent, target_pos, skill.accent_color, 4.2, 0.50, 0.18)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 0.8, 0), skill.accent_color, 26, 0.22)

		# ======================== THIEF ========================
		"thief_dagger_strike":
			_spawn_slash_arc(parent, caster_origin, yaw, Color(0.68, 0.28, 1.0), Color(0.92, 0.25, 0.45), 1.9, -28.0, 0.22)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 1.0, 0), Color(0.75, 0.35, 1.0), 12, 0.08)
		"thief_shadow_dash":
			_spawn_smoke_burst(parent, caster_origin, Color(0.35, 0.16, 0.58), 16, 0.55)
			_spawn_shadow_afterimage(parent, caster_origin, yaw, Color(0.45, 0.22, 0.78, 0.55), 0.55)
			_spawn_smoke_burst(parent, target_pos, Color(0.55, 0.24, 0.88), 14, 0.50, 0.14)
		"thief_double_slash":
			_spawn_slash_arc(parent, caster_origin, yaw, Color(0.65, 0.28, 1.0), Color(0.95, 0.32, 0.48), 2.1, -34.0, 0.22)
			_spawn_slash_arc(parent, caster_origin, yaw, Color(0.95, 0.28, 0.45), Color(0.65, 0.32, 1.0), 2.1, 34.0, 0.24, 0.12)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 1.0, 0), Color(0.95, 0.35, 0.55), 16, 0.12)
		"thief_smoke_veil":
			_spawn_rune_circle(parent, caster_origin, Color(0.42, 0.18, 0.68), Color(0.72, 0.35, 0.98), 2.4, 1.0, 0.0)
			_spawn_smoke_burst(parent, caster_origin, Color(0.28, 0.14, 0.42), 26, 1.2)
		"thief_backstab", "thief_phantom_exec", "thief_nightfall":
			_spawn_shadow_afterimage(parent, caster_origin, yaw, Color(0.55, 0.22, 0.88, 0.60), 0.50)
			_spawn_slash_arc(parent, caster_origin, yaw, skill.accent_color, Color(0.95, 0.25, 0.48), 2.6, -38.0, 0.24)
			_spawn_slash_arc(parent, caster_origin, yaw, Color(0.95, 0.25, 0.48), skill.accent_color, 2.6, 38.0, 0.26, 0.10)
			_spawn_smoke_burst(parent, target_pos, Color(0.42, 0.18, 0.68), 18, 0.65, 0.08)
			_spawn_impact_sparks(parent, target_pos + Vector3(0, 1.0, 0), skill.accent_color, 24, 0.10)
		"thief_death_blossom", "thief_crimson_dance", "thief_shadow_clone":
			_spawn_rune_circle(parent, caster_origin, skill.accent_color, Color(0.95, 0.28, 0.45), 3.6, 0.95, 0.0)
			for rot_off in [-40.0, 0.0, 40.0]:
				_spawn_slash_arc(parent, caster_origin, yaw + deg_to_rad(rot_off), skill.accent_color, Color(0.95, 0.28, 0.48), 3.0, rot_off, 0.26)
			_spawn_shockwave_ring(parent, caster_origin, skill.accent_color, 3.8, 0.45, 0.08)
			_spawn_impact_sparks(parent, caster_origin + Vector3(0, 1.0, 0), skill.accent_color, 26, 0.10)

		# ======================== CLERIC ========================
		"cleric_heal":
			_spawn_prep_glint(parent, muzzle_pos, Color(1.0, 0.90, 0.42), 0.16)
			_spawn_rune_circle(parent, caster_origin, Color(1.0, 0.86, 0.32), Color(1.0, 0.98, 0.82), 2.0, 1.1, 0.0)
			_spawn_rising_motes(parent, caster_origin, Color(1.0, 0.90, 0.42), 18, 1.1)
		"cleric_divine_light":
			_spawn_rune_circle(parent, target_pos, Color(1.0, 0.86, 0.32), Color(1.0, 0.98, 0.86), 2.6, 1.1, 0.0)
			_spawn_divine_column(parent, target_pos, Color(1.0, 0.92, 0.55), 1.0)
			_spawn_rising_motes(parent, target_pos, Color(1.0, 0.94, 0.65), 20, 0.95)
		"cleric_holy_protection":
			_spawn_rune_circle(parent, caster_origin, Color(1.0, 0.86, 0.35), Color(0.65, 0.88, 1.0), 1.85, 1.2, 0.0)
			_spawn_barrier_dome(parent, caster_origin, Color(1.0, 0.88, 0.42), Color(1.0, 0.98, 0.88), 1.2, 1.15)
		"cleric_blessing":
			_spawn_rune_circle(parent, caster_origin, Color(1.0, 0.88, 0.38), Color(1.0, 0.98, 0.82), 3.0, 1.25, 0.0)
			_spawn_shockwave_ring(parent, caster_origin, Color(1.0, 0.90, 0.45), 3.0, 0.65, 0.08)
			_spawn_rising_motes(parent, caster_origin, Color(1.0, 0.92, 0.52), 20, 1.15)
			if ResourceLoader.exists(REEBOO_BUFF_GAIN):
				var bg := (load(REEBOO_BUFF_GAIN) as PackedScene).instantiate() as Node3D
				if bg != null:
					bg.position = caster_origin
					parent.add_child(bg)
		"cleric_divine_judgment", "cleric_radiant_nova", "cleric_sanctuary":
			var c_center := caster_origin if skill.kind == "nova" else target_pos
			_spawn_rune_circle(parent, c_center, Color(1.0, 0.88, 0.38), Color(1.0, 0.98, 0.85), 4.6, 1.35, 0.0)
			_spawn_divine_column(parent, c_center, Color(1.0, 0.92, 0.52), 1.15)
			_spawn_shockwave_ring(parent, c_center, Color(1.0, 0.88, 0.40), 4.4, 0.55, 0.10)
			_spawn_rising_motes(parent, c_center, Color(1.0, 0.95, 0.68), 26, 1.05)
		"cleric_seraphic_heal", "cleric_heavens_grace", "cleric_purification":
			_spawn_rune_circle(parent, caster_origin, Color(1.0, 0.90, 0.45), Color(0.75, 0.98, 0.72), 2.8, 1.25, 0.0)
			_spawn_rising_motes(parent, caster_origin, Color(1.0, 0.94, 0.62), 24, 1.2)
			if ResourceLoader.exists(REEBOO_BUFF_GAIN):
				var cbg := (load(REEBOO_BUFF_GAIN) as PackedScene).instantiate() as Node3D
				if cbg != null:
					cbg.position = caster_origin
					parent.add_child(cbg)
		_:
			# Progression-tree skills get a class-colored fallback effect even when they
			# do not have a bespoke signature sequence above.
			var primary := skill.accent_color
			var secondary := skill.secondary_color
			var radius := maxf(skill.radius, 1.5)
			match skill.kind:
				"melee", "aoe_melee":
					_spawn_prep_glint(parent, muzzle_pos, primary, 0.14)
					_spawn_slash_arc(parent, caster_origin, yaw, primary, secondary, maxf(radius, 2.8), -28.0 if skill.kind == "melee" else 15.0, 0.34)
					_spawn_impact_sparks(parent, target_pos + Vector3.UP, primary, 22, 0.08)
					if skill.kind == "aoe_melee":
						_spawn_rune_circle(parent, target_pos, primary, secondary, maxf(radius, 3.6), 0.75, 0.04)
						_spawn_shockwave_ring(parent, target_pos, primary, maxf(radius, 3.8), 0.45, 0.08)
				"projectile", "multi_projectile":
					var flight := travel_time_override if travel_time_override > 0.0 else 0.30
					_spawn_prep_glint(parent, muzzle_pos, primary, 0.15)
					if skill.kind == "multi_projectile":
						for angle in [-12.0, 0.0, 12.0]:
							var dir := flat_dir.rotated(Vector3.UP, deg_to_rad(angle))
							_spawn_energy_projectile(parent, muzzle_pos, caster_origin + dir * skill.range_dist + Vector3.UP, primary, secondary, 0.16, flight, false)
					else:
						_spawn_energy_projectile(parent, muzzle_pos, target_pos + Vector3.UP, primary, secondary, 0.22, flight, true)
				"target_aoe", "nova":
					var vfx_center := caster_origin if skill.kind == "nova" else target_pos
					var vfx_rad := maxf(radius, 4.2)
					_spawn_prep_glint(parent, muzzle_pos, primary, 0.16)
					_spawn_rune_circle(parent, vfx_center, primary, secondary, vfx_rad, 1.15, 0.0)
					_spawn_shockwave_ring(parent, vfx_center, primary, vfx_rad, 0.45, 0.06)
					_spawn_shockwave_ring(parent, vfx_center, secondary, vfx_rad * 1.15, 0.55, 0.18)
					if skill.kind == "target_aoe":
						_spawn_divine_column(parent, vfx_center, primary, 0.85)
					_spawn_impact_sparks(parent, vfx_center + Vector3.UP, primary, 28, 0.10)
				"dash":
					_spawn_shockwave_ring(parent, caster_origin, primary, 2.4, 0.38, 0.0)
					_spawn_shadow_afterimage(parent, caster_origin, yaw, Color(primary.r, primary.g, primary.b, 0.5), 0.45)
				"heal", "buff", "resurrect":
					_spawn_rune_circle(parent, caster_origin, primary, secondary, radius * 1.6, 1.1, 0.0)
					_spawn_rising_motes(parent, caster_origin, primary, 20, 1.0)
				_:
					_spawn_rune_circle(parent, target_pos, primary, secondary, radius * 1.8, 0.9, 0.0)
					_spawn_impact_sparks(parent, target_pos + Vector3.UP, primary, 16, 0.1)


static func _ensure_resources() -> void:
	if _s_wave == null and ResourceLoader.exists(SHADER_WAVE):
		_s_wave = load(SHADER_WAVE) as Shader
	if _s_rune == null and ResourceLoader.exists(SHADER_RUNE):
		_s_rune = load(SHADER_RUNE) as Shader
	if _s_proj == null and ResourceLoader.exists(SHADER_PROJ):
		_s_proj = load(SHADER_PROJ) as Shader
	if _noise == null and ResourceLoader.exists(NOISE_TEX):
		_noise = load(NOISE_TEX) as Texture2D


static func _flat_dir(a: Vector3, b: Vector3) -> Vector3:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return Vector3.FORWARD if d.length_squared() < 0.0001 else d.normalized()


static func _spawn_prep_glint(parent: Node3D, pos: Vector3, col: Color, dur: float) -> void:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	m.mesh = sph
	m.position = pos
	var mat := ShaderMaterial.new()
	mat.shader = _s_proj
	mat.set_shader_parameter("core_color", Color.WHITE)
	mat.set_shader_parameter("glow_color", col)
	mat.set_shader_parameter("intensity", 1.8)
	m.material_override = mat
	parent.add_child(m)

	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 1.4, dur * 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "scale", Vector3.ONE * 0.05, dur * 0.5)
	tw.tween_callback(m.queue_free)


static func _spawn_slash_arc(
	parent: Node3D,
	origin: Vector3,
	yaw: float,
	primary: Color,
	secondary: Color,
	radius: float,
	roll_deg: float,
	dur: float,
	delay: float = 0.0
) -> void:
	var holder := Node3D.new()
	holder.position = origin + Vector3(0.0, 1.05, 0.0)
	holder.rotation.y = yaw
	holder.rotation.z = deg_to_rad(roll_deg)
	holder.visible = delay <= 0.0
	parent.add_child(holder)

	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.52
	torus.outer_radius = radius * 0.72
	torus.rings = 28
	torus.ring_segments = 4
	arc.mesh = torus
	arc.scale = Vector3(1.0, 0.14, 0.88)
	arc.position = Vector3(0.0, 0.0, radius * 0.28)
	arc.rotation.y = deg_to_rad(-55.0)

	var mat := ShaderMaterial.new()
	mat.shader = _s_wave
	if _noise != null:
		mat.set_shader_parameter("noise_texture", _noise)
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", 1.85)
	mat.set_shader_parameter("alpha_scale", 0.92)
	arc.material_override = mat
	holder.add_child(arc)

	var tw := holder.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: holder.visible = true)
	tw.tween_property(arc, "rotation:y", deg_to_rad(65.0), dur).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(arc, "scale", Vector3(1.28, 0.14, 1.12), dur)
	tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_scale", v), 0.92, 0.0, dur)
	tw.tween_callback(holder.queue_free)


static func _spawn_rune_circle(
	parent: Node3D,
	pos: Vector3,
	primary: Color,
	secondary: Color,
	diameter: float,
	dur: float,
	delay: float
) -> void:
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(diameter, diameter)
	disc.mesh = quad
	disc.position = pos + Vector3(0.0, 0.06, 0.0)
	disc.rotation.x = -PI * 0.5
	disc.scale = Vector3.ONE * 0.25
	disc.visible = delay <= 0.0

	var mat := ShaderMaterial.new()
	mat.shader = _s_rune
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", 1.5)
	mat.set_shader_parameter("alpha_scale", 0.88)
	disc.material_override = mat
	parent.add_child(disc)

	var tw := disc.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: disc.visible = true)
	tw.tween_property(disc, "scale", Vector3.ONE, minf(0.24, dur * 0.35)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(dur - 0.50, 0.15))
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_scale", v), 0.88, 0.0, 0.32)
	tw.tween_callback(disc.queue_free)


static func _spawn_shockwave_ring(parent: Node3D, pos: Vector3, col: Color, max_radius: float, dur: float, delay: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = max_radius * 0.42
	torus.outer_radius = max_radius * 0.52
	torus.rings = 28
	torus.ring_segments = 4
	ring.mesh = torus
	ring.position = pos + Vector3(0.0, 0.09, 0.0)
	ring.scale = Vector3(0.15, 0.25, 0.15)
	ring.visible = delay <= 0.0

	var mat := ShaderMaterial.new()
	mat.shader = _s_wave
	if _noise != null:
		mat.set_shader_parameter("noise_texture", _noise)
	mat.set_shader_parameter("primary_color", col)
	mat.set_shader_parameter("secondary_color", Color.WHITE)
	mat.set_shader_parameter("intensity", 1.7)
	mat.set_shader_parameter("alpha_scale", 0.90)
	ring.material_override = mat
	parent.add_child(ring)

	var tw := ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: ring.visible = true)
	tw.tween_property(ring, "scale", Vector3(1.15, 0.25, 1.15), dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_scale", v), 0.90, 0.0, dur)
	tw.tween_callback(ring.queue_free)


static func _spawn_whirlwind_vfx(parent: Node3D, local_pos: Vector3, primary: Color, secondary: Color, radius: float, dur: float) -> void:
	var holder := Node3D.new()
	holder.position = local_pos + Vector3(0.0, 0.95, 0.0)
	parent.add_child(holder)

	for i in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * (0.45 + 0.15 * float(i))
		torus.outer_radius = radius * (0.58 + 0.15 * float(i))
		torus.rings = 28
		torus.ring_segments = 4
		ring.mesh = torus
		ring.scale = Vector3(1.0, 0.22, 1.0)
		ring.rotation.x = deg_to_rad(12.0 if i == 0 else -14.0)
		var mat := ShaderMaterial.new()
		mat.shader = _s_wave
		if _noise != null:
			mat.set_shader_parameter("noise_texture", _noise)
		mat.set_shader_parameter("primary_color", primary if i == 0 else secondary)
		mat.set_shader_parameter("secondary_color", secondary)
		mat.set_shader_parameter("intensity", 1.75)
		ring.material_override = mat
		holder.add_child(ring)

	var gpu := _make_particles(22, primary, Vector3(0, 0.4, 0), radius * 0.6, 0.55, 0.14)
	holder.add_child(gpu)
	gpu.emitting = true

	var tw := holder.create_tween()
	tw.tween_property(holder, "rotation:y", TAU * 2.2, dur)
	tw.tween_callback(holder.queue_free)


static func _spawn_barrier_dome(parent: Node3D, pos: Vector3, primary: Color, secondary: Color, radius: float, dur: float) -> void:
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 1.85
	dome.mesh = sph
	dome.position = pos + Vector3(0.0, 1.0, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _s_wave
	if _noise != null:
		mat.set_shader_parameter("noise_texture", _noise)
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", 1.35)
	mat.set_shader_parameter("alpha_scale", 0.55)
	mat.set_shader_parameter("fresnel_power", 2.2)
	dome.material_override = mat
	parent.add_child(dome)

	var tw := dome.create_tween()
	tw.tween_property(dome, "scale", Vector3.ONE * 1.06, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(dur - 0.5, 0.2))
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_scale", v), 0.55, 0.0, 0.30)
	tw.tween_callback(dome.queue_free)


static func _spawn_energy_projectile(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	core_col: Color,
	glow_col: Color,
	radius: float,
	travel_sec: float,
	is_fireball: bool
) -> void:
	var proj := Node3D.new()
	proj.position = start_pos
	parent.add_child(proj)

	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	orb.mesh = sph
	var mat := ShaderMaterial.new()
	mat.shader = _s_proj
	if _noise != null:
		mat.set_shader_parameter("noise_texture", _noise)
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("glow_color", glow_col)
	mat.set_shader_parameter("intensity", 2.0)
	orb.material_override = mat
	proj.add_child(orb)

	var trail := _make_particles(18 if is_fireball else 12, glow_col, Vector3.ZERO, radius * 0.65, 0.35, radius * 0.55)
	trail.local_coords = false
	proj.add_child(trail)
	trail.emitting = true

	var tw := proj.create_tween()
	tw.tween_property(proj, "position", end_pos, travel_sec)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			if is_fireball:
				_spawn_shockwave_ring(parent, Vector3(end_pos.x, 0.0, end_pos.z), glow_col, 2.8, 0.45, 0.0)
				_spawn_rune_circle(parent, Vector3(end_pos.x, 0.0, end_pos.z), glow_col, core_col, 2.4, 0.65, 0.0)
			_spawn_impact_sparks(parent, end_pos, glow_col, 22 if is_fireball else 14, 0.0)
		trail.emitting = false
		orb.visible = false
	)
	tw.tween_interval(0.45)
	tw.tween_callback(proj.queue_free)


static func _spawn_arrow_projectile(parent: Node3D, start_pos: Vector3, end_pos: Vector3, col: Color, travel_sec: float, is_piercing: bool) -> void:
	var arrow := Node3D.new()
	arrow.position = start_pos
	parent.add_child(arrow)
	if start_pos.distance_squared_to(end_pos) > 0.001:
		arrow.look_at(end_pos, Vector3.UP)

	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04 if is_piercing else 0.025
	cyl.bottom_radius = 0.04 if is_piercing else 0.025
	cyl.height = 1.25 if is_piercing else 0.85
	shaft.mesh = cyl
	shaft.rotation.x = PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	shaft.material_override = mat
	arrow.add_child(shaft)

	var trail := _make_particles(14 if is_piercing else 8, col, Vector3.ZERO, 0.08, 0.30, 0.08)
	trail.local_coords = false
	arrow.add_child(trail)
	trail.emitting = true

	var tw := arrow.create_tween()
	tw.tween_property(arrow, "position", end_pos, travel_sec)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			_spawn_impact_sparks(parent, end_pos, col, 16 if is_piercing else 10, 0.0)
			if is_piercing:
				_spawn_shockwave_ring(parent, Vector3(end_pos.x, 0.0, end_pos.z), col, 1.8, 0.35, 0.0)
		trail.emitting = false
		shaft.visible = false
	)
	tw.tween_interval(0.35)
	tw.tween_callback(arrow.queue_free)


static func _spawn_frost_crystals(parent: Node3D, origin: Vector3, radius: float, dur: float) -> void:
	var holder := Node3D.new()
	holder.position = origin
	parent.add_child(holder)

	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.75, 0.96, 1.0, 0.90)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.emission_enabled = true
	cmat.emission = Color(0.35, 0.90, 1.0)
	cmat.emission_energy_multiplier = 1.4

	for i in 8:
		var ang := (TAU / 8.0) * float(i)
		var crystal := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.36, 0.95, 0.36)
		crystal.mesh = prism
		crystal.material_override = cmat
		crystal.position = Vector3(cos(ang) * radius * 0.65, 0.42, sin(ang) * radius * 0.65)
		crystal.rotation = Vector3(deg_to_rad(14.0), -ang, deg_to_rad(10.0))
		crystal.scale = Vector3(1.0, 0.1, 1.0)
		holder.add_child(crystal)
		var twc := crystal.create_tween()
		twc.tween_property(crystal, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var tw := holder.create_tween()
	tw.tween_interval(dur * 0.65)
	tw.tween_property(holder, "scale", Vector3(1.0, 0.05, 1.0), dur * 0.35)
	tw.tween_callback(holder.queue_free)


static func _spawn_divine_column(parent: Node3D, pos: Vector3, col: Color, dur: float) -> void:
	var col_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.65
	cyl.bottom_radius = 0.85
	cyl.height = 7.5
	col_mesh.mesh = cyl
	col_mesh.position = pos + Vector3(0.0, 3.75, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _s_wave
	if _noise != null:
		mat.set_shader_parameter("noise_texture", _noise)
	mat.set_shader_parameter("primary_color", col)
	mat.set_shader_parameter("secondary_color", Color.WHITE)
	mat.set_shader_parameter("intensity", 1.8)
	mat.set_shader_parameter("alpha_scale", 0.72)
	col_mesh.material_override = mat
	parent.add_child(col_mesh)

	var tw := col_mesh.create_tween()
	tw.tween_property(col_mesh, "scale", Vector3(1.15, 1.0, 1.15), 0.25)
	tw.tween_interval(maxf(dur - 0.55, 0.2))
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_scale", v), 0.72, 0.0, 0.32)
	tw.tween_callback(col_mesh.queue_free)


static func _spawn_shadow_afterimage(parent: Node3D, pos: Vector3, yaw: float, col: Color, dur: float) -> void:
	var ghost := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.45
	ghost.mesh = cap
	ghost.position = pos + Vector3(0.0, 0.85, 0.0)
	ghost.rotation.y = yaw
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	ghost.material_override = mat
	parent.add_child(ghost)

	var tw := ghost.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.tween_callback(ghost.queue_free)


static func _spawn_impact_sparks(parent: Node3D, pos: Vector3, col: Color, count: int, delay: float) -> void:
	var p := _make_particles(count, col, Vector3(0, 1, 0), 0.18, 0.45, 0.14)
	p.one_shot = true
	p.explosiveness = 0.92
	p.position = pos
	parent.add_child(p)
	var tw := p.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void: p.emitting = true)
	tw.tween_interval(0.75)
	tw.tween_callback(p.queue_free)


static func _spawn_smoke_burst(parent: Node3D, pos: Vector3, col: Color, count: int, dur: float, delay: float = 0.0) -> void:
	var p := _make_particles(count, col, Vector3(0, 0.5, 0), 0.65, dur * 0.75, 0.38)
	p.one_shot = true
	p.explosiveness = 0.80
	p.position = pos + Vector3(0.0, 0.45, 0.0)
	parent.add_child(p)
	var tw := p.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void: p.emitting = true)
	tw.tween_interval(dur + 0.3)
	tw.tween_callback(p.queue_free)


static func _spawn_rising_motes(parent: Node3D, pos: Vector3, col: Color, count: int, dur: float) -> void:
	var p := _make_particles(count, col, Vector3(0, 1.0, 0), 0.75, dur * 0.85, 0.16)
	p.one_shot = true
	p.explosiveness = 0.35
	p.position = pos + Vector3(0.0, 0.35, 0.0)
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(dur + 0.3)
	tw.tween_callback(p.queue_free)


static func _make_particles(count: int, col: Color, dir: Vector3, radius: float, lifetime: float, quad_size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = lifetime
	p.local_coords = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = radius
	proc.direction = dir if dir.length_squared() > 0.01 else Vector3(0, 1, 0)
	proc.spread = 80.0
	proc.initial_velocity_min = 0.9
	proc.initial_velocity_max = 2.6
	proc.gravity = Vector3(0, -1.2, 0) if dir.y > 0.5 else Vector3(0, 0.3, 0)
	p.process_material = proc

	var qkey := "%s_%.2f" % [col.to_html(), quad_size]
	if not _quad_cache.has(qkey):
		var q := QuadMesh.new()
		q.size = Vector2(quad_size, quad_size)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		if _noise != null:
			mat.albedo_texture = _noise
		mat.albedo_color = Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.9)
		q.material = mat
		_quad_cache[qkey] = q

	p.draw_pass_1 = _quad_cache[qkey] as QuadMesh
	return p
