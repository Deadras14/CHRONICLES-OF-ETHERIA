shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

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
	float revealed = 1.0 - smoothstep(progress - 0.06, progress + 0.02, along);
	float wake = 1.0 - smoothstep(0.12, 0.72, progress - along);
	float turbulence = noise2(vec2(along * 34.0 - TIME * 3.2, UV.y * 8.0));
	float ragged = 0.5 + turbulence * 0.5;
	float edge = 1.0 - smoothstep(0.45, 1.0, across + (ragged - 0.5) * 0.25);
	float core = 1.0 - smoothstep(0.04, 0.42, across);
	float alpha = revealed * wake * edge * (0.38 + core * 0.62) * opacity;
	ALBEDO = mix(vec3(0.18, 0.48, 0.015), vec3(0.75, 1.0, 0.08), core);
	EMISSION = mix(vec3(0.13, 0.42, 0.015), vec3(0.8, 1.0, 0.12), core) * (1.2 + ragged * 1.5);
	ALPHA = alpha;
}
