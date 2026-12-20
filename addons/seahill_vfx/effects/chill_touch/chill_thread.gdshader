shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.48, 0.22, 0.9);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;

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
	float n = noise2(vec2(along * 30.0 - TIME * 1.6 + phase, UV.y * 8.0));
	float reveal = 1.0 - smoothstep(progress - 0.1, progress + 0.045, along);
	float filament = 1.0 - smoothstep(0.15, 0.95, across + (n - 0.5) * 0.28);
	float flicker = 0.72 + 0.28 * sin(TIME * 14.0 + along * 28.0 + phase);
	float glint = pow(max(sin(along * 42.0 - TIME * 4.0 + phase + n), 0.0), 12.0);
	float gaps = smoothstep(0.08, 0.7, abs(sin(along * 33.0 + phase + TIME * 0.8)));
	vec3 color = tint * (0.55 + n * 0.45 + flicker * 0.25) + vec3(0.72, 0.6, 1.0) * glint;
	ALBEDO = color;
	EMISSION = color * (1.0 + glint * 2.0);
	ALPHA = reveal * filament * (0.22 + gaps * 0.78) * opacity * (0.22 + flicker * 0.24 + glint * 0.5);
}
