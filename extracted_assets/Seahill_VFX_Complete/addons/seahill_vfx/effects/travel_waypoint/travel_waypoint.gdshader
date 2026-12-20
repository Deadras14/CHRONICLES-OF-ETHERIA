shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 jade : source_color = vec4(0.28, 0.96, 0.72, 1.0);
uniform vec4 amber : source_color = vec4(1.0, 0.67, 0.28, 1.0);
uniform float opacity = 0.82;
uniform float destination_strength = 1.0;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float t = UV.y;
	float bend = 0.105 * sin(t * 5.6 + 0.4) + 0.035 * sin(t * 17.0 + 1.2);
	float width_fade = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.88, 1.0, t));
	float near_fade = smoothstep(0.015, 0.22, t);

	float left_distance = abs(x - bend - 0.12);
	float right_distance = abs(x - bend + 0.105);
	float left_line = exp(-left_distance * 86.0);
	float right_line = exp(-right_distance * 95.0);
	float filament = exp(-abs(x - bend) * 145.0) * (0.22 + 0.15 * sin(t * 47.0 + TIME * 2.4));

	float stitch_phase = fract(t * 13.0 + 0.17 * sin(t * 7.0));
	float stitch = exp(-abs(stitch_phase - 0.56) * 45.0);
	float stitch_shape = exp(-abs(x - bend) * 25.0) * stitch * smoothstep(0.12, 0.2, t);
	float travelling_glint = exp(-abs(fract(t - TIME * 0.28) - 0.06) * 46.0);
	float moving_light = travelling_glint * (left_line + right_line) * 0.62;

	vec2 end_point = vec2(x - (bend + 0.015), (t - 0.925) * 1.72);
	float end_radius = length(end_point);
	float terminal_arc = 1.0 - smoothstep(0.035, 0.075, abs(end_radius - (0.34 + 0.025 * sin(atan(end_point.y, end_point.x) * 5.0 + TIME))));
	float terminal_spokes = exp(-abs(end_point.x) * 24.0) * smoothstep(0.08, 0.13, abs(end_point.y)) * (1.0 - smoothstep(0.29, 0.34, abs(end_point.y)));
	float destination_bloom = exp(-end_radius * 6.2) * 0.56;
	float terminal = max(terminal_arc * 0.45, max(terminal_spokes * 0.35, destination_bloom)) * destination_strength;

	float turbulence = 0.86 + 0.14 * sin(TIME * 1.7 + t * 19.0 + x * 9.0);
	float route = (left_line * 0.65 + right_line * 0.72 + filament + stitch_shape * 0.5 + moving_light) * width_fade * near_fade;
	float alpha = (route + terminal) * turbulence * opacity;
	float warm = clamp(t * 0.56 + moving_light * 0.35 + terminal * 0.48, 0.0, 0.92);
	vec3 tint = mix(jade.rgb, amber.rgb, warm);
	ALBEDO = tint;
	EMISSION = tint * (0.55 + moving_light * 1.6 + terminal * 0.9);
	ALPHA = clamp(alpha, 0.0, 0.92);
}
