shader_type sky;
#include "skycore.gdshaderinc"
uniform vec3 mood = vec3(0.);   // dusk, night, rain
void sky() {
	vec3 c = heaven(EYEDIR, LIGHT0_DIRECTION, AT_CUBEMAP_PASS ? 0. : TIME, mood);
	if (!AT_CUBEMAP_PASS) { float s = dot(EYEDIR, LIGHT0_DIRECTION); c += mix(vec3(26., 19., 11.) * smoothstep(.99965, .9999, s), vec3(1.5, 1.7, 2.) * smoothstep(.9994, .9996, s), mood.y) * (1. - mood.z); }
	COLOR = c;
}
