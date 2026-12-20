shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tide_color : source_color = vec4(0.22, 0.86, 0.78, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x) / 6.2831853 + 0.5;
	float ring_at = mix(0.14, 0.9, progress);
	float ring = 1.0 - smoothstep(0.018, 0.075, abs(radius - ring_at));
	float segment = fract(angle * 9.0);
	float gaps = smoothstep(0.04, 0.11, segment) * (1.0 - smoothstep(0.82, 0.96, segment));
	float spokes = pow(max(0.0, cos(angle * 18.8496 + progress * 0.6)), 18.0);
	float inner = (1.0 - smoothstep(0.012, 0.04, abs(radius - 0.27))) * gaps;
	float outer = (ring * gaps + spokes * ring * 0.32 + inner * 0.52);
	float alpha = outer * strength * (1.0 - progress * 0.12);
	ALBEDO = tide_color.rgb;
	EMISSION = tide_color.rgb * outer * 1.8;
	ALPHA = clamp(alpha, 0.0, 0.88);
}
