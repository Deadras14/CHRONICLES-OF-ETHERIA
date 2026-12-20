shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_texture : hint_default_white, repeat_enable;
uniform vec4 primary_color : source_color = vec4(1.0, 0.45, 0.16, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.6;
uniform float scroll_speed : hint_range(-4.0, 4.0) = 1.8;
uniform float alpha_scale : hint_range(0.0, 1.0) = 0.88;
uniform float fresnel_power : hint_range(0.2, 6.0) = 1.6;

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), fresnel_power);
	vec2 uv_s = UV * vec2(2.5, 1.5) + vec2(TIME * scroll_speed * 0.4, -TIME * scroll_speed * 0.6);
	float n = texture(noise_texture, uv_s).r;
	float streak = smoothstep(0.25, 0.85, n);
	vec3 col = mix(primary_color.rgb, secondary_color.rgb, streak);
	float mask = clamp(fresnel * 0.75 + streak * 0.45, 0.0, 1.0);

	ALBEDO = col * intensity;
	ALPHA = mask * alpha_scale;
}
