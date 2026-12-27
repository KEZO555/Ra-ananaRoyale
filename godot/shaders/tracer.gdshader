shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, blend_add;
uniform float now;
varying float on;
void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz, d = MODEL_MATRIX[0].xyz; vec2 b = MODEL_MATRIX[1].xy; float q = (now - b.x) * 420., l = b.y, h = min(q, l), t = max(0., q - 9.);
	on = (q >= 0. && t < l) ? 1. : 0.; vec3 p = a + d * mix(t, h, VERTEX.x + .5), side = normalize(cross(d, CAMERA_POSITION_WORLD - p)); float w = max(.011, distance(p, CAMERA_POSITION_WORLD) * .0009);
	POSITION = on > 0. ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + side * VERTEX.y * 2. * w, 1.) : vec4(2., 2., 2., 1.);
}
void fragment() { ALBEDO = vec3(4., 2.4, .9); ALPHA = .8 * on; }
