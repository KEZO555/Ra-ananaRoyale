// Drops around the camera: every one finds its own place, nothing is computed by the processor. They stop at the roofs ("tops", squares of 0.75 m that wrap around).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D tops : filter_nearest, repeat_enable;
global uniform float night;
const float S = 24.;
varying float a;
void vertex() {
	vec3 c = CAMERA_POSITION_WORLD, o = MODEL_MATRIX[3].xyz, fall = vec3(1.4, -11.5, .6);
	vec3 p = c + mod(o + fall * TIME * (.9 + .2 * fract(o.x * 7.)) - c, vec3(S)) - S * .5;
	float t = texelFetch(tops, ivec2(mod(floor(p.xz / .75), vec2(32.))), 0).r, d = distance(p, c);
	a = step(t, p.y) * smoothstep(.5, 2., d) * (1. - smoothstep(S * .36, S * .5, d));
	vec3 up = normalize(-fall), side = normalize(cross(up, c - p));
	vec3 v = p + (side * VERTEX.x * (.007 + d * .0009) + up * VERTEX.y * .62) * step(.001, a);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v, 1.)).xyz;
}
void fragment() { ALBEDO = vec3(.72, .78, .84) * mix(1., .25, night * .5); ALPHA = a * .4 * (1. - abs(UV.x - .5) * 2.); }
