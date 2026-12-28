float sh(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float sn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(sh(i), sh(i + vec2(1, 0)), f.x), mix(sh(i + vec2(0, 1)), sh(i + 1.), f.x), f.y); }
float fb(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 5; i++) { s += a * sn(p); p = p * 2.03 + 7.1; a *= .5; } return s; }
// where a ray meets the layer of clouds, which bends down behind the horizon
vec2 lay(vec3 d) { float y = max(d.y, 0.) * 5.; return d.xz * (sqrt(y * y + 11.) - y) * 1.35; }
// clouds of a wet day; a night with stars
vec3 grey(vec3 d, float time) { float y = max(d.y, 0.); vec2 p = d.xz / (y + .2) + time * .008; float f = fb(p * 1.1 + fb(p * .6)); return mix(vec3(.5, .54, .58), vec3(.27, .3, .35) + .26 * f, smoothstep(0., .3, y)); }
vec3 dark(vec3 d, vec3 moon, float time) {
	float y = max(d.y, 0.), m = max(dot(d, moon), 0.); vec3 c = mix(vec3(.13, .15, .21), vec3(.03, .045, .1), pow(clamp(y * 1.3, 0., 1.), .5)) + vec3(.10, .13, .2) * pow(m, 24.);
	if (d.y > .015) { vec2 p = d.xz / (d.y + .12) * 1.15 + time * .004; float k = smoothstep(.52, .8, fb(p * 1.3 + fb(p * .7) * .8)) * smoothstep(.015, .2, d.y);
		if (time > 0.) { vec3 g = d * 170.; vec3 i = floor(g); float r = sh(i.xy + i.z * 17.3); c += vec3(.8, .87, 1.) * step(.9965, r) * smoothstep(.45, .1, length(fract(g) - .5)) * (.4 + .6 * sh(i.yz)) * smoothstep(.03, .3, d.y); }
		c = mix(c, vec3(.05, .06, .09) + vec3(.16, .19, .26) * pow(m, 8.), k * .85); }
	return c;
}
vec3 heaven(vec3 d, vec3 sun, float time, vec3 mood) {
	if (mood.z > .5) return grey(d, time);
	if (mood.y > .5) return dark(d, sun, time);
	float y = max(d.y, 0.), m = max(dot(d, sun), 0.), low = .5 + .5 * dot(d, sun); vec3 c = mix(mix(vec3(.72, .66, .56), mix(vec3(.46, .38, .44), vec3(1.15, .6, .32), low), mood.x), mix(vec3(.19, .33, .57), vec3(.12, .19, .33), mood.x), pow(clamp(y * 1.25, 0., 1.), .48));
	c += vec3(1., .55, .22) * pow(m, 6.) * .38 * (1. - y) + vec3(1., .8, .5) * pow(m, 60.) * .7;
	if (d.y > .015) { vec2 p = lay(d) + time * .004; float b = fb(p * .8) * 1.1, f = fb(p * 1.5 + b), k = smoothstep(.5, .74, f) * smoothstep(.02, .16, d.y), l = fb(p * 1.5 + sun.xz * .22 + b);
		vec3 cc = mix(mix(vec3(.62, .64, .7), vec3(.36, .3, .36), mood.x), mix(vec3(1.3, 1.18, 1.02), vec3(1.35, .78, .52), mood.x), clamp(.75 + (f - l) * 3.2, 0., 1.)); cc += vec3(1.4, .9, .5) * pow(m, 10.) * (1. - k); c = mix(c, cc, k * .86); }
	return d.y < 0. ? mix(c, vec3(.33, .3, .25), smoothstep(0., -.12, d.y)) : c;
}
