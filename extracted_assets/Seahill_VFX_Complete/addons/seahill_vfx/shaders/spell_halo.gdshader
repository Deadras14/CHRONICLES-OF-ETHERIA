// Rough impact halo: noisy edges and an uneven, briefly flickering trace.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 spell_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.0;

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x) / 6.2831853 + 0.5;
	float roughness = noise1(angle * 46.0 + TIME * 2.0);
	float broad_wobble = noise1(angle * 13.0 - TIME * 0.8);
	float ring_radius = 0.72 + (broad_wobble - 0.5) * 0.09
		+ sin(angle * 37.0 + TIME * 1.7) * 0.012;
	float edge_distance = abs(radius - ring_radius);
	float bright_trace = 1.0 - smoothstep(0.018, 0.055, edge_distance);
	float soft_fuzz = exp(-edge_distance * 29.0);
	float broken_light = 0.38 + roughness * 0.62;
	float energy = (bright_trace * 0.62 + soft_fuzz * 0.34) * broken_light;
	float alpha = energy * opacity;
	ALBEDO = spell_color.rgb * (0.45 + roughness * 0.55);
	EMISSION = spell_color.rgb * energy * 1.35;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
