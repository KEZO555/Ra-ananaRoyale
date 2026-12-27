// The weapon in the player's hands: drawn close to the eye, so that it never sinks into walls.
shader_type spatial;
uniform float rough = .42;
uniform float metal = .55;
uniform vec4 paint : source_color = vec4(0.);   // the colour the player has chosen, and how strong
uniform vec3 paint2 : source_color = vec3(0.);
varying vec3 vc;
varying vec3 q;
float h3(vec3 p) { p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void vertex() { q = VERTEX; vc = COLOR.rgb * COLOR.rgb; Z_CLIP_SCALE = .1; }
void fragment() {
	float k = h3(floor(q * 55.)) * .6 + h3(floor(q * 140.)) * .4; vec3 c = mix(paint.rgb, paint2, step(.55, k)) * (.55 + 3. * dot(vc, vec3(.33)));
	ALBEDO = mix(vc, c, paint.a); ROUGHNESS = rough; METALLIC = metal; }
