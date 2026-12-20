shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.48);
uniform float phase = 0.0;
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
	float grain = noise2(vec2(along * 31.0 - TIME * 1.3 + phase, UV.y * 8.0));
	float reveal = 1.0 - smoothstep(progress - 0.12, progress + 0.025, along);
	float fray = noise2(vec2(along * 22.0 + phase, UV.y * 13.0 + TIME * 0.2));
	float edge = 1.0 - smoothstep(0.28, 1.0, across + (fray - 0.5) * 0.24);
	float core = 1.0 - smoothstep(0.015, 0.38, across);
	float filament = pow(max(sin(along * 38.0 - TIME * 2.4 + phase + grain), 0.0), 9.0);
	ALBEDO = tint * (0.72 + core * 0.48 + grain * 0.14);
	EMISSION = tint * (0.9 + core * 1.8 + filament * 1.15);
	ALPHA = reveal * edge * opacity * (0.2 + core * 0.7 + filament * 0.22);
}
