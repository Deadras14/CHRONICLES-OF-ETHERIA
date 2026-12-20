shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform vec3 tint : source_color = vec3(0.4, 0.68, 0.055);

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
	float broad = noise2(p * 2.2 + vec2(seed, TIME * 0.11));
	float detail = noise2(p * 5.0 + vec2(seed * 1.7, -TIME * 0.17));
	float warp = (broad - 0.5) * 0.34 + (detail - 0.5) * 0.12;
	float radius = length(p * vec2(0.94, 1.08)) + warp;
	float cloud = 1.0 - smoothstep(0.36, 1.04, radius);
	float wisps = smoothstep(0.22, 0.72, broad * 0.62 + detail * 0.38);
	float alpha = cloud * (0.52 + wisps * 0.62) * opacity;
	ALBEDO = tint * (0.5 + detail * 0.45);
	EMISSION = tint * (0.16 + wisps * 0.38);
	ALPHA = alpha;
}
