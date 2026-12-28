// Houses far away: painted windows. UV counts bays and storeys; below zero there are none.
shader_type spatial;
global uniform float night;
varying vec3 vc;
vec3 calm(vec3 c) { float l = dot(c, vec3(.3, .59, .11)), m = max(c.r, max(c.g, c.b)), s = m > 0. ? (m - min(c.r, min(c.g, c.b))) / m : 0.; return mix(c, l * vec3(1.05, 1., .92), smoothstep(.12, .7, s) * .56); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { vc = COLOR.rgb * COLOR.rgb; }
void fragment() {
	vec3 c = UV.x >= 0. ? calm(vc) : vc;
	if (UV.x >= 0.) { vec2 f = fract(UV), d = fwidth(UV) * .75 + .001;
		float w = smoothstep(.24 - d.x, .24 + d.x, f.x) * smoothstep(.74 + d.x, .74 - d.x, f.x) * smoothstep(.3 - d.y, .3 + d.y, f.y) * smoothstep(.78 + d.y, .78 - d.y, f.y);
		w = mix(w, .2, smoothstep(.3, .9, max(d.x, d.y))); c = mix(c, vec3(.075, .09, .1), w * .85);
		float k = mix(step(h2(floor(UV) + floor(vc.rg * 53. + .5) * 3.7), .3 * night), .3 * night, smoothstep(.4, 1.2, max(d.x, d.y))); EMISSION = vec3(1., .66, .34) * k * w * mix(.6, .3, smoothstep(.4, 1.2, max(d.x, d.y))); }
	ALBEDO = c; ROUGHNESS = .85;
}
