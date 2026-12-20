shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(0.7, 0.4, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strand = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float grain = noise2(vec2(along * 38.0 - TIME * 2.8, UV.y * 8.0 + strand * 11.0));
	// Keep only a short wake behind the traveling front. It narrows and fades
	// with distance so the spell never reads as a static source-to-target beam.
	float reveal = smoothstep(progress - 0.16, progress - 0.035, along) * (1.0 - smoothstep(progress + 0.012, progress + 0.075, along));
	float wake = 1.0 - smoothstep(0.11, 0.30, progress - along);
	float tail = smoothstep(0.0, 0.18, along) * wake;
	float edge = 1.0 - smoothstep(0.62, 1.0, across + (grain - 0.5) * 0.18);
	float filament = 1.0 - smoothstep(0.045, 0.34, across);
	float fracture = smoothstep(0.5, 0.86, grain + sin(along * 75.0 + strand * 5.0) * 0.12);
	float alpha = reveal * edge * (0.28 + filament * 0.72 + fracture * 0.2) * (0.16 + tail * 0.84);
	ALBEDO = tint.rgb * (0.7 + filament * 1.15 + fracture * 0.35);
	EMISSION = tint.rgb * (1.25 + filament * 2.2);
	ALPHA = alpha * tint.a * opacity;
}
