shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D noise_texture : hint_default_white, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec4 glow_color : source_color = vec4(0.32, 0.78, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.8;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 1.5);
	float n = texture(noise_texture, UV * 2.0 + vec2(TIME * 2.4, -TIME * 1.6)).r;
	vec3 col = mix(core_color.rgb, glow_color.rgb, clamp(rim * 0.85 + n * 0.25, 0.0, 1.0));

	ALBEDO = col * intensity;
	ALPHA = clamp(0.65 + rim * 0.35, 0.0, 1.0);
}
