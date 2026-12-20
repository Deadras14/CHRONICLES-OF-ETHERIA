shader_type canvas_item;
render_mode blend_add;

uniform vec2 control_size = vec2(64.0, 64.0);
uniform vec2 canvas_size = vec2(98.0, 98.0);
uniform float padding = 17.0;
uniform int shape_type = 0; // 0 rounded rect, 1 circle, 2 pill, 3 rect
uniform float corner_override = 0.0;
uniform vec4 colour : source_color = vec4(1.0, 0.76, 0.32, 1.0);
uniform float intensity = 1.0;

float rounded_rect_distance(vec2 point, vec2 half_size, float radius) {
	vec2 q = abs(point) - half_size + vec2(radius);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

float segment_distance(vec2 point, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(point - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(point - (a + ab * t));
}

float four_point_glint(vec2 point, vec2 center, float radius) {
	float vertical = segment_distance(point, center - vec2(0.0, radius), center + vec2(0.0, radius));
	float horizontal = segment_distance(point, center - vec2(radius * 0.58, 0.0), center + vec2(radius * 0.58, 0.0));
	return 1.0 - smoothstep(0.7, 2.2, min(vertical, horizontal));
}

void fragment() {
	vec2 point = UV * canvas_size;
	vec2 center = canvas_size * 0.5;
	vec2 half_size = control_size * 0.5;
	float default_radius = min(control_size.x, control_size.y) * 0.17;
	if (shape_type == 2) {
		default_radius = min(control_size.x, control_size.y) * 0.5;
	} else if (shape_type == 3) {
		default_radius = 1.5;
	}
	float radius = corner_override > 0.0 ? corner_override : default_radius;
	float dist;
	if (shape_type == 1) {
		dist = length(point - center) - min(control_size.x, control_size.y) * 0.5;
	} else {
		dist = rounded_rect_distance(point - center, half_size, min(radius, min(half_size.x, half_size.y)));
	}

	float pulse = 0.76 + 0.24 * sin(TIME * 2.15);
	float outside = max(dist, 0.0);
	float ring = smoothstep(-1.2, 0.4, dist) * (1.0 - smoothstep(3.0, 5.8, dist));
	float halo = (1.0 - smoothstep(2.0, padding, outside)) * 0.34;
	float angle = atan(point.y - center.y, point.x - center.x);
	float sweep_angle = mod(TIME * 0.92, 6.2831853) - 3.1415926;
	float sweep_delta = abs(atan(sin(angle - sweep_angle), cos(angle - sweep_angle)));
	float sweep = exp(-sweep_delta * sweep_delta * 19.0) * (1.0 - smoothstep(3.0, 8.0, abs(dist - 2.0)));
	float alpha = ring * (0.66 + 0.15 * pulse + 0.48 * sweep) + halo * (0.60 + 0.40 * pulse);

	// Paired star glints sit on the silhouette; circles and pills place them radially.
	vec2 glint_a;
	vec2 glint_b;
	if (shape_type == 0 || shape_type == 3) {
		float corner = min(radius * 0.78, min(half_size.x, half_size.y) * 0.82);
		glint_a = center + vec2(-half_size.x + corner, -half_size.y + corner);
		glint_b = center + vec2(half_size.x - corner, half_size.y - corner);
	} else {
		float orbit = min(half_size.x, half_size.y) * 0.96;
		glint_a = center + vec2(cos(-2.36), sin(-2.36)) * orbit;
		glint_b = center + vec2(cos(0.78), sin(0.78)) * orbit;
	}
	float glint_a_power = 0.56 + 0.44 * sin(TIME * 3.1 + 0.8);
	float glint_b_power = 0.56 + 0.44 * sin(TIME * 2.7 + 2.3);
	float glints = four_point_glint(point, glint_a, 7.0) * glint_a_power
		+ four_point_glint(point, glint_b, 6.0) * glint_b_power;
	alpha += glints * exp(-max(dist, 0.0) * 0.085) * 0.58;

	// A handful of drifting motes orbit just outside the button edge.
	float motes = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float mote_angle = TIME * (0.22 + fi * 0.025) + fi * 2.31;
		vec2 direction = vec2(cos(mote_angle), sin(mote_angle));
		float edge = shape_type == 1 || shape_type == 2
			? min(half_size.x, half_size.y)
			: min(half_size.x / max(abs(direction.x), 0.05), half_size.y / max(abs(direction.y), 0.05));
		float drift = sin(TIME * 1.35 + fi * 5.7) * 2.2;
		vec2 mote_pos = center + direction * (edge + 5.5 + drift);
		float mote_size = 1.0 + 0.55 * (0.5 + 0.5 * sin(TIME * 2.8 + fi));
		motes += (1.0 - smoothstep(mote_size, mote_size + 1.5, distance(point, mote_pos))) * 0.33;
	}
	alpha += motes;
	COLOR = vec4(colour.rgb, clamp(alpha * colour.a * intensity, 0.0, 1.0));
}
