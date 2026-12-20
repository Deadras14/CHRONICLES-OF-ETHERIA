shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.83, 0.42);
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
	float grain = noise2(vec2(along * 38.0 - TIME * 1.4 + phase, UV.y * 9.0));
	float head = smoothstep(progress - 0.2, progress, along);
	float wake = exp(-max(progress - along, 0.0) * 4.2);
	float cap = 1.0 - smoothstep(progress, progress + 0.035, along);
	float edge = 1.0 - smoothstep(0.22, 1.0, across + (grain - 0.5) * 0.18);
	float core = 1.0 - smoothstep(0.015, 0.36, across);
	float filament = pow(max(sin(along * 34.0 - TIME * 2.3 + phase + grain),0.0),9.0);
	ALBEDO = tint * (0.68 + core * 0.6 + grain * 0.16);
	EMISSION = tint * (0.95 + core * 1.8 + filament * 1.15);
	ALPHA = head * wake * cap * edge * opacity * (0.22 + core * 0.72 + filament * 0.2);
}
