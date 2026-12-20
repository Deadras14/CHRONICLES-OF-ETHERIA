shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 jade : source_color = vec4(0.08, 1.0, 0.58, 1.0);
uniform vec4 amber : source_color = vec4(1.0, 0.68, 0.18, 1.0);
uniform float opacity = 0.82;
uniform float flow_time = 0.0;
uniform float direction_strength = 1.0;
uniform float path_length = 4.0;

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void fragment() {
	float across = UV.x * 2.0 - 1.0;
	float along = clamp(UV.y / max(path_length, 0.001), 0.0, 1.0);
	float fade_start = smoothstep(0.0, 0.08, along);
	float fade_end = 1.0 - smoothstep(0.84, 1.0, along);

	// Classic fantasy CRPG dotted/dashed arcane thread spaced every 0.48 m along the route.
	float flow = UV.y / 0.48 - flow_time * 0.85 * mix(0.25, 1.0, direction_strength);
	float dash_id = floor(flow);
	float dash_y = fract(flow) - 0.5;
	float dash_scale = mix(0.92, 1.08, hash(dash_id + 3.0));
	float sway = sin(UV.y * 2.2 - flow_time * 1.4) * 0.025;
	float cx = across - sway;

	// Taper the trailing tail slightly so each bead reads cleanly from actor to destination.
	float tail_taper = mix(0.75, 1.08, smoothstep(-0.35, 0.25, dash_y));
	vec2 bead_coord = vec2(cx / (0.135 * tail_taper * dash_scale), dash_y / (0.22 * dash_scale));
	float bead_r2 = dot(bead_coord, bead_coord);
	float bead_core = exp(-bead_r2 * 3.6);
	float bead_glow = exp(-bead_r2 * 1.15) * 0.58;
	float sparkle = 0.82 + 0.18 * sin(flow_time * 2.5 + dash_id * 1.9);

	// Delicate continuous wisp filament connecting the beads through tight turns.
	float thread_wisp = exp(-pow(cx / 0.075, 2.0)) * (0.18 + 0.06 * sin(UV.y * 5.0 - flow_time * 2.1));
	float soft_aura = exp(-pow(cx / 0.26, 2.0)) * 0.07;

	float route = ((bead_core + bead_glow) * sparkle + thread_wisp + soft_aura);
	float alpha = route * fade_start * fade_end * opacity;

	vec3 ivory_gold = mix(amber.rgb, vec3(1.0, 0.94, 0.78), 0.45);
	float core_mix = clamp(bead_core * 0.95 + smoothstep(0.68, 1.0, along) * 0.45, 0.0, 1.0);
	vec3 colour = mix(jade.rgb, ivory_gold, core_mix);

	ALBEDO = colour;
	EMISSION = colour * (0.7 + bead_core * 1.35 + bead_glow * 0.45);
	ALPHA = clamp(alpha, 0.0, 0.92);
}
