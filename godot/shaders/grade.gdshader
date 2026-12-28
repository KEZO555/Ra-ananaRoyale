// the last touch on the picture: sharpness, contrast, colour, wounds, the zone, the scope
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float hurt; uniform float gas; uniform float scope; uniform float blind;
void fragment() {
	vec2 q = SCREEN_UV - .5, px = SCREEN_PIXEL_SIZE; float r2 = dot(q, q), asp = px.y / px.x; vec2 o = q * r2 * (.003 + hurt * .02);
	vec3 c = vec3(textureLod(scr, SCREEN_UV + o, 0.).r, textureLod(scr, SCREEN_UV, 0.).g, textureLod(scr, SCREEN_UV - o, 0.).b);
	vec3 bl = (textureLod(scr, SCREEN_UV + vec2(px.x, 0), 0.).rgb + textureLod(scr, SCREEN_UV - vec2(px.x, 0), 0.).rgb + textureLod(scr, SCREEN_UV + vec2(0, px.y), 0.).rgb + textureLod(scr, SCREEN_UV - vec2(0, px.y), 0.).rgb) * .25; c += clamp(c - bl, -.08, .08) * .35;
	float ex = max(0., c.r - max(c.g, c.b) - .4); c += vec3(-.3, .28, .22) * ex;   // pure reds glare otherwise
	float l = dot(c, vec3(.299, .587, .114)); c = mix(vec3(l), c, 1.03 - hurt * .5); c = mix(c, c * c * (3. - 2. * c), .2); c *= mix(vec3(.975, 1., 1.02), vec3(1.045, 1., .94), smoothstep(.1, .75, l));
	c = mix(c, vec3(l * 1.12, l * .8, l * .5), gas * .6); c *= 1. - r2 * .42; c = mix(c, vec3(.45, .02, .01) * l * 1.6, hurt * smoothstep(.12, .5, r2));
	if (scope > .5) { vec2 a = abs(q * vec2(asp, 1.)); float d = length(a); c *= 1. - smoothstep(.43, .445, d); if (d < .44 && (a.x < .0009 || a.y < .0009)) c *= .05; if (d < .44 && ((a.x < .0025 && a.y > .12) || (a.y < .0025 && a.x > .12))) c *= .05; if (d < .0025) c = vec3(1., .1, .05); }
	c = mix(c, vec3(1.), blind);
	COLOR = vec4(c + (fract(sin(dot(FRAGCOORD.xy + mod(TIME, 9.) * 60., vec2(12.9898, 78.233))) * 43758.5453) - .5) * .018, 1.);
}
