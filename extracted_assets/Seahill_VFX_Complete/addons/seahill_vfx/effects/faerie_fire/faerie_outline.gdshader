shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.25, 0.92, 1.0);
uniform float phase = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0,0.0)), f.x), mix(hash21(i + vec2(0.0,1.0)), hash21(i + vec2(1.0,1.0)), f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float grain = noise2(vec2(along * 28.0 - TIME * 0.55 + phase, UV.y * 12.0));
	float reveal = 1.0 - smoothstep(progress - 0.08, progress + 0.025, along);
	float pulse = 0.5 + 0.5 * sin(TIME * 5.2 + along * 19.0 + phase);
	float edge = 1.0 - smoothstep(0.22, 1.0, across + (grain - 0.5) * 0.22);
	float inner_core = 1.0 - smoothstep(0.015, 0.42, across);
	float glint = pow(max(sin(along * 43.0 - TIME * 3.4 + phase + grain),0.0),12.0);
	float wisps = mix(0.26, 1.0, smoothstep(0.18, 0.82, grain));
	float segment_gaps = smoothstep(0.12, 0.58, abs(sin(along * 31.0 + phase + TIME * 0.72)));
	vec3 color = tint * (0.58 + grain * 0.34 + pulse * 0.22);
	color += vec3(1.0,0.92,0.72) * (inner_core * 0.3 + glint * 1.3);
	ALBEDO = color;
	EMISSION = color * (0.7 + edge * 0.9 + glint * 2.2);
	ALPHA = reveal * edge * wisps * mix(0.16, 1.0, segment_gaps) * opacity * (0.08 + pulse * 0.1 + inner_core * 0.2 + glint * 0.4);
}
