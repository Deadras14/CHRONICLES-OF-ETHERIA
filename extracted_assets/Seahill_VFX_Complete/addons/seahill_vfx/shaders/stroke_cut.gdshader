// The dark half of a stroke. Additive light has no contrast on snow: a bright
// bolt on a bright floor disappears. This ribbon is slightly wider than the
// filament, alpha-blended and near-black, so it tears a hole in the ground that
// the additive core can then sit in. Pair it with lightning_stroke.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 cut_color : source_color = vec4(0.02, 0.03, 0.07, 1.0);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float flicker_seed : hint_range(0.0, 100.0) = 3.0;
uniform float stroke_width : hint_range(0.05, 1.0) = 0.6;
uniform float strength : hint_range(0.0, 1.0) = 0.85;

float hash1(float x) {
	return fract(sin(x * 91.7 + flicker_seed) * 24634.6345);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

void fragment() {
	float along = UV.y;
	float across = abs(UV.x - 0.5) * 2.0;
	// Torn the same way the filament is, but slower, so the two edges disagree.
	float ragged = (noise1(along * 17.0 - TIME * 9.0) - 0.5) * 0.5;
	float centre = clamp((across + ragged) / max(stroke_width, 0.05), 0.0, 1.0);
	float body = pow(1.0 - centre, 1.6);
	float alpha = clamp(body * strength * (0.35 + life * 0.65), 0.0, 1.0);
	ALBEDO = cut_color.rgb;
	ALPHA = alpha;
}
