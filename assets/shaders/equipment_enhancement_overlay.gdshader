shader_type spatial;
render_mode blend_add, unshaded, depth_test_default, cull_back;

uniform sampler2D noise_texture : hint_default_white, repeat_enable;
uniform vec4 primary_color : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.55, 0.98, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 3.5) = 1.0;
uniform float scroll_speed : hint_range(0.0, 3.0) = 0.75;
uniform float rim_power : hint_range(0.5, 6.0) = 2.4;
uniform float legendary_gold : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	vec2 uv1 = UV * 2.2 + vec2(TIME * scroll_speed * 0.35, -TIME * scroll_speed * 0.55);
	vec2 uv2 = UV * 3.1 + vec2(-TIME * scroll_speed * 0.25, TIME * scroll_speed * 0.40);
	float n1 = texture(noise_texture, uv1).r;
	float n2 = texture(noise_texture, uv2).r;
	float energy = smoothstep(0.32, 0.88, (n1 * 0.6 + n2 * 0.4));
	float pulse = 0.82 + 0.18 * sin(TIME * (2.2 + scroll_speed * 1.5));

	vec3 enh_col = mix(primary_color.rgb, secondary_color.rgb, energy);
	vec3 leg_col = vec3(1.0, 0.80, 0.22) * (0.85 + 0.45 * energy);
	vec3 final_col = mix(enh_col * intensity, leg_col + enh_col * (intensity * 0.55), legendary_gold * 0.48);
	float mask = clamp(fresnel * 0.85 + energy * 0.35, 0.0, 1.0);

	ALBEDO = final_col * pulse;
	ALPHA = clamp(mask * (0.26 + 0.18 * intensity + 0.14 * legendary_gold), 0.0, 0.78);
}
