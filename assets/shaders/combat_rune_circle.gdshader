shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 primary_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.85, 0.96, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.5;
uniform float spin_speed : hint_range(-4.0, 4.0) = 1.2;
uniform float alpha_scale : hint_range(0.0, 1.0) = 0.85;
uniform float segments : hint_range(3.0, 24.0) = 8.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	float outer_ring = smoothstep(0.035, 0.0, abs(r - 0.88));
	float inner_ring = smoothstep(0.03, 0.0, abs(r - 0.58));
	float core_ring = smoothstep(0.025, 0.0, abs(r - 0.28));

	float rot1 = ang + TIME * spin_speed;
	float rot2 = ang - TIME * spin_speed * 1.4;
	float ticks = pow(max(0.0, cos(rot1 * segments)), 8.0) * smoothstep(0.45, 0.60, r) * smoothstep(0.92, 0.78, r);
	float inner_runes = pow(max(0.0, sin(rot2 * (segments * 0.5))), 6.0) * smoothstep(0.24, 0.34, r) * smoothstep(0.60, 0.48, r);

	float radial_fade = 1.0 - smoothstep(0.85, 1.0, r);
	float pattern = clamp((outer_ring + inner_ring * 0.85 + core_ring * 0.7 + ticks * 0.9 + inner_runes * 0.8) * radial_fade, 0.0, 1.0);

	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(outer_ring + core_ring, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = pattern * alpha_scale;
}
