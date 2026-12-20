// An expanding detonation shell that reads as a body of fire rather than a glowing
// ball. Three things do that, and none of them are colour:
//
//   1. The silhouette is displaced into lobes in the vertex stage and the
//      displacement is quantised to the same steps as the colour, so the outline is
//      chunky instead of showing a sphere's edge. A visible round edge is what makes
//      a blast look generated.
//   2. Colour comes in hard posterised bands. Stylised fire steps between a few
//      values; a smooth gradient is what makes fire look like fog.
//   3. It burns away from the crown down through a dissolve threshold instead of
//      fading uniformly, so the last moment of the shell is a few tongues rather
//      than a dimmer sphere.
//
// Alpha-blended rather than additive on purpose. Fire occludes the world behind it,
// and an additive shell over snow is only ever a brighter patch of snow.
//
// Driven by `growth` (0 at the instant of blast, 1 at full radius) and `opacity`
// (the burn-down after the expansion).
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.34, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.24, 0.05, 1.0);
uniform float growth : hint_range(0.0, 1.0) = 0.0;
uniform float churn : hint_range(0.5, 8.0) = 2.6;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// Posterise steps. 4 is the fire default; 2 turns the same shader into banded smoke.
uniform int bands : hint_range(2, 8) = 4;
// How far the lobes push the surface in and out, as a fraction of the unit radius.
uniform float lobes : hint_range(0.0, 0.6) = 0.3;
// Per-instance variation so stacked shells never share a silhouette.
uniform float seed : hint_range(0.0, 100.0) = 0.0;
// Width of the dissolve front. Small values make the burn-away crisp and shimmer-prone.
uniform float burn_width : hint_range(0.02, 0.5) = 0.16;

varying vec3 v_local;
varying float v_band;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Cheap screen-space hash. The compatibility renderer has no debanding and the
// lowest colour precision of the three renderers, so any large smooth alpha has to
// carry its own dither or it posterses into ugly contour rings.
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13) * 0.29 + vnoise(p * 4.31) * 0.16;
}

// The flame licks stand out furthest at the base and reach up past the crown, which
// is the thick-base-taper shape stylised fire is drawn with.
float lick(vec3 dir, float t) {
	float n = fbm(dir * churn * 1.7 + vec3(seed, 0.0, seed * 0.37) + vec3(0.0, -t * 1.4, t * 0.6));
	return floor(clamp(n, 0.0, 0.999) * float(bands)) / float(bands);
}

void vertex() {
	vec3 dir = normalize(VERTEX);
	float t = TIME + seed * 2.3;
	// Quantising the displacement to the colour bands is what makes the outline read
	// as cut shapes rather than a noisy sphere.
	float band = lick(dir, t);
	float base_bias = 1.0 - smoothstep(-0.4, 0.9, dir.y);
	float push = (band - 0.42) * lobes * (0.55 + base_bias * 1.15);
	// Lobes relax as the shell expands: a blast throws its fire outward first.
	push *= 1.0 - growth * 0.5;
	v_local = VERTEX;
	v_band = band;
	VERTEX += normalize(NORMAL) * push;
}

void fragment() {
	vec3 dir = normalize(v_local);
	float vertical = 1.0 - smoothstep(-0.45, 0.95, dir.y);
	vec3 col = mix(core_color.rgb, rim_color.rgb, clamp(v_band * 1.45, 0.0, 1.0));
	// Hard steps, not a ramp: the band value came from the vertex stage so the
	// colour boundaries line up with the silhouette lobes.
	float body = (0.30 + v_band * 1.30) * (0.42 + vertical * 0.85);
	// Burn away from the crown. `vertical` biases the front upward so the top of the
	// shell disappears first and leaves tongues reaching out of the base.
	float front = growth * 1.30 - burn_width * 0.5;
	float burn = smoothstep(front - burn_width, front + burn_width, v_band + vertical * 0.45);
	// A thin bright rim where the shell turns away from the camera: this is what
	// holds a silhouette together at isometric distance.
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float dither = (hash21(FRAGCOORD.xy) - 0.5) * 0.05;
	float alpha = clamp((body * (1.0 - growth * 0.28) + rim * 0.38) * burn + dither, 0.0, 1.0) * opacity;
	ALBEDO = col * (0.5 + vertical * 0.7);
	EMISSION = col * (0.5 + 0.9 * (1.0 - growth)) * opacity * burn;
	ALPHA = alpha;
}
