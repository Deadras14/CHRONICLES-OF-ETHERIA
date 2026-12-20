shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.4, 0.08, 1.0);
uniform float phase : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float a = atan(p.y, p.x);
    float r = length(p);
    float edge = 1.0 - smoothstep(0.01, 0.08, abs(r - 0.72));
    float inner = 1.0 - smoothstep(0.01, 0.045, abs(r - 0.54));
    float teeth = step(0.74, sin(a * 12.0 + 0.15)) * smoothstep(0.76, 0.67, r) * smoothstep(0.58, 0.66, r);
    float arc = step(0.25, sin(a * 4.0 + phase * 3.14159));
    float alpha = (edge + inner * arc * 0.7 + teeth * 0.65) * (1.0 - phase);
    ALBEDO = tint.rgb * 2.0;
    ALPHA = clamp(alpha, 0.0, 1.0) * tint.a;
}
