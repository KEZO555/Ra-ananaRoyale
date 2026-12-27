// Painted things without pictures: cars, lamps, guns, the parachute. The colour of one instance comes in INSTANCE_CUSTOM.
shader_type spatial;
render_mode cull_disabled;
uniform float rough = .55;
uniform float metal = .25;
uniform float coat = 0.;
uniform bool tint = false;
varying vec3 vc;
void vertex() { vc = COLOR.rgb * COLOR.rgb; if (tint) vc *= INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.rgb; }
void fragment() { ALBEDO = vc; ROUGHNESS = rough; METALLIC = metal; CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = .06; }
