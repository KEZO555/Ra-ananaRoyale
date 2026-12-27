shader_type sky;
#include "skycore.gdshaderinc"
void sky() {
	vec3 c = heaven(EYEDIR, LIGHT0_DIRECTION, AT_CUBEMAP_PASS ? 0. : TIME);
	if (!AT_CUBEMAP_PASS) c += vec3(26., 19., 11.) * smoothstep(.99965, .9999, dot(EYEDIR, LIGHT0_DIRECTION));
	COLOR = c;
}
