// Dust, smoke, sparks. Each one gets its start, speed and age once; the graphics card moves it.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
uniform float now;
uniform float dim = 1.;      // dust and smoke are darker at night, sparks are not
uniform sampler2D flash : source_color;
varying vec4 col; varying float kind; varying float age; varying vec2 seed; varying float big;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + 1.), f.x), f.y); }
void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, g = MODEL_MATRIX[2].xyz;   // s: size, growth, life  g: weight, drag, birth
	float t = now - g.z, u = t / max(s.z, .001), k = max(g.y, .01), e = (1. - exp(-k * t)) / k;
	vec3 p = p0 + v * e; p.y -= g.x * (t - e) / k; p.y = max(p.y, INSTANCE_CUSTOM.x);
	float sz = (u < 0. || u >= 1.) ? 0. : (s.x + s.y * u) * .5; kind = INSTANCE_CUSTOM.y; col = vec4(COLOR.rgb, COLOR.a * (1. - u));
	age = u; big = sz; seed = vec2(fract(g.z * 7.31) * 50., float(INSTANCE_ID) * 3.7); vec4 c = VIEW_MATRIX * vec4(p, 1.); float z = min(sz, -c.z * .45);
	if (kind > 2.5) { vec3 w = v * exp(-k * t); w.y -= g.x * t; vec2 q = (VIEW_MATRIX * vec4(w, 0.)).xy; float l = length(q); q = l > .01 ? q / l : vec2(1., 0.); c.xy += q * VERTEX.x * (2. * z + l * .035) + vec2(-q.y, q.x) * VERTEX.y * 2. * max(z * .5, -c.z * .0012); }   // sparks are drawn out along their way
	else if (kind > 1.5) c = VIEW_MATRIX * vec4(p + vec3(VERTEX.x, 0., VERTEX.y) * 2. * sz, 1.);      // a ring on the ground
	else c.xy += VERTEX.xy * 2. * z;
	 POSITION = sz > 0. ? PROJECTION_MATRIX * c : vec4(2., 2., 2., 1.);
}
void fragment() {
	if (kind > .5) { vec4 f = texture(flash, UV); ALBEDO = col.rgb * f.rgb; ALPHA = f.a * dot(f.rgb, vec3(.34)); }
	else if (kind > 2.5) { ALBEDO = col.rgb * (max(col.r, col.g) > 1. ? 1. : dim); ALPHA = col.a * smoothstep(1., .5, abs(UV.y - .5) * 2.) * smoothstep(1., .3, abs(UV.x - .5) * 2.); }
	else if (kind > 1.5) { float r = length(UV - .5) * 2.; ALBEDO = col.rgb * dim; ALPHA = col.a * smoothstep(.55, .9, r) * smoothstep(1., .92, r); }
	else if (big > .22) {      // smoke and fire: torn edges, light from above
		vec2 q = UV - .5; float r = length(q) * 2.; vec2 s = q * 2.6 + seed; float n = n2(s + vec2(0., age * 1.5)) * .62 + n2(s * 2.3 - age) * .38, a = smoothstep(.95, .25, r + (n - .5) * 1.1); bool hot = max(col.r, col.g) > 1.;
		ALBEDO = hot ? col.rgb * mix(.25, 1.25, n) * (1.2 - age) : col.rgb * dim * (.75 + .55 * n - (UV.y - .5) * .5); ALPHA = a * col.a * smoothstep(1., .8, r); }
	else { ALBEDO = col.rgb * (max(col.r, col.g) > 1. ? 1. : dim); ALPHA = smoothstep(1., .1, length(UV - .5) * 2.) * col.a; }
}
