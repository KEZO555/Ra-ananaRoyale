// The patch of light under a street lamp that is too far away for a real light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying float far;
void vertex() { far = smoothstep(28., 60., distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz)); VERTEX += (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz) * .003; }
void fragment() { float d = distance(UV, vec2(.5)) * 2.; float k = max(0., 1. - d); ALBEDO = vec3(1., .72, .4) * k * k * .16 * far; }
