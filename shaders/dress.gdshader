shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Dyes a dress painted in teal, keeping its four tones. Nothing else on her has more green than red, so nothing else changes.
uniform vec4 colour : source_color = vec4(1.0);
const vec3 INK = vec3(0.071, 0.024, 0.169);
const float MAIN = 0.816;       // how green the dress's main tone is painted
void fragment() {
	vec4 c = seen4(texture(TEXTURE, UV));
	if (c.g > c.r) c.rgb = c.g > 0.9 ? mix(seen(colour.rgb), vec3(1.0), 0.65) : mix(INK, seen(colour.rgb), min(1.0, c.g / MAIN));
	COLOR = vec4(shown(c.rgb, 0.0), c.a);
}
