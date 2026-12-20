shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 colour : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform float strength = 0.44;
uniform float phase_offset = 0.0;
uniform float column_height = 3.4;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float up = clamp(local_y / column_height + 0.5, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft_edge = pow(max(facing, 0.0), 0.62);
	float source = smoothstep(0.18, 0.94, up) * (1.0 - smoothstep(0.94, 1.0, up) * 0.45);
	float base_bounce = exp(-up * 11.0) * 0.28;
	float flowing = 0.82 + 0.18 * sin(up * 18.0 - TIME * 2.1 + phase_offset);
	float noise = 0.9 + 0.1 * sin(TIME * 1.3 + up * 7.0 + phase_offset * 2.0);
	float alpha = (source + base_bounce) * soft_edge * flowing * noise * strength;
	ALBEDO = colour.rgb;
	EMISSION = colour.rgb * 0.85;
	ALPHA = alpha;
}
