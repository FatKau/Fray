shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.35;
void fragment() {
	float band = fract(TIME * 0.35) * 2.6 - 0.8;
	float d = abs(UV.x + UV.y * 0.35 - band);
	COLOR = vec4(1.0, 0.97, 0.88, smoothstep(0.16, 0.0, d) * strength);
}
