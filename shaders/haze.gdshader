shader_type canvas_item;
// Distance haze that stays solid: the layer is mixed into the sky's colour, so nothing behind shows through.
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 haze : source_color = vec4(0.5, 0.4, 0.7, 1.0);
uniform float amount = 0.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(mix(t.rgb * tint.rgb, haze.rgb, amount), t.a);
}
