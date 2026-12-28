// The hills: grass or paving, by a picture drawn from the map.
shader_type spatial;
#include "core.gdshaderinc"
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pav : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_disable, filter_linear_mipmap;
global uniform float wet;
uniform vec4 area;   // x0, z0, width, depth
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	vec2 g = wp.xz, m = (g - area.xy) / area.zw; float mk = any(lessThan(m, vec2(0.))) || any(greaterThan(m, vec2(1.))) ? .8 : texture(mask, m).r;
	float nn = n2(g * .12) * .5 + n2(g * .6) * .3 + n2(g * 3.) * .2, gr = smoothstep(.42, .5, mk + (nn - .5) * .7);
	vec3 p = texture(pav, g / 1.25).rgb; p = mix(vec3(dot(p, vec3(.33))), p, .45) * vec3(1.75, 1.7, 1.6);
	vec3 a = texture(grass, g / 3.).rgb * mix(vec3(.68, .7, .5), vec3(.56, .66, .42), smoothstep(.55, .95, mk)) * mix(.7, 1.2, nn);
	a = mix(a, vec3(.2, .155, .095) * (.7 + a.g), smoothstep(.62, .74, n2(g * .21 + 9.) * .75 + n2(g * 1.7) * .25) * .7);      // bare earth here and there
	a *= mix(.86, 1.08, n2(g * .035 + 4.));
	ALBEDO = mix(p, a, gr) * mix(1., .66, wet); ROUGHNESS = mix(1., mix(.45, .8, gr), wet); SPECULAR = .2;
	NORMAL = bump(NORMAL, VERTEX, vec2(g.x, -g.y) / 3., (texture(grass_n, g / 3.).xy * 2. - 1.) * gr);
}
