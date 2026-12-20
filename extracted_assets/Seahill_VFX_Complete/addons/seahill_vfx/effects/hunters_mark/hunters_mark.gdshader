shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.62, 0.96, 0.26);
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
	float grain = noise2(vec2(along * 36.0 - TIME * 1.1 + phase, UV.y * 9.0));
	float reveal = 1.0 - smoothstep(progress - 0.08, progress + 0.025, along);
	float wake = exp(-max(progress - along, 0.0) * 7.2);
	float width_mask = 1.0 - smoothstep(0.2, 1.0, across + (grain - 0.5) * 0.28);
	float core = 1.0 - smoothstep(0.02, 0.44, across);
	float thorn_glint = pow(max(sin(along * 47.0 - TIME * 2.6 + phase + grain), 0.0), 10.0);
	vec3 color = tint * (0.62 + core * 0.55 + grain * 0.2);
	color += vec3(1.0, 0.83, 0.36) * thorn_glint * 0.8;
	ALBEDO = color;
	EMISSION = color * (0.82 + core * 1.6 + thorn_glint * 1.4);
	ALPHA = reveal * wake * width_mask * opacity * (0.24 + core * 0.68 + thorn_glint * 0.25);
}
