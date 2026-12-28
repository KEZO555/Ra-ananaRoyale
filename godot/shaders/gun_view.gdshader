// The weapon in the player's hands: drawn close to the eye, so that it never sinks into walls.
shader_type spatial;
uniform float rough = .42;
uniform float metal = .55;
uniform vec4 paint : source_color = vec4(0.);   // the colour the player has chosen, and how strong
uniform vec3 paint2 : source_color = vec3(0.);
varying vec3 vc;
varying vec3 q;
float h3(vec3 p) { p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void vertex() { q = VERTEX; vc = COLOR.rgb * COLOR.rgb * 1.2 + .012; Z_CLIP_SCALE = .1; }
void fragment() {
	float k = h3(floor(q * 55.)) * .6 + h3(floor(q * 140.)) * .4; vec3 c = mix(paint.rgb, paint2, step(.55, k)) * (.55 + 3. * dot(vc, vec3(.33)));
	vec3 al = mix(vc, c, paint.a);
	float sc = h3(floor(vec3(q.x * 900., q.y * 900., q.z * 26. + q.y * 60.))), patch_ = smoothstep(.45, .8, h3(floor(q * 38.)) * .5 + h3(floor(q * 90.)) * .5);      // fine scratches along the weapon, and worn places
	float e = clamp(length(fwidth(NORMAL)) * .9, 0., 1.), w = clamp(e * .8 + step(.965, sc) * .22 * patch_, 0., 1.);
	ALBEDO = mix(al, vec3(.42, .41, .39), w * .55); ROUGHNESS = clamp(rough + (patch_ - .5) * .16 - w * .12, .15, 1.); METALLIC = mix(metal, .4, w); RIM = .25; RIM_TINT = .4; }
