shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash21(i), hash21(i+vec2(1,0)), f.x), mix(hash21(i+vec2(0,1)), hash21(i+vec2(1,1)), f.x), f.y);
}
void fragment() {
    float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.0);
    vec2 flow = vec2(UV.x * 9.0 + TIME * 0.6, UV.y * 7.0 - TIME * 1.1);
    float clouds = noise2(flow)*0.7 + noise2(flow*2.2 + 13.0)*0.3;
    float broken = smoothstep(0.18, 0.72, clouds);
    ALBEDO = vec3(0.34, 0.65, 1.0);
    ALPHA = opacity * edge * broken * 0.12;
}
