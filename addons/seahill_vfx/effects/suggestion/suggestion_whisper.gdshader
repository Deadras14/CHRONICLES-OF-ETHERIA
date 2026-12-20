shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.66, 0.58, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;

void fragment() {
	float along = UV.x;
	float across = UV.y * 2.0 - 1.0;
	float head = progress + 0.025 * sin(along * 18.0 + phase);
	float reveal = 1.0 - smoothstep(head - 0.20, head + 0.005, along);
	float tail = smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.70, 1.0, along));
	float wisps = 0.68 + 0.32 * sin(along * 31.0 + phase + sin(along * 9.0));
	float edge = exp(-abs(across) * (2.8 + 1.2 * sin(along * 13.0 + phase)));
	float broken = 0.72 + 0.28 * sin(along * 57.0 + phase * 2.0 + sin(along * 23.0));
	float alpha = reveal * tail * edge * wisps * broken * opacity;
	float hot = exp(-abs(across) * 11.0) * reveal;
	ALBEDO = tint.rgb * (0.72 + hot * 0.95);
	EMISSION = tint.rgb * (0.55 + hot * 2.2) * alpha;
	ALPHA = alpha;
}
