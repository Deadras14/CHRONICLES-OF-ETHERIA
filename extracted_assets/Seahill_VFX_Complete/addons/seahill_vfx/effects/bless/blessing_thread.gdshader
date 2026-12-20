shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.42);
uniform float lane = 0.0;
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
	float grain = noise2(vec2(along * 34.0 - TIME * 0.7, UV.y * 7.0 + lane));
	float head = smoothstep(progress - 0.18, progress, along);
	float tail = exp(-max(progress - along, 0.0) * 5.8);
	float end_mask = 1.0 - smoothstep(progress, progress + 0.035, along);
	float width_mask = 1.0 - smoothstep(0.25, 1.0, across + (grain - 0.5) * 0.18);
	float core = 1.0 - smoothstep(0.02, 0.42, across);
	float filament = pow(max(sin(along * 34.0 - TIME * 2.0 + lane + grain), 0.0), 8.0);
	ALBEDO = tint * (0.66 + core * 0.56 + grain * 0.18);
	EMISSION = tint * (0.8 + core * 1.7 + filament * 0.75);
	ALPHA = head * tail * end_mask * width_mask * opacity * (0.25 + core * 0.65 + filament * 0.22);
}
