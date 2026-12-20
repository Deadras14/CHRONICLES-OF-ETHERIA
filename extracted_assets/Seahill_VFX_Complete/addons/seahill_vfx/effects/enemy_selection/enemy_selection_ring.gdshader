shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.075, 0.045, 1.0);
uniform float opacity = 0.88;
uniform float highlight_angle = 0.0;
uniform float pulse_phase = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring_radius = 0.72 + 0.012 * sin(pulse_phase);
	float ring_width = 0.018;
	float ring_edge = 1.0 - smoothstep(ring_width, ring_width + 0.012, abs(r - ring_radius));

	float sector_size = TAU / 12.0;
	float sector_pos = fract((a + PI) / TAU * 12.0);
	float sector_angle = mod(a + sector_size * 0.5, sector_size) - sector_size * 0.5;
	float segment_variation = 0.78 + 0.12 * sin(floor((a + PI) / sector_size) * 4.7);
	float arc_gate = smoothstep(0.045, 0.12, sector_pos) * (1.0 - smoothstep(segment_variation - 0.06, segment_variation + 0.015, sector_pos));
	float arc = ring_edge * arc_gate;

	float angular_delta = abs(atan(sin(a - highlight_angle), cos(a - highlight_angle)));
	float traveling_glint = exp(-angular_delta * 15.0) * ring_edge;
	float radial_glow = exp(-abs(r - ring_radius) * 30.0) * 0.13;
	float inner_echo = (1.0 - smoothstep(0.008, 0.022, abs(r - (ring_radius - 0.055)))) * 0.12;

	float rune_x = sin(sector_angle) * r;
	float rune_y = r - (ring_radius + 0.105);
	float rune_d = abs(rune_x) / 0.043 + abs(rune_y) / 0.067;
	float runes = (1.0 - smoothstep(0.82, 1.18, rune_d)) * smoothstep(0.05, 0.18, sector_pos);
	float ember_breath = 0.86 + 0.14 * sin(pulse_phase * 1.7 + a * 2.0);
	float alpha = (arc * 0.76 + traveling_glint * 0.85 + radial_glow + inner_echo + runes * 0.82) * ember_breath * opacity;
	float hot = clamp(traveling_glint * 0.72 + runes * 0.26, 0.0, 0.85);
	vec3 colour = mix(tint.rgb, vec3(1.0, 0.48, 0.22), hot);
	ALBEDO = colour;
	EMISSION = colour * (0.55 + traveling_glint * 1.9 + runes * 0.65);
	ALPHA = clamp(alpha, 0.0, 0.95);
}
