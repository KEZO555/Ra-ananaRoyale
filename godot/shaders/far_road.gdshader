shader_type spatial;
render_mode cull_disabled, shadows_disabled;
varying vec3 vc;
uniform float K = 1.;
global uniform float wet;
void vertex() { vc = COLOR.rgb * COLOR.rgb * .72; VERTEX += (CAMERA_POSITION_WORLD - VERTEX) * .0025; VERTEX.y += .05; NORMAL = vec3(0., 1., 0.); }
void fragment() { ALBEDO = vc * mix(1., .62, wet); ROUGHNESS = mix(.95, .4, wet); NORMAL = normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz); }
