// the wall of the closing circle
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float r; uniform float g;
varying float y; varying float ang;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.), f.x), f.y); }
void vertex() { y = (MODEL_MATRIX * vec4(VERTEX, 1.)).y - g; }
void fragment() {
	float a = UV.x * 6.2832 * r, s = n(vec2(a * .12, y * .09 - TIME * .5)) * .6 + n(vec2(a * .5, y * .3 - TIME * 1.1)) * .4;
	ALBEDO = mix(vec3(.55, .1, .02), vec3(1.4, .6, .1), s); ALPHA = clamp((.2 + .75 * s * s) * smoothstep(150., 0., y) + .5 * smoothstep(3., 0., abs(y - 8.)), 0., .85);
}
