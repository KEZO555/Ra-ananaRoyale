// Shared by everything the city is built of.
// Colours of vertices are kept as sqrt(colour / K). Boxes are instances of one cube: INSTANCE_CUSTOM holds the half sizes and the scale of the picture.
varying float gy;      // height above the street
varying vec3 wp;       // place in the world
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + 1.), f.x), f.y); }
void box_uv(vec3 v, vec3 n, vec4 b, inout vec2 uv) {
	vec3 q = (v + 1.) * b.xyz * b.w;
	uv = abs(n.y) > .5 ? q.xz : abs(n.z) > .5 ? q.xy : q.zy;
	uv.y = 1. - uv.y;
}
// plaster in the sun of Raanana is cream and grey: the strong oranges of the palette are held back
vec3 calm(vec3 c) { float l = dot(c, vec3(.3, .59, .11)), m = max(c.r, max(c.g, c.b)), s = m > 0. ? (m - min(c.r, min(c.g, c.b))) / m : 0.; return mix(c, l * vec3(1.05, 1., .92), smoothstep(.12, .7, s) * .56); }
// a normal map without stored tangents; uv with v upwards
vec3 bump(vec3 N, vec3 p, vec2 uv, vec2 xy) {
	vec3 q0 = dFdx(p), q1 = dFdy(p); vec2 s0 = dFdx(uv), s1 = dFdy(uv);
	float g = sign(dot(cross(q0, q1), N)); vec3 a = cross(q1, N), b = cross(N, q0);
	vec3 T = (a * s0.x + b * s1.x) * g, B = (a * s0.y + b * s1.y) * g;
	float d = max(dot(T, T), dot(B, B)); float k = d == 0. ? 0. : inversesqrt(d);
	return normalize(T * (xy.x * k) + B * (xy.y * k) + N * sqrt(max(.05, 1. - dot(xy, xy))));
}
