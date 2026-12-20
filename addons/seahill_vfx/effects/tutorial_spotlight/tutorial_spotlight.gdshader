shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 jade : source_color = vec4(0.25, 0.95, 0.58, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.68, 0.22, 1.0);
uniform float opacity = 0.75;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wobble = 0.012 * sin(a * 5.0 + TIME * 0.72) + 0.006 * sin(a * 11.0 - TIME * 0.51);

	float outer_ring = 1.0 - smoothstep(0.012, 0.035, abs(r - (0.76 + wobble)));
	float inner_ring = 1.0 - smoothstep(0.012, 0.03, abs(r - (0.39 - wobble * 0.55)));
	float broken_ring = smoothstep(-0.25, 0.05, sin(a * 7.0 + 0.65)) * outer_ring;

	float sector = TAU / 16.0;
	float local_a = mod(a + sector * 0.5, sector) - sector * 0.5;
	float leaf_x = sin(local_a) * r;
	float leaf_y = (r - 0.76) * 1.55;
	float leaf_d = (leaf_x * leaf_x) / 0.0011 + (leaf_y * leaf_y) / 0.0042;
	float leaves = 1.0 - smoothstep(0.72, 1.08, leaf_d);
	float vein = 1.0 - smoothstep(0.009, 0.023, abs(leaf_y - abs(leaf_x) * 0.42));
	vein *= 1.0 - smoothstep(0.028, 0.045, abs(leaf_x));

	float spokes = 1.0 - smoothstep(0.006, 0.017, abs(local_a));
	spokes *= smoothstep(0.43, 0.49, r) * (1.0 - smoothstep(0.62, 0.7, r));
	float center_glow = exp(-r * r * 15.0) * 0.17;
	float ink = max(max(broken_ring, inner_ring * 0.72), max(leaves * 0.78, max(vein * leaves, spokes * 0.42)));
	float halo = exp(-abs(r - 0.76) * 26.0) * 0.12 + exp(-abs(r - 0.39) * 30.0) * 0.08;

	float pulse = 0.86 + 0.14 * sin(TIME * 2.1 + r * 4.0);
	vec3 tint = mix(jade.rgb, gold.rgb, smoothstep(0.38, 0.84, r));
	ALBEDO = tint;
	EMISSION = tint * (0.45 + ink * 1.15);
	ALPHA = clamp((ink + halo + center_glow) * pulse * opacity, 0.0, 0.92);
}
