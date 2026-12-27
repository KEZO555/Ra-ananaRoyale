shader_type canvas_item;
void fragment() { COLOR = texture(TEXTURE, UV); COLOR.a *= smoothstep(.5, .494, distance(UV, vec2(.5))); }
