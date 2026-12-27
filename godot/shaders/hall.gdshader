// The inside of entrance halls: one material for everything. UV2.x says what it is made of (see the list in halls.gd), UV is in metres.
shader_type spatial;
render_mode cull_disabled;
varying vec3 vc;
varying flat int kind;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + 1.), f.x), f.y); }
// joints between tiles, softened with distance
float joint(vec2 u, float w) { vec2 q = abs(fract(u) - .5), a = fwidth(u) + 1e-4; vec2 e = smoothstep(.5 - w - a, .5 - w + a * .5, q) * clamp(w * 2.5 / a, 0., 1.); return max(e.x, e.y); }
void vertex() { vc = COLOR.rgb * COLOR.rgb; kind = int(UV2.x + .5); }
void fragment() {
	vec3 c = vc; float r = .85, m = 0.; float g = n2(UV * 2.3) * .6 + n2(UV * 9.) * .4;
	if (kind == 0) c *= mix(.95, 1.03, g);
	else if (kind == 1) { vec2 u = UV / .6; float s = h2(floor(UV * 90.)); c *= mix(.93, 1.05, h2(floor(u))) * mix(1., mix(.82, 1.12, s), clamp(1. - fwidth(UV.x) * 60., 0., 1.)); c *= 1. - .35 * joint(u, .008); c *= mix(.82, 1.04, g); r = .38; }
	else if (kind == 2) { float a = n2(UV * vec2(3., 40.)) * .6 + n2(UV * vec2(1.5, 14.)) * .4; c *= mix(.8, 1.14, a); r = .55; }
	else if (kind == 3) { c *= mix(.92, 1.05, n2(UV * vec2(2., 90.))); r = .38; m = .7; }
	else if (kind == 5) { c *= mix(.8, 1.1, h2(floor(UV * 180.))); r = 1.; }
	else if (kind == 7) { c *= .75 + .4 * step(.35, fract(UV.y * 9.)); r = .5; }
	else if (kind == 8) { vec2 u = UV / .3; c *= mix(.92, 1.06, h2(floor(u))) * (1. - .3 * joint(u, .012)); r = .3; }
	ALBEDO = c; ROUGHNESS = r; METALLIC = m; SPECULAR = .4;
	AO = .55; // the sky does not light a room as it lights the street
	EMISSION = c * .11; // light thrown back by the other walls: the lamps only light what faces them
	if (kind == 4) { EMISSION = vc * 2.2; }
}
