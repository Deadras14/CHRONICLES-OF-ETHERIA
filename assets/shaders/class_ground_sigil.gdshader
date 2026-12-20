shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 primary_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.45, 0.78, 1.0, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform float spin_speed : hint_range(-4.0, 4.0) = 0.6;
uniform int sigil_style : hint_range(0, 4) = 0; // 0=Warrior, 1=Mage, 2=Archer, 3=Thief, 4=Cleric

float ring_band(float r, float center, float width) {
	return smoothstep(width, 0.0, abs(r - center));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);

	float outer_fade = smoothstep(1.0, 0.82, r);
	float t = TIME * spin_speed;

	// Outer & inner precision rings
	float outer_ring = ring_band(r, 0.86, 0.032) + ring_band(r, 0.74, 0.020) * 0.7;
	float mid_ring = ring_band(r, 0.56, 0.024);
	float inner_ring = ring_band(r, 0.32, 0.018) * 0.8;

	// Class-specific rotating rune / geometric segments
	float runes = 0.0;
	if (sigil_style == 0) {
		// Warrior: 8 bold crest notches + 4 cardinal spikes
		float notches = smoothstep(0.45, 0.85, cos((a + t) * 8.0)) * ring_band(r, 0.80, 0.055);
		float spikes = smoothstep(0.88, 0.98, cos((a - t * 0.5) * 4.0)) * smoothstep(0.28, 0.72, r) * smoothstep(0.82, 0.68, r);
		runes = notches + spikes * 0.85;
	} else if (sigil_style == 1) {
		// Mage: 12 arcane rune ticks + 6-point hexagram star
		float ticks = smoothstep(0.55, 0.90, cos((a + t * 1.2) * 12.0)) * ring_band(r, 0.80, 0.048);
		float hex = ring_band(r, 0.44 + 0.14 * cos((a - t) * 6.0), 0.022);
		runes = ticks + hex;
	} else if (sigil_style == 2) {
		// Archer: 6 sweeping wind arcs + precision crosshairs
		float arcs = smoothstep(0.35, 0.82, sin((a + t * 1.3) * 6.0 + r * 4.0)) * ring_band(r, 0.68, 0.07);
		float ticks = smoothstep(0.92, 0.99, abs(cos((a - t * 0.4) * 2.0))) * ring_band(r, 0.84, 0.08);
		runes = arcs * 0.8 + ticks;
	} else if (sigil_style == 3) {
		// Thief: twisted shadow crescent ripples
		float swirl = smoothstep(0.40, 0.88, sin((a + t * 1.8) * 5.0 - r * 7.0)) * ring_band(r, 0.64, 0.14);
		float daggers = smoothstep(0.90, 0.99, cos((a - t) * 4.0)) * ring_band(r, 0.46, 0.09);
		runes = swirl * 0.75 + daggers;
	} else {
		// Cleric: 8 radiant blessing petals + soft inner cross
		float petals = smoothstep(0.35, 0.85, cos((a + t * 0.8) * 8.0)) * ring_band(r, 0.79, 0.06);
		float cross_motif = smoothstep(0.92, 0.995, abs(cos((a - t * 0.4) * 2.0))) * smoothstep(0.08, 0.54, r) * smoothstep(0.60, 0.48, r);
		runes = petals + cross_motif * 0.8;
	}

	float glow_core = exp(-r * 3.8) * 0.32;
	float mask = clamp(outer_ring + mid_ring + inner_ring + runes + glow_core, 0.0, 1.35) * outer_fade;

	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(runes * 0.65 + (1.0 - r) * 0.25, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(mask * alpha_mult, 0.0, 1.0);
}
