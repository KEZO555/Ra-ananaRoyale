float sh(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float sn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(sh(i), sh(i + vec2(1, 0)), f.x), mix(sh(i + vec2(0, 1)), sh(i + 1.), f.x), f.y); }
float fb(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 5; i++) { s += a * sn(p); p = p * 2.03 + 7.1; a *= .5; } return s; }
vec3 heaven(vec3 d, vec3 sun, float time) {
	float y = max(d.y, 0.), m = max(dot(d, sun), 0.); vec3 c = mix(vec3(.72, .66, .56), vec3(.13, .27, .56), pow(clamp(y * 1.25, 0., 1.), .48));
	c += vec3(1., .55, .22) * pow(m, 6.) * .38 * (1. - y) + vec3(1., .8, .5) * pow(m, 60.) * .7;
	if (d.y > .015) { vec2 p = d.xz / (d.y + .12) * 1.15 + time * .004; float f = fb(p * 1.3 + fb(p * .7) * .8), k = smoothstep(.5, .78, f) * smoothstep(.015, .2, d.y), l = fb(p * 1.3 + sun.xz * .35 + fb(p * .7) * .8);
		vec3 cc = mix(vec3(.5, .52, .6), vec3(1.5, 1.28, 1.02), clamp(.75 + (f - l) * 3.2, 0., 1.)); cc += vec3(1.4, .9, .5) * pow(m, 10.) * (1. - k); c = mix(c, cc, k * .82); }
	return d.y < 0. ? mix(c, vec3(.33, .3, .25), smoothstep(0., -.12, d.y)) : c;
}
