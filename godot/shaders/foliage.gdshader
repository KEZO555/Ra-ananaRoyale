// Leaves of the trees made by tools/plants.gd. Their normals point out of the crown, so a crown is lit as one round body; COLOR holds how deep in the crown a leaf is, UV2 a dice.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D map : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tone = vec3(1.);
uniform float cut = .42;
uniform float sway = 1.;
varying vec3 vc;
void vertex() {
	vc = COLOR.rgb * COLOR.rgb * (INSTANCE_CUSTOM.r > 0. ? INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.rgb : vec3(1.));
	vec3 o = MODEL_MATRIX[3].xyz; float ph = o.x * .3 + o.z * .2, h = VERTEX.y;
	VERTEX += vec3(sin(TIME * 1.1 + ph), 0., cos(TIME * .9 + ph)) * .0016 * h * h * sway + vec3(sin(TIME * 2.6 + UV2.x * 40. + h), sin(TIME * 3.1 + UV2.x * 70.), cos(TIME * 2.3 + UV2.x * 55.)) * .022 * (1. - UV.y) * sway;
}
void fragment() {
	vec4 t = texture(map, UV); vec2 s = vec2(textureSize(map, 0)), a = dFdx(UV) * s, b = dFdy(UV) * s; float lod = max(0., .5 * log2(max(dot(a, a), dot(b, b))));
	ALBEDO = t.rgb * vc * tone; ALPHA = min(1., t.a * (1. + lod * .22)); ALPHA_SCISSOR_THRESHOLD = cut; ROUGHNESS = .7; SPECULAR = .25; BACKLIGHT = ALBEDO * vec3(.42, .5, .2);
	if (!FRONT_FACING) NORMAL = -NORMAL; // Godot turns the normal of a back side: turn it again, it belongs to the crown
}
