shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.36);
uniform float phase = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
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
	float field = noise2(vec2(UV.x * 8.0 - TIME * 0.22 + phase, UV.y * 5.0 + TIME * 0.12));
	float edge = 1.0 - smoothstep(0.56, 1.0, across + (field - 0.5) * 0.18);
	float filament = pow(max(sin(UV.x * 22.0 - TIME * 1.2 + phase + field * 1.5), 0.0), 16.0);
	float flowing_light = 0.5 + 0.5 * sin(UV.x * 7.0 - TIME * 1.1 + phase);
	float reveal_mask = smoothstep(0.0, 0.22, reveal - UV.x);
	vec3 color = tint * (0.52 + field * 0.32 + flowing_light * 0.18);
	color += vec3(1.0, 0.9, 0.62) * (filament * 1.5 + edge * 0.8);
	ALBEDO = color;
	EMISSION = color * (0.85 + filament * 1.8 + edge * 1.3);
	ALPHA = edge * reveal_mask * opacity * (0.16 + flowing_light * 0.18 + filament * 0.38);
}
