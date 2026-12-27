// Houses far away: painted windows. UV counts bays and storeys; below zero there are none.
shader_type spatial;
varying vec3 vc;
void vertex() { vc = COLOR.rgb * COLOR.rgb; }
void fragment() {
	vec3 c = vc;
	if (UV.x >= 0.) { vec2 f = fract(UV), d = fwidth(UV) * .75 + .001;
		float w = smoothstep(.24 - d.x, .24 + d.x, f.x) * smoothstep(.74 + d.x, .74 - d.x, f.x) * smoothstep(.3 - d.y, .3 + d.y, f.y) * smoothstep(.78 + d.y, .78 - d.y, f.y);
		w = mix(w, .2, smoothstep(.3, .9, max(d.x, d.y))); c = mix(c, vec3(.075, .09, .1), w * .85); }
	ALBEDO = c; ROUGHNESS = .85;
}
