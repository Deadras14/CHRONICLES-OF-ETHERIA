shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D flipbook_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform int cols = 8;
uniform int rows = 8;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float intensity = 1.5;
uniform float black_cutoff : hint_range(0.0, 0.3) = 0.04;
// Ties opacity to source brightness. At 1.0 the step on black_cutoff alone decides
// alpha, so any texel above mid-grey lands as a fully opaque additive sheet and a
// permanent marker erases whatever stands behind it. Above 1.0 thin glow stays
// translucent and only the bright spine goes solid, which is what a beacon that
// must not hide its own target needs.
uniform float alpha_gamma = 1.0;
uniform bool billboard = true;
uniform float roll_angle = 0.0;
uniform float seed = 0.0;
uniform float distortion : hint_range(0.0, 0.08) = 0.018;
uniform float edge_softness : hint_range(0.01, 0.5) = 0.22;
uniform float camera_offset = 0.0;

void vertex() {
	if (billboard) {
		// Spherical billboard with optional Z roll, preserving node/mesh scale.
		float c = cos(roll_angle);
		float s = sin(roll_angle);
		vec4 cam_right = MAIN_CAM_INV_VIEW_MATRIX[0] * c + MAIN_CAM_INV_VIEW_MATRIX[1] * s;
		vec4 cam_up = -MAIN_CAM_INV_VIEW_MATRIX[0] * s + MAIN_CAM_INV_VIEW_MATRIX[1] * c;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			cam_right,
			cam_up,
			MAIN_CAM_INV_VIEW_MATRIX[2],
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		MODELVIEW_MATRIX[3].z += camera_offset;
	}
}

vec2 frame_uv(vec2 base_uv, int frame_idx, int c, int r) {
	int col = frame_idx % c;
	int row = frame_idx / c;
	vec2 cell_size = vec2(1.0 / float(c), 1.0 / float(r));
	return (vec2(float(col), float(row)) + base_uv) * cell_size;
}

void fragment() {
	// Organic heat-wave UV warp so flames ripple naturally and vary per seed.
	vec2 centered = UV - vec2(0.5);
	float t = progress * 6.28318 + seed;
	vec2 warp = vec2(
		sin(UV.y * 12.0 + t) * cos(UV.x * 7.0 - t * 0.7),
		cos(UV.x * 11.0 - t * 1.1) * sin(UV.y * 8.0 + t * 0.6)
	) * distortion * (0.4 + 0.6 * sin(progress * 3.14159));
	vec2 warped_uv = clamp(UV + warp, vec2(0.002), vec2(0.998));

	int total_frames = max(cols * rows, 1);
	float scaled = clamp(progress, 0.0, 1.0) * float(max(total_frames - 1, 0));
	int idx_a = int(floor(scaled));
	int idx_b = min(idx_a + 1, total_frames - 1);
	float blend_t = fract(scaled);

	vec3 col_a = texture(flipbook_tex, frame_uv(warped_uv, idx_a, cols, rows)).rgb;
	vec3 col_b = texture(flipbook_tex, frame_uv(warped_uv, idx_b, cols, rows)).rgb;
	vec3 col = mix(col_a, col_b, blend_t);

	// Soften outer edges and suppress near-black background pixels.
	float radial = smoothstep(0.5, 0.5 - edge_softness, length(centered));
	float peak = max(col.r, max(col.g, col.b));
	float alpha = smoothstep(black_cutoff, black_cutoff + 0.18, peak) * radial * tint.a;
	if (alpha_gamma > 1.0) {
		alpha *= pow(clamp(peak, 0.0, 1.0), alpha_gamma - 1.0);
	}

	ALBEDO = col * tint.rgb * intensity * alpha;
	ALPHA = alpha;
}
