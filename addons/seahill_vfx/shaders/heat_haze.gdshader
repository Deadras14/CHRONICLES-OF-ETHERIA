// Heat haze for the fireball: the blast bends the background instead of only
// drawing light over it, which is the single cheapest way to make hot gas read as
// gas rather than as a glow.
//
// hint_screen_texture is one of the few post-process-style reads the compatibility
// renderer supports (its feature matrix drops the compositor, volumetric fog and SSR
// but keeps screen and depth textures). It costs a framebuffer resolve per frame it
// is visible, so this stays reserved for the largest impact in the kit rather than
// every hit - on the mobile WebGL target that resolve is the expensive part, not the
// two sine waves below.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 0.12) = 0.03;
uniform float swirl : hint_range(0.5, 14.0) = 6.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.32, 1.0);
uniform float tint_amount : hint_range(0.0, 0.6) = 0.16;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	// Confine the warp to the body of the fire so the quad has no visible edge.
	vec2 to_centre = v_uv - 0.5;
	float r = length(to_centre);
	float mask = smoothstep(0.5, 0.10, r) * life;
	// Rising wobble: the horizontal wave is faster than the vertical one, and the
	// whole offset drifts upward, which is what makes it look like heat and not TV
	// static.
	float w = sin(v_uv.y * swirl * 9.0 + TIME * 11.0) * cos(v_uv.x * swirl * 7.0 - TIME * 7.5);
	vec2 offset = vec2(w * strength, w * strength * 0.45 + strength * 0.55) * mask;
	vec4 back = texture(screen_texture, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999)));
	// A touch of warm scatter on top of the bent background, so the region also
	// looks faintly smoky rather than only displaced.
	vec3 col = mix(back.rgb, back.rgb * tint.rgb, tint_amount * mask);
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ALPHA = mask * 0.9;
}
