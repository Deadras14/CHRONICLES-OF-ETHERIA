shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
void fragment() {
    float x = UV.x;
    float flicker = sin(x * 19.0 - TIME * 19.0 + seed) * 0.045 + sin(x * 37.0 + TIME * 24.0 + seed) * 0.02;
    float turbulence = sin(x * 51.0 - TIME * 9.0 + seed) * 0.025 + sin(x * 23.0 + TIME * 13.0 + seed) * 0.04;
    float width = max(0.02, (0.10 + 0.37 * pow(x, 0.8)) * smoothstep(0.0, 0.15, x) + turbulence * (1.0-x));
    float d = abs(UV.y - 0.5 + flicker * (1.0-x));
    float flame = (1.0-smoothstep(width*0.18, width*1.3, d)) * smoothstep(0.0, 0.08, x);
    float hot = (1.0-smoothstep(width*0.12, width*0.50, d)) * pow(x, 1.3);
    vec3 fire = mix(vec3(1.0, 0.10, 0.008), vec3(1.0, 0.48, 0.025), smoothstep(0.0, 0.8, x));
    fire = mix(fire, vec3(1.0, 0.95, 0.65), hot * 0.9);
    ALBEDO = fire * 1.8;
    ALPHA = clamp((flame * 0.75 + hot * 0.4) * strength, 0.0, 1.0);
}
