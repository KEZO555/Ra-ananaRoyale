// the radar: soft dark edge, cut corners
shader_type canvas_item;
void fragment() { vec2 a = abs(UV - .5); COLOR = texture(TEXTURE, UV); COLOR.rgb *= mix(1., .45, smoothstep(.34, .5, max(a.x, a.y))); COLOR.a *= smoothstep(.941, .937, a.x + a.y) * .94; }
