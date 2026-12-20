shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.24, 1.0);
uniform float energy : hint_range(0.0, 8.0) = 3.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform float phase = 0.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float coordinate = local_position.x * 3.7 + local_position.y * 5.1 + local_position.z * 7.3;
	float pulse = 0.5 + 0.5 * sin(TIME * 2.4 + coordinate * 0.9 + phase);
	float flicker = 0.86 + 0.14 * sin(TIME * 8.0 + coordinate * 2.1 + phase * 1.7);
	float glint = pow(max(sin(TIME * 3.1 - coordinate * 1.3 + phase), 0.0), 10.0);
	vec3 color = tint.rgb * (0.75 + pulse * 0.25) + vec3(1.0, 0.9, 0.65) * glint * 0.72;
	ALBEDO = color;
	EMISSION = color * energy * (0.78 + pulse * 0.5 + glint * 2.2);
	ALPHA = opacity * tint.a * flicker * (0.62 + pulse * 0.38 + glint * 0.28);
}
