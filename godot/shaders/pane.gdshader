// Windows put on blank walls: dark and shiny by day, some of them lit at night (the last colour number is a dice).
shader_type spatial;
global uniform float night;
void fragment() { ALBEDO = vec3(.035, .045, .055); ROUGHNESS = .08; METALLIC = .35; SPECULAR = .7; EMISSION = vec3(1., .64, .32) * step(COLOR.a, .42 * night) * (.35 + COLOR.a); }
