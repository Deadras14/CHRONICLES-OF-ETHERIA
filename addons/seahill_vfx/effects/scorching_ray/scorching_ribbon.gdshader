shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.48, 0.08);
uniform float seed = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0,0.0)), f.x), mix(hash21(i + vec2(0.0,1.0)), hash21(i + vec2(1.0,1.0)), f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float flame_noise = noise2(vec2(along * 31.0 - TIME * 1.7 + seed, UV.y * 8.0 + seed * 0.3));
	float reveal = 1.0 - smoothstep(progress - 0.13, progress + 0.025, along);
	float tail = exp(-max(progress - along,0.0) * 5.4);
	float width_mask = 1.0 - smoothstep(0.18,1.0,across + (flame_noise - 0.5) * 0.32);
	float core = 1.0 - smoothstep(0.015,0.4,across);
	float torn_edge = 0.5 + 0.5 * sin(along * 42.0 - TIME * 3.0 + flame_noise * 4.0 + seed);
	float filament = pow(max(sin(along * 35.0 - TIME * 2.4 + seed + flame_noise),0.0),8.0);
	vec3 hot = mix(tint,vec3(1.0,0.92,0.55),core * 0.82);
	hot *= 0.72 + flame_noise * 0.25 + torn_edge * 0.12;
	ALBEDO = hot;
	EMISSION = hot * (0.9 + core * 1.75 + filament * 0.9);
	ALPHA = reveal * tail * width_mask * opacity * (0.24 + core * 0.68 + filament * 0.24);
}
