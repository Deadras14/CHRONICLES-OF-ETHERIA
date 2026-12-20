shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.5, 0.35, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float reveal = 1.0 - smoothstep(progress - 0.025, progress + 0.025, along);
	float age = max(progress - along, 0.0);
	float dissolve = 1.0 - smoothstep(0.08, 0.88, age);
	float taper = smoothstep(0.0, 0.12, along) * reveal * dissolve;
	float feather = 1.0 - smoothstep(0.12, 0.92, across);
	float core = 1.0 - smoothstep(0.04, 0.38, across);
	ALBEDO = tint * (0.6 + core * 1.3);
	EMISSION = tint * (1.6 + core * 2.2);
	ALPHA = taper * feather * opacity;
}
