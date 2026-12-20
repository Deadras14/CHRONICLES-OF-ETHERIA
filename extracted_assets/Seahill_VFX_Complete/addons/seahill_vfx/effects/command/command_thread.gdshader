shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.66, 0.18);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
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
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float n = noise2(vec2(along * 34.0 - TIME * 2.0, UV.y * 10.0));
	float reveal = 1.0 - smoothstep(progress - 0.13, progress + 0.025, along);
	float filament = 1.0 - smoothstep(0.25, 1.0, across + (n - 0.5) * 0.35);
	float syllable = 0.55 + 0.45 * sin(along * 58.0 - TIME * 6.0 + n * 2.0);
	float edge = pow(max(1.0 - across, 0.0), 3.0);
	vec3 color = mix(tint * (0.65 + n * 0.35), vec3(1.0, 0.92, 0.62), edge * 0.85);
	ALBEDO = color;
	EMISSION = color * (1.5 + edge * 2.4);
	ALPHA = reveal * filament * (0.12 + syllable * 0.34 + edge * 0.28) * opacity;
}
