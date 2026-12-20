shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.4);
uniform float seed = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.42;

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
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float broad = noise2(p * 2.2 + vec2(seed, TIME * 0.12));
	float detail = noise2(p * 5.4 + vec2(seed * 1.7, -TIME * 0.18));
	float warp = (broad - 0.5) * 0.78 + (detail - 0.5) * 0.34;
	float radius = length(p * vec2(0.72, 1.16)) + warp + sin(p.x * 4.0 + seed) * 0.08;
	float edge = 1.0 - smoothstep(0.12, 1.12, radius);
	float inner = 0.46 + broad * 0.34 + detail * 0.26;
	float alpha = edge * inner * opacity;
	ALBEDO = tint * (0.48 + detail * 0.36);
	EMISSION = tint * (0.4 + broad * 0.48 + detail * 0.24);
	ALPHA = alpha;
}
