shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 primary_color : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.96, 0.80, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.5) = 0.45;
uniform float scroll_speed : hint_range(-4.0, 4.0) = 0.85;
uniform float streak_freq : hint_range(1.0, 16.0) = 6.0;
uniform float twist : hint_range(-6.0, 6.0) = 0.0;

void fragment() {
	// Smooth vertical fade at both top and bottom so there are no hard cylinder rims
	float v_fade = pow(sin(clamp(UV.y, 0.0, 1.0) * 3.14159265), 1.35);

	// Soft edge falloff using view-space normal
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_soft = smoothstep(0.04, 0.55, ndv);

	// Animated energy streaks
	float wave_a = sin((UV.x * streak_freq + UV.y * twist - TIME * scroll_speed) * 6.2831853);
	float wave_b = cos((UV.x * (streak_freq * 0.5) - UV.y * (twist * 0.7) - TIME * scroll_speed * 1.4) * 6.2831853);
	float streaks = clamp(0.45 + 0.35 * wave_a + 0.25 * wave_b, 0.12, 1.0);

	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(UV.y * 0.7 + streaks * 0.3, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(v_fade * edge_soft * streaks * alpha_mult, 0.0, 1.0);
}
