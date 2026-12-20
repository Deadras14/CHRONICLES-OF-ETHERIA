shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float progress : hint_range(0.0, 1.2) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform float layer_strength = 1.0;
float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash21(i), hash21(i+vec2(1,0)), f.x), mix(hash21(i+vec2(0,1)), hash21(i+vec2(1,1)), f.x), f.y);
}
void fragment() {
    float along = UV.x;
    float across = abs(UV.y - 0.5) * 2.0;
    vec2 flow = vec2(along * 5.0 - TIME * 2.7, UV.y * 7.0 + seed);
    float broad = noise2(flow);
    float detail = noise2(flow * 2.3 + vec2(17.0, TIME * 0.7));
    float turbulence = broad * 0.7 + detail * 0.3;
    float head = 1.0 - smoothstep(progress - 0.22, progress + 0.06, along + (turbulence - 0.5)*0.22);
    float side = 1.0 - smoothstep(0.6, 1.0, across + (turbulence - 0.5)*0.4);
    float wisps = smoothstep(0.25, 0.65, turbulence + (1.0-along)*0.18);
    float flame = head * side * smoothstep(0.0, 0.06, along) * wisps;
    float core = flame * (1.0-smoothstep(0.02, 0.8, across)) * (1.0-along*0.48);
    ALBEDO = mix(vec3(1.0,0.12,0.012), vec3(1.0,0.8,0.27), core) * 1.5;
    ALPHA = clamp((flame*0.58 + core*0.25)*opacity*layer_strength, 0.0, 1.0);
}
