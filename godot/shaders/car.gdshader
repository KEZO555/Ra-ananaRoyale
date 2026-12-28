// A parked or driven car. The body made by tools/autos.gd is smooth; everything on it (windows, gaps, lamps, grille, plate, wheels) is drawn here from the place on the car, so it stays sharp at any size.
// The car looks towards -z. UV.x: 0..1 from the sill to the belt line, 1..2 the slanted side above it, 2..3 the top up to the middle. UV.y: height of the cabin here. UV2.x: 0 body, 1 wheel, 2 black, 3 paint only. The paint comes in INSTANCE_CUSTOM.
shader_type spatial;
render_mode cull_disabled;
uniform vec4 ends;       // front, rear, belt line, height of the bonnet's edge
uniform vec4 doors;      // front gap, middle post, rear gap, rear post
uniform vec4 screen;     // windscreen from, to, rear window from, to
uniform vec4 wheels;     // front axle, rear axle, radius of the arch, height of the axle
uniform float suv = 0.;  // black plastic below, a glass roof
varying vec3 p;
varying vec3 vc;
varying vec3 on;
void vertex() { p = VERTEX; on = NORMAL; vc = INSTANCE_CUSTOM.r > 0. || INSTANCE_CUSTOM.g > 0. || INSTANCE_CUSTOM.b > 0. ? INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.rgb : vec3(.6); }
float in_(float d) { float w = fwidth(d) * .75 + 1e-5; return smoothstep(-w, w, d); }                 // 1 where d > 0
float line(float d, float w) { float f = fwidth(d) * .75 + 1e-5; return smoothstep(w + f, w - f, abs(d)) * min(1., w / f); }
float box(vec2 q, vec2 h, float r) { vec2 d = abs(q) - h + r; return in_(r - length(max(d, 0.)) - min(max(d.x, d.y), 0.)); }
void fragment() {
	vec3 c = vc, e = vec3(0.); float ro = .3, me = .15, co = 1., sp = .5, a = UV.x, h = UV.y, x = abs(p.x); vec3 n = normalize(on);
	if (UV2.x > .5 && UV2.x < 1.5) {      // wheel: UV holds the place on its face, radius 1
		float r = length(UV), g = atan(UV.y, UV.x) / 6.2832 * 5.; float s = abs(fract(g) - .5), rim = in_(.69 - r);
		float sp_ = max(max(1. - in_(s - .13 - .1 * (1. - r)), in_(.17 - r)), in_(r - .61)); vec3 al = mix(vec3(.42, .43, .45), vec3(.58, .59, .61), smoothstep(.2, .7, r)); c = mix(vec3(.018), mix(vec3(.012), al, sp_), rim); c = mix(c, vec3(.02), line(r - .69, .012)); c = mix(c, vec3(.1), in_(.075 - r));
		ro = mix(.9, mix(.7, .28, sp_), rim); me = .3 * rim * sp_; co = 0.;
	} else if (UV2.x > 1.5 && UV2.x < 2.5) { c = vec3(.016); ro = .75; me = 0.; co = 0.; }
	else if (!FRONT_FACING) { c = vec3(.006); ro = 1.; me = 0.; co = 0.; sp = 0.; }
	else if (UV2.x < .5) {
		float front = in_(-.55 - n.z) * step(p.z, ends.x + .4), back = in_(n.z - .55) * step(ends.y - .4, p.z), gl = 0., dark = 0., zf = p.z - ends.x, zr = ends.y - p.z;
		// windows
		if (h > .02) {
			float up = (a - 1.) * h, dn = (2. - a) * h, side = step(1., a) * step(a, 2.) * in_(up - .035) * in_(dn - .06) * in_(p.z - screen.x - .1) * in_(doors.w - p.z - (a - 1.) * .16);
			float post = line(p.z - doors.y, .045) + line(p.z - doors.z + (a - 1.) * .1, .028); gl = side; dark = max(dark, side * min(1., post));
			float seam = step(1., a) * step(a, 2.) * in_(up - .008) * in_(dn - .035) * in_(p.z - screen.x - .03) * in_(doors.w + .05 - p.z - (a - 1.) * .16) * (1. - side); dark = max(dark, seam);
			float ws = step(2., a) * in_(a - 2.1) * in_(p.z - screen.x) * in_(screen.y - p.z), rw = step(2., a) * in_(a - 2.12) * in_(p.z - screen.z) * in_(screen.w - p.z); gl = max(gl, max(ws, rw));
			dark = max(dark, step(2., a) * step(a, 2.1) * 0.); float edge = ws * (1. - in_(a - 2.15) * in_(p.z - screen.x - .05) * in_(screen.y - .06 - p.z)); dark = max(dark, edge); dark = max(dark, rw * (1. - in_(a - 2.17)));
			if (suv > .5) { float rf = step(2., a) * in_(a - 2.16) * in_(p.z - screen.y - .12) * in_(screen.z - .3 - p.z); gl = max(gl, rf); }
		}
		// gaps
		float body = (1. - front) * (1. - back), low = step(a, 1.02), dz = min(abs(p.z - doors.x), min(abs(p.z - doors.y), abs(p.z - doors.z + .05 * a)));
		float gap = line(dz, .005) * low * step(.17, a) + line(a - .17, .006) * step(a, .5) * in_(p.z - doors.x) * in_(doors.z - p.z); gap += line(a - 2.07, .012) * step(p.z, screen.x) * step(ends.x + .12, p.z) + line(zf - .13, .005) * step(2.07, a) + line(zr - .16, .005) * step(2.07, a) * (1. - suv) + line(zf - .52, .004) * low * step(.45, a);
		gap *= body; c = mix(c, vec3(.012), clamp(gap, 0., 1.)); co *= 1. - clamp(gap, 0., 1.);
		c *= mix(1., .82, body * low * smoothstep(.02, 0., abs(a - .62)) * .8);      // a crease along the doors
		// handles
		float hd = max(box(vec2(p.z - doors.y + .2, p.y - ends.z + .13), vec2(.1, .014), .014), box(vec2(p.z - doors.z + .22, p.y - ends.z + .13), vec2(.1, .014), .014)) * low * body, hs = max(box(vec2(p.z - doors.y + .2, p.y - ends.z + .137), vec2(.115, .03), .03), box(vec2(p.z - doors.z + .22, p.y - ends.z + .137), vec2(.115, .03), .03)) * low * body;
		c = mix(c, c * .45, hs); c = mix(c, vc * .9 + .03, hd);
		// black plastic below and round the wheels
		vec2 w1 = p.zy - vec2(wheels.x, wheels.w), w2 = p.zy - vec2(wheels.y, wheels.w); float lip = max(in_(wheels.z + .05 - length(w1)), in_(wheels.z + .05 - length(w2))) * low, sill = in_(.17 - a) * step(a, .9); dark = max(dark, max(sill, lip * suv)); c *= 1. - lip * (1. - suv) * .35;
		float plastic = max(sill, lip * suv);
		// the front
		float nose = step(zf, .62) * step(a, 2.05), yb = ends.w, around = x + zf * .9;
		float lamp = nose * step(p.z, 0.) * in_(p.y - yb + .19 + (around - .5) * -.06) * in_(yb - .055 + (around - .5) * .03 - p.y) * in_(around - .44) * in_(1.2 - around); vec2 lq = vec2(around - .72, p.y - yb + .12);
		vec3 lc = mix(vec3(.05, .055, .06), vec3(.5, .54, .58), max(in_(.034 - length(lq)), in_(.034 - length(lq - vec2(-.11, 0.))))) + vec3(.8, .85, .9) * line(p.y - yb + .066 + (around - .5) * -.03, .008);
		c = mix(c, lc, lamp); ro = mix(ro, .06, lamp); e += vec3(1., .95, .85) * lamp * max(in_(.034 - length(lq)), in_(.034 - length(lq - vec2(-.11, 0.)))) * .12;
		float gr = front * box(vec2(p.x, p.y - yb + .15), vec2(.4, .085), .05), gi = front * box(vec2(p.x, p.y - .3), vec2(.62, .075), .05); float bars = line(fract(p.y * 22.) - .5, .16); c = mix(c, mix(vec3(.012), vec3(.16), bars * gr), max(gr, gi)); float gx = max(gr, gi);
		float ring = front * line(length(p.xy - vec2(0., yb - .15)) - .055, .009); c = mix(c, vec3(.75), ring); me = mix(me, .9, ring);
		float fog = front * in_(.045 - length(vec2(x - .68, p.y - .33))); c = mix(c, vec3(.6), fog);
		// the back
		float tail = step(zr, .5), ar = x + zr * .9, yt = ends.z - .1; float red = tail * step(0., p.z) * step(a, 2.05) * in_(ar - .5) * in_(1.16 - ar) * in_(p.y - yt + .1) * in_(yt + .055 - p.y); float ri = line(p.y - yt + .02, .02) * .6; c = mix(c, mix(vec3(.3, .012, .01), vec3(.62, .05, .03), ri), red); ro = mix(ro, .08, red); e += vec3(.5, .02, .01) * red * (.05 + ri * .1);
		float strip = back * step(x, .52) * line(p.y - yt + .02, .014); c = mix(c, vec3(.32, .33, .34), strip); float hatch = back * (line(x - .8, .004) * step(.5, p.y) + line(p.y - .52, .005) * step(x, .8)); c = mix(c, vec3(.012), hatch); float bb = back * in_(.4 - p.y); plastic = max(plastic, bb * max(suv, in_(.33 - p.y))); dark = max(dark, bb * max(suv, in_(.33 - p.y)));
		// yellow plate: a blue strip and dark digits
		float py = front > .5 ? .43 : .64; vec2 q = vec2(p.x * (front > .5 ? -1. : 1.), p.y - py); float pl = max(front, back) * box(q, vec2(.26, .056), .01); vec2 cell = vec2((q.x + .19) / .0586, (q.y + .034) / .068); float id = floor(cell.x), dg = floor(fract(sin(dot(floor(MODEL_MATRIX[3].xz * 3.) + id * 7.7, vec2(12.99, 78.23))) * 43758.5) * 10.);
		vec2 f = fract(cell) * vec2(1.45, 1.); float ink = 0.;      // seven strokes
		if (id >= 0. && id < 7. && cell.y > 0. && cell.y < 1. && f.x < 1.05) { int k = int(dg); int m = k == 0 ? 119 : k == 1 ? 36 : k == 2 ? 93 : k == 3 ? 109 : k == 4 ? 46 : k == 5 ? 107 : k == 6 ? 123 : k == 7 ? 37 : k == 8 ? 127 : 111; float w = .11;
			if ((m & 1) > 0) ink = max(ink, step(1. - w * 1.4, f.y)); if ((m & 2) > 0) ink = max(ink, step(f.x, w * 1.6) * step(.5, f.y)); if ((m & 4) > 0) ink = max(ink, step(1.05 - w * 1.6, f.x) * step(.5, f.y)); if ((m & 8) > 0) ink = max(ink, step(abs(f.y - .5), w * .7)); if ((m & 16) > 0) ink = max(ink, step(f.x, w * 1.6) * step(f.y, .5)); if ((m & 32) > 0) ink = max(ink, step(1.05 - w * 1.6, f.x) * step(f.y, .5)); if ((m & 64) > 0) ink = max(ink, step(f.y, w * 1.4)); }
		ink = mix(ink, .35, smoothstep(.15, .6, fwidth(cell.x))); vec3 pc = mix(vec3(.86, .6, .04), vec3(.02), ink * step(0., id) * step(id, 6.)); pc = mix(pc, vec3(.02, .07, .4), step(q.x, -.222)); c = mix(c, pc, pl); dark *= 1. - pl; plastic *= 1. - pl; me *= 1. - pl;
		// glass over all: seats behind it, the sky on it
		if (gl > 0.) { float seat = step(a, 2.) * max(box(vec2(p.z - doors.y - .02 - (a - 1.) * .1, (a - 1.) - .42), vec2(.13, .24), .1), box(vec2(p.z - doors.z + .02 - (a - 1.) * .1, (a - 1.) - .38), vec2(.13, .22), .1)); vec3 g = mix(vec3(.02, .026, .028), vec3(.05, .05, .048), seat); g = mix(g, vec3(.045, .042, .038), step(a, 2.) * smoothstep(.35, .1, a - 1.)); c = mix(c, g, gl); ro = mix(ro, .04, gl); me = mix(me, 0., gl); sp = mix(sp, .9, gl); co *= 1. - gl; }
		c = mix(c, vec3(.014), clamp(dark, 0., 1.)); ro = mix(ro, mix(.12, .7, plastic), clamp(dark, 0., 1.)); me *= 1. - clamp(dark, 0., 1.); co *= 1. - max(max(plastic, gx), max(pl, clamp(dark, 0., 1.)));
		// dust near the road
		float du = (1. - gl) * smoothstep(.55, .15, p.y); c = mix(c, vec3(.2, .175, .14), du * .28); ro = mix(ro, .8, du * .4);
	}
	ALBEDO = c; ROUGHNESS = ro; METALLIC = me; SPECULAR = sp; CLEARCOAT = co; CLEARCOAT_ROUGHNESS = .05; EMISSION = e;
}
