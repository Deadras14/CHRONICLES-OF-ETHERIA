shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.48, 0.78, 1.0);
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
	vec2 p = UV * 2.0 - 1.0;
	float field = noise2(UV * 8.0 + vec2(TIME * 0.1, -TIME * 0.08));
	float facets = 0.5 + 0.5 * sin(UV.x * 17.0 + UV.y * 13.0 + field * 2.2);
	float edge = smoothstep(0.54, 0.8, max(abs(p.x), abs(p.y)) + field * 0.08);
	float glint = pow(max(sin((UV.x + UV.y * 0.72) * 20.0 - TIME * 1.3), 0.0), 22.0);
	float assembly = smoothstep(0.0, 0.32, reveal);
	vec3 color = tint * (0.56 + facets * 0.32 + field * 0.14);
	color += vec3(0.48, 0.76, 1.0) * (edge * 0.8 + glint * 1.8);
	ALBEDO = color;
	EMISSION = color * (0.52 + edge * 1.5 + glint * 2.0);
	ALPHA = assembly * opacity * (0.2 + facets * 0.22 + edge * 0.34 + glint * 0.25);
}
