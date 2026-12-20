shader_type spatial;
render_mode diffuse_burley;

// Defaults reproduce the original studio floor exactly: one tile per metre. The
// plane is 44 metres now so a full 100-foot line lands on floor, which is the
// same tiles seen from further out. The showcase repaints these to the game's
// snow so an effect can be judged under the light it will actually ship in;
// additive glow that reads here disappears on white ground.
uniform vec3 tile_color : source_color = vec3(0.085, 0.13, 0.16);
uniform vec3 grout_color : source_color = vec3(0.025, 0.05, 0.07);
uniform float grid : hint_range(1.0, 64.0) = 44.0;
uniform float mottle : hint_range(0.0, 1.0) = 0.3;
uniform float rough : hint_range(0.05, 1.0) = 0.8;

void fragment() {
 vec2 p = UV * grid;
 vec2 f = abs(fract(p) - 0.5);
 float grout = smoothstep(0.46, 0.49, max(f.x, f.y));
 float variation = fract(sin(dot(floor(p), vec2(12.9898,78.233))) * 43758.5453);
 ALBEDO = mix(tile_color * (1.0 - mottle + variation*mottle), grout_color, grout);
 ROUGHNESS = rough;
}
