// A focused ray with a soft halo, rotating filaments and a travelling flare.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 spell_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
uniform float sheath : hint_range(0.0, 1.0) = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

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
	float ends = smoothstep(0.0, 0.055, along) * (1.0 - smoothstep(0.94, 1.0, along));
	float turbulence = noise1(along * 28.0 - TIME * 4.0);
	float phase = UV.x * 12.5664 + along * 25.0 - TIME * 7.5 + turbulence * 2.0;
	float filament = pow(max(0.0, sin(phase)), 7.0);
	float flare = exp(-pow((along - progress) * 27.0, 2.0));
	float wake = smoothstep(progress - 0.24, progress, along)
		* (1.0 - smoothstep(progress, progress + 0.045, along));
	float halo_energy = 0.12 + turbulence * 0.16 + wake * 0.25 + flare * 0.85;
	float filament_energy = 0.035 + filament * 0.9 + wake * 0.12 + flare * 1.25;
	float energy = mix(halo_energy, filament_energy, sheath) * ends;
	float halo_alpha = 0.2 + turbulence * 0.15 + wake * 0.18 + flare * 0.42;
	float filament_alpha = 0.035 + filament * 0.32 + wake * 0.1 + flare * 0.58;
	float alpha = mix(halo_alpha, filament_alpha, sheath) * ends * opacity;
	ALBEDO = spell_color.rgb * energy * opacity;
	EMISSION = spell_color.rgb * energy * 2.1 * opacity;
	ALPHA = clamp(alpha, 0.0, 0.9);
}
