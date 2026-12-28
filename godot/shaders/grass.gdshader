// Real blades around the camera. Every tuft finds its own place, height and colour; nothing is computed by the processor.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D roads : filter_linear, repeat_disable;   // red: road, pavement or house
uniform vec4 area;      // x0, z0, width, depth
uniform vec4 spot;      // middle and size of the picture of the roads
uniform float span = 52.;
varying vec3 col;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + 1.), f.x), f.y); }
float hill(vec2 p) {
	vec2 g = (p - area.xy) / 20.; ivec2 i = ivec2(floor(g)); vec2 f = g - vec2(i);
	float a = texelFetch(heights, i, 0).r, b = texelFetch(heights, i + ivec2(1, 0), 0).r, c = texelFetch(heights, i + ivec2(0, 1), 0).r, d = texelFetch(heights, i + ivec2(1, 1), 0).r;
	return f.x + f.y <= 1. ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1. - f.x) + (b - d) * (1. - f.y);
}
void vertex() {
	vec2 cam = CAMERA_POSITION_WORLD.xz, at = MODEL_MATRIX[3].xz; vec2 g = cam + mod(at - cam, vec2(span)) - span * .5;
	g = at + round((cam - at) / span) * span;
	float mk = texture(mask, (g - area.xy) / area.zw).r, nn = n2(g * .12) * .5 + n2(g * .6) * .3 + n2(g * 3.) * .2;
	float ok = step(.47, mk + (nn - .5) * .7) * step(texture(roads, (g - spot.xy) / spot.z + .5).r, .4);
	float r = h2(g * 31.7), e = (.07 + .09 * r) * (.75 + nn * .8), d = distance(g, cam); ok *= 1. - smoothstep(span * .3, span * .49, d);
	float a = r * 6.28; vec3 v = VERTEX * vec3(.6 + e * 1.6, e * 1.35, .6 + e * 1.6) * ok; v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
	float w = sin(TIME * 1.7 + g.x * .35 + g.y * .22) + .5 * sin(TIME * 3.9 + g.x * 1.3); v.xz += w * .09 * VERTEX.y * VERTEX.y * e * 4. * ok;
	vec3 p = vec3(g.x, hill(g) - .015, g.y) + v; float dry = clamp(.75 - clamp((mk - .55) / .4, 0., 1.) * .55 + (r - .5) * .5, 0., 1.);
	col = vec3(.13 + .145 * dry, .185 + .05 * dry, .05 + .035 * dry) * (.62 + .75 * VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.)).xyz; NORMAL = vec3(0., 1., 0.);
}
void fragment() { ALBEDO = col; ROUGHNESS = .9; SPECULAR = .1; NORMAL = normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz); BACKLIGHT = col * .4; }
