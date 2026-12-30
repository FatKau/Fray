shader_type canvas_item;
// A skin's eye colour: repaints the face art and keeps its shape.
uniform vec4 colour : source_color = vec4(1.0);
void fragment() { COLOR = vec4(colour.rgb, texture(TEXTURE, UV).a); }
