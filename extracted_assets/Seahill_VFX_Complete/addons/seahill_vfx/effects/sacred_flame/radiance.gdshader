shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
void fragment() {
    float x = abs(UV.x - 0.5) * 2.0;
    float wobble = sin(UV.y * 18.0 + TIME * 16.0) * 0.09 + sin(UV.y * 31.0 - TIME * 11.0) * 0.035;
    float core = 1.0 - smoothstep(0.05, 0.55, abs(x + wobble));
    float halo = 1.0 - smoothstep(0.12, 1.0, x);
    float ends = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.78, UV.y);
    ALBEDO = mix(vec3(1.0, 0.39, 0.04), vec3(1.0, 0.96, 0.68), core) * 2.0;
    ALPHA = (core * 0.7 + halo * 0.2) * ends * opacity;
}
