shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float phase = 0.0;
uniform float pulse = 0.0;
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
	float across = abs(UV.y - 0.5) * 2.0;
	float pulse_distance = abs(fract(UV.x * 2.0 - pulse + phase * 0.1) - 0.5);
	float traveling_glint = 1.0 - smoothstep(0.025, 0.2, pulse_distance);
	float grain = noise2(vec2(UV.x * 46.0 - TIME * 0.5, UV.y * 9.0 + phase));
	float soft_edge = 1.0 - smoothstep(0.32, 1.0, across + (grain - 0.5) * 0.16);
	float core = 1.0 - smoothstep(0.05, 0.48, across);
	float shimmer = 0.72 + 0.18 * sin(TIME * 3.2 + phase + UV.x * 18.0) + traveling_glint * 0.6;
	ALBEDO = tint.rgb * shimmer;
	EMISSION = tint.rgb * (1.3 + core * 2.4 + traveling_glint * 2.8);
	ALPHA = soft_edge * (0.3 + core * 0.64 + traveling_glint * 0.5) * opacity * tint.a;
}
