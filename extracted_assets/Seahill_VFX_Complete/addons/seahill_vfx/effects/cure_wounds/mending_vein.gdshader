shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.35);
uniform float lane = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.72;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float grain = noise2(vec2(along * 42.0 - TIME * 1.2, UV.y * 8.0 + lane));
	float reveal = 1.0 - smoothstep(progress - 0.12, progress + 0.03, along);
	float edge = 1.0 - smoothstep(0.28, 1.0, across + (grain - 0.5) * 0.22);
	float core = 1.0 - smoothstep(0.02, 0.4, across);
	ALBEDO = tint * (0.72 + core * 0.45 + grain * 0.18);
	EMISSION = tint * (0.85 + core * 1.5 + grain * 0.3);
	ALPHA = reveal * edge * (0.28 + core * 0.72) * opacity;
}
