shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec2 impact = vec2(0.78, 0.53);
uniform float age : hint_range(0.0, 2.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = (UV - vec2(0.5)) * vec2(2.0, 1.75);
	float radial = length(q);
	float edge_noise = noise2(UV * 19.0) * 0.045;
	float rim = 1.0 - smoothstep(0.82, 0.96 + edge_noise, radial);
	float edge_glow = smoothstep(0.68, 0.86, radial) * rim;
	vec2 from_impact = (UV - impact) * vec2(1.0, 1.15);
	float distance_to_impact = length(from_impact);
	float angle = atan(from_impact.y, from_impact.x);
	float fracture_noise = noise2(vec2(angle * 5.4, floor(distance_to_impact * 22.0)));
	float crack_angle = abs(sin(angle * 13.0 + fracture_noise * 1.2 + sin(angle * 4.0) * 0.4));
	float crack = (1.0 - smoothstep(0.025, 0.12, crack_angle)) * step(0.06, distance_to_impact) * (1.0 - smoothstep(0.52, 0.9, distance_to_impact));
	float ring_radius = max(age - 0.12, 0.0) * 1.35;
	float ripple = exp(-abs(distance_to_impact - ring_radius) * 42.0) * (1.0 - smoothstep(0.72, 1.05, age));
	float impact_flash = exp(-distance_to_impact * 18.0) * (1.0 - smoothstep(0.16, 0.46, age));
	float facets = 0.5 + 0.5 * sin(UV.x * 24.0 + UV.y * 13.0 + noise2(UV * 9.0) * 3.0);
	vec3 sapphire = vec3(0.16, 0.52, 0.78);
	vec3 ice = vec3(0.58, 0.88, 1.0);
	vec3 gold = vec3(1.0, 0.83, 0.48);
	vec3 color = mix(sapphire, ice, edge_glow * 0.8 + facets * 0.22);
	color = mix(color, gold, clamp(crack * 0.72 + impact_flash, 0.0, 1.0));
	color += ice * ripple * 1.4;
	ALBEDO = color;
	EMISSION = color * (0.55 + edge_glow * 1.7 + crack * 1.1 + ripple * 1.5 + impact_flash * 2.0);
	ALPHA = rim * opacity * (0.18 + edge_glow * 0.5 + facets * 0.13 + crack * 0.42 + ripple * 0.34 + impact_flash * 0.5);
}
