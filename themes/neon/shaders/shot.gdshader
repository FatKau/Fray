shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A crackling energy slug. Tint with modulate.
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float core = smoothstep(0.34, 0.0, length((UV - 0.5) * vec2(1.0, 2.2)));
	float flicker = 0.85 + 0.15 * sin(TIME * 45.0 + UV.x * 20.0);
	COLOR = vec4(shown(mix(seen(COLOR.rgb), vec3(1.0), core), 0.8), t.a * COLOR.a * flicker);
}
