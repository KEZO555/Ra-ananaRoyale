shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D map : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cut = .4;
varying vec3 vc;
void vertex() {
	vc = COLOR.rgb * COLOR.rgb * (INSTANCE_CUSTOM.r > 0. ? INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.rgb : vec3(1.));
	vec3 o = MODEL_MATRIX[3].xyz; float ph = o.x * .3 + o.z * .2;
	VERTEX += vec3(sin(TIME * 1.3 + ph + VERTEX.y), sin(TIME * 2.1 + VERTEX.x * 2. + ph) * .4, cos(TIME * 1.1 + ph + VERTEX.x)) * .018 * VERTEX.y;
}
void fragment() {
	vec4 t = texture(map, UV); ALBEDO = mix(vec3(dot(t.rgb, vec3(.3, .6, .1))), t.rgb, .7) * vc * vec3(1.02, .93, .86); ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = cut; ROUGHNESS = .85; SPECULAR = .2;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = ALBEDO * vec3(.34, .42, .2);
}
