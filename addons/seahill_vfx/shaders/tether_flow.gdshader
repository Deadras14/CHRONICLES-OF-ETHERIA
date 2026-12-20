// The concentration tether: a thin sagging line of light between the caster and
// what they hold, with energy flowing outward from the caster. `pulse` spikes
// when the caster is hit, which is the moment a player needs to read it.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.86, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float flow_speed : hint_range(0.0, 4.0) = 1.1;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float strands : hint_range(1.0, 8.0) = 3.0;

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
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
	// Several thin strands braid along the line so it never reads as a tube.
	float braid = 0.0;
	for (float s = 0.0; s < 8.0; s += 1.0) {
		if (s >= strands) {
			break;
		}
		float lane = (s + 0.5) / strands - 0.5;
		float wobble = sin(along * 11.0 + s * 2.1 - TIME * flow_speed * 3.4) * 0.16;
		braid += pow(max(0.0, 1.0 - abs(across - (lane * 0.5 + wobble)) * 9.0), 3.0);
	}
	// Packets of light travel from the caster's hand toward the held target.
	float travel = fract(along * 2.2 - TIME * flow_speed);
	float packets = pow(max(0.0, 1.0 - travel * 3.2), 2.4);
	float sheath = pow(max(0.0, 1.0 - across), 1.6) * 0.22;
	float breath = 0.72 + noise1(along * 6.0 - TIME * 1.3) * 0.4;
	float energy = (braid * 0.8 + packets * 0.7 + sheath) * breath * opacity;
	energy += pulse * pow(max(0.0, 1.0 - across), 2.0) * 1.6;
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(pulse * 0.8 + packets * 0.35, 0.0, 1.0));
	ALBEDO = col * energy;
	EMISSION = col * (energy * 1.9 + pulse * 0.8);
	ALPHA = clamp(energy * 0.85, 0.0, 1.0);
}
