shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A skin's eye colour: repaints the face art and keeps its shape.
uniform vec4 colour : source_color = vec4(1.0);
void fragment() { COLOR = vec4(shown(seen4(colour).rgb, 0.0), texture(TEXTURE, UV).a); }
