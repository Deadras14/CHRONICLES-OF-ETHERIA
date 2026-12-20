shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.35, 0.75, 1.0, 1.0);
void fragment() {
    float stripe = 0.45 + 0.55 * pow(abs(sin(UV.x*18.0 + TIME*5.0)), 6.0);
    ALBEDO = tint.rgb * (1.0 + stripe);
    ALPHA = opacity * tint.a * stripe;
}
