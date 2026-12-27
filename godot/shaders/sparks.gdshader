// Dust, smoke, sparks. Each one gets its start, speed and age once; the graphics card moves it.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
uniform float now;
uniform float dim = 1.;      // dust and smoke are darker at night, sparks are not
uniform sampler2D flash : source_color;
varying vec4 col; varying float kind;
void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, g = MODEL_MATRIX[2].xyz;   // s: size, growth, life  g: weight, drag, birth
	float t = now - g.z, u = t / max(s.z, .001), k = max(g.y, .01), e = (1. - exp(-k * t)) / k;
	vec3 p = p0 + v * e; p.y -= g.x * (t - e) / k; p.y = max(p.y, INSTANCE_CUSTOM.x);
	float sz = (u < 0. || u >= 1.) ? 0. : (s.x + s.y * u) * .5; kind = INSTANCE_CUSTOM.y; col = vec4(COLOR.rgb, COLOR.a * (1. - u));
	vec4 c = VIEW_MATRIX * vec4(p, 1.); c.xy += VERTEX.xy * 2. * min(sz, -c.z * .45); POSITION = sz > 0. ? PROJECTION_MATRIX * c : vec4(2., 2., 2., 1.);
}
void fragment() {
	if (kind > .5) { vec4 f = texture(flash, UV); ALBEDO = col.rgb * f.rgb; ALPHA = f.a * dot(f.rgb, vec3(.34)); }
	else { ALBEDO = col.rgb * (max(col.r, col.g) > 1. ? 1. : dim); ALPHA = smoothstep(1., .1, length(UV - .5) * 2.) * col.a; }
}
