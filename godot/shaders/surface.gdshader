// Walls, roofs, pavements, roads.
shader_type spatial;
#include "core.gdshaderinc"
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D nmap : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D emap : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D dcol : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D dnor : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec3 tone = vec3(1.);
uniform float K = 4.;
uniform float rough = 1.;
uniform float metal = 0.;
uniform float emit = 0.;
uniform bool has_n = false;
uniform bool detail = false;
uniform vec3 dscale = vec3(1., 1., .45);
uniform vec2 rep = vec2(1.);
uniform bool mirrored = false;
uniform int grime = 0;        // 1 walls, 2 ground and roofs
uniform float layer = 0.;     // things lying on the ground: which one is on top
global uniform float night;
global uniform float wet;
varying vec3 vc;
void vertex() {
	if (INSTANCE_CUSTOM.w > 0.) { box_uv(VERTEX, NORMAL, INSTANCE_CUSTOM, UV); gy = COLOR.a + VERTEX.y * INSTANCE_CUSTOM.y; }
	else gy = UV2.x == 0. ? 99. : UV2.x - 1.;
	vc = COLOR.rgb;
	if (layer > 0.) { VERTEX.y += .012 * layer; VERTEX += (CAMERA_POSITION_WORLD - VERTEX) * (.0008 + .0007 * layer); }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	vec2 u = vec2(UV.x, 1. - UV.y) * rep, dx = dFdx(u), dy = dFdy(u), w = u;
	if (mirrored) w = 1. - abs(mod(u, 2.) - 1.);
	w.y = 1. - w.y; dx.y = -dx.y; dy.y = -dy.y;
	vec3 tx = textureGrad(map, w, dx, dy).rgb, r = textureGrad(orm, w, dx, dy).rgb;
	vec2 nn = has_n ? textureGrad(nmap, w, dx, dy).xy * 2. - 1. : vec2(0.);
	if (layer == 3.) {      // asphalt: the picture laid twice in different directions, so that its cracks do not repeat; mended squares, worn wheel tracks
		vec2 u2 = mat2(vec2(.79, .61), vec2(-.61, .79)) * u * .43 + .37; vec3 far_ = textureLod(map, w, 9.).rgb, t2 = texture(map, u2).rgb; float k = smoothstep(.35, .65, n2(wp.xz * .06) * .7 + n2(wp.xz * .31) * .3);
		tx = mix(far_, mix(tx, t2, k), .62); vec2 q = wp.xz + n2(wp.xz * .5) * .25, cl = floor(q / 6.5); float h = h2(cl); vec2 f = abs(fract(q / 6.5) - vec2(.3 + .4 * h2(cl + 5.), .5)) - vec2(.08 + .14 * h2(cl + 7.), .1 + .22 * h2(cl + 3.));
		float mend = step(h, .16) * smoothstep(.006, -.006, max(f.x, f.y)); tx = mix(vec3(dot(tx, vec3(.33))), tx, .4) * mix(.6, .74, n2(wp.xz * .035)); tx *= mix(1., .7, mend); r.g = mix(r.g, .8, mend); }
	else if (layer == 1.) {      // pavements: another stone from street to street
		float l = dot(tx, vec3(.3, .59, .11)), z = n2(wp.xz * .007 + 31.); vec3 g = mix(vec3(1.06, 1., .92), vec3(1.14, .97, .84), smoothstep(.3, .7, z)); tx = mix(l * g, tx * .94, mix(.12, .5, smoothstep(.5, .8, z))); tx *= mix(.86, 1.04, h2(floor(wp.xz * 1.6))); tx *= .82; }
	vec3 c = tx * vc * vc * K * tone;
	if (grime == 1) c = calm(c);
	if (grime == 1) { float a = wp.x + wp.z, g = n2(vec2(a * .23, wp.y * .11)) * .75 + n2(vec2(a * 1.1, wp.y * .35)) * .25; c *= mix(.88, 1.05, g); c *= mix(vec3(.66, .63, .58), vec3(1.), smoothstep(-.1, 1.5 + g, gy)); }
	if (grime == 2) { float g = n2(wp.xz * .09) * .6 + n2(wp.xz * .5) * .4; c *= mix(.78, 1.14, g); }
	if (detail) {
		float k = smoothstep(.68, .76, r.g);
		vec3 a = texture(dcol, w * dscale.xy).rgb / max(textureLod(dcol, w * dscale.xy, 11.).rgb, vec3(.05));
		c *= mix(vec3(1.), a, k * dscale.z); nn += (texture(dnor, w * dscale.xy).xy * 2. - 1.) * k * 1.1;
	}
	float ro = r.g * rough;
	if (wet > 0. && (grime == 2 || layer > 0.)) { float pud = smoothstep(.56, .7, n2(wp.xz * .35) * .7 + n2(wp.xz * 1.7) * .3); c *= mix(1., mix(.62, .45, pud), wet); ro = mix(ro, mix(.42, .06, pud), wet); nn *= 1. - pud * wet; }
	ALBEDO = c; ROUGHNESS = ro; METALLIC = r.b * metal; SPECULAR = .5;
	if (has_n || detail) NORMAL = bump(NORMAL, VERTEX, u, nn);
	if (emit > 0.) EMISSION = textureGrad(emap, w, dx, dy).rgb * emit * (1. + night * 1.6);
	if (detail && night > 0.) {      // somebody is at home: every window of the picture (4 by 4) for itself, another choice on every house
		vec2 cell = floor(u * 4.) + floor(vc.rg * 53. + .5) * 3.7; float h = h2(cell);
		EMISSION += step(h, .38 * night) * (1. - smoothstep(.2, .42, r.g)) * mix(vec3(1., .62, .28), vec3(.85, .85, .8), step(.75, h2(cell + 9.))) * (.35 + .75 * h2(cell + 4.)) * mix(.55, 1., r.g * 4.); }
}
