// A mark burned into the ground. Alpha-blended and dark, because additive
// glow is invisible over snow: it can only ever add light to a bright floor.
// Used for scorch, frost and the shadow half of a ground burst.
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 mark_color : source_color = vec4(0.05, 0.035, 0.03, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float spread : hint_range(0.05, 1.0) = 0.5;
uniform float seed : hint_range(0.0, 100.0) = 7.0;

float hash2(vec2 p) {
	p = fract(p * vec2(0.123, 0.456));
	p += dot(p, p.yx + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x),
			mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	// A ragged, blotched outline instead of a perfect disc.
	float blot = vnoise(p * 3.4 + seed) * 0.6 + vnoise(p * 8.7 - seed) * 0.4;
	float edge = 1.0 - smoothstep(spread * 0.55, spread * (0.82 + blot * 0.34), r);
	float soot = edge * (0.35 + blot * 0.65);
	// `life` counts down from 1. The mark scorches on almost at once, holds its
	// contrast, then lets go near the end; a mark that faded in linearly would
	// be invisible during the impact it is supposed to explain.
	float burn_in = smoothstep(1.0, 0.78, life);
	float linger = pow(clamp(life, 0.0, 1.0), 0.5);
	// The rim keeps a thin burning line while the mark still has life.
	float rim = (1.0 - smoothstep(0.0, 0.16, abs(r - spread * 0.94))) * burn_in * linger * 0.9;
	rim *= 0.4 + vnoise(vec2(angle * 9.0, r * 4.0) + seed) * 0.6;
	float alpha = clamp(soot * burn_in * (0.3 + linger * 0.95) + rim * 0.5, 0.0, 1.0);
	vec3 col = mix(mark_color.rgb, ember_color.rgb, rim * 0.85);
	ALBEDO = col;
	EMISSION = ember_color.rgb * rim * 1.4;
	ALPHA = alpha;
}
