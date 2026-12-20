shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.08, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float core : hint_range(0.0, 1.0) = 0.2;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float r = length(p);
    float halo = pow(max(1.0 - r, 0.0), 2.1);
    float hot = pow(max(1.0 - r / max(core, 0.01), 0.0), 1.4);
    ALBEDO = tint.rgb * (halo * 1.7 + hot * 3.0);
    ALPHA = (halo * 0.7 + hot) * tint.a * opacity;
}
