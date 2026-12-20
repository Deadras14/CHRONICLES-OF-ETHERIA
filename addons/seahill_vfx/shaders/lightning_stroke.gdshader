// A lightning stroke: a white-hot filament with a jagged, flickering edge and a
// travelling return-stroke flare. Reads on a bright floor because the core is
// near-white rather than a saturated hue.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.82, 1.0, 1.0);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float flicker_seed : hint_range(0.0, 100.0) = 3.0;
uniform float stroke_width : hint_range(0.02, 0.5) = 0.14;

float hash1(float x) {
	return fract(sin(x * 127.1 + flicker_seed) * 43758.5453);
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
	// The bolt thins as it dies: the tear amplitude and the effective width both
	// follow `life`, so a fading stroke narrows into a filament instead of shrinking
	// as a uniform bar. This is the Power-node trick from the additive-bolt recipes,
	// done on the width rather than on the colour.
	float width_now = max(stroke_width * (0.55 + life * 0.65), 0.02);
	float ragged = (noise1(along * 34.0 - TIME * 26.0) - 0.5) * (0.14 + life * 0.28);
	float centre = clamp((across + ragged) / width_now, 0.0, 1.0);
	float filament = pow(1.0 - centre, 3.0);
	float sheath = pow(1.0 - centre, 1.5) * 0.3;
	// A return stroke runs from the ground back up the bolt.
	float stroke_pos = 1.0 - fract(TIME * 2.2 + flicker_seed * 0.017);
	float flare = exp(-pow((along - stroke_pos) * 16.0, 2.0)) * 0.9;
	float stutter = 0.55 + noise1(along * 90.0 - TIME * 44.0) * 0.85;
	float energy = (filament * 2.2 + sheath + flare) * stutter * life;
	// Only the filament goes white. Keeping the sheath on hue is what lets a
	// cold bolt read as cold, which a core blown out to plain white cannot.
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(filament * 0.9 + flare * 0.45, 0.0, 1.0));
	ALBEDO = col * energy * 0.45;
	EMISSION = col * energy * 1.35;
	ALPHA = clamp(energy * 0.8, 0.0, 1.0);
}
