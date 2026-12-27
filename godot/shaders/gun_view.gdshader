// The weapon in the player's hands: drawn close to the eye, so that it never sinks into walls.
shader_type spatial;
uniform float rough = .42;
uniform float metal = .55;
varying vec3 vc;
void vertex() { vc = COLOR.rgb * COLOR.rgb; Z_CLIP_SCALE = .1; }
void fragment() { ALBEDO = vc; ROUGHNESS = rough; METALLIC = metal; }
