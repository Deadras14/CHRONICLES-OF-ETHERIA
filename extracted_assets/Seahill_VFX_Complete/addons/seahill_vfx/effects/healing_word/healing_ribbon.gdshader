shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.45);
uniform float lane = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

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
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float revealed = 1.0 - smoothstep(progress - 0.1, progress + 0.035, along);
	float age = max(progress - along, 0.0);
	float shimmer = noise2(vec2(along * 28.0 - TIME * 1.5, UV.y * 7.0 + lane));
	float wake_edge = noise2(vec2(along * 41.0 + lane * 7.0, TIME * 0.22 + UV.y * 5.0));
	float dissolve_noise = noise2(vec2(along * 53.0 - TIME * 0.35 + lane * 9.0, UV.y * 11.0));
	float wake = 1.0 - smoothstep(0.07 + wake_edge * 0.08, 0.43 + wake_edge * 0.12, age);
	float breakup = smoothstep(0.12, 0.64, dissolve_noise + (0.48 - age) * 0.34);
	float soft_edge = 1.0 - smoothstep(0.24, 1.0, across + (shimmer - 0.5) * 0.24 + (wake_edge - 0.5) * 0.14);
	float core = 1.0 - smoothstep(0.02, 0.38, across);
	float alpha = revealed * wake * soft_edge * (0.2 + core * 0.8) * mix(0.18, 1.0, breakup) * opacity;
	ALBEDO = tint * (0.75 + core * 0.38 + shimmer * 0.18);
	EMISSION = tint * (0.75 + core * 1.05 + shimmer * 0.42);
	ALPHA = alpha;
}
