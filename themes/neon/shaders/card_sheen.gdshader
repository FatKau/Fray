shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Holographic foil: rainbow bands within the palette, a moving glint and pixel sparkles.
uniform float strength : hint_range(0.0, 1.0) = 0.35;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float wave = UV.x * 1.4 + UV.y * 0.9 + sin(UV.y * 8.0 + TIME) * 0.05;
	float k = 0.5 + 0.5 * sin(wave * 7.0 - TIME * 2.0);
	vec3 c = mix(vec3(0.18, 0.9, 1.0), vec3(1.0, 0.31, 0.85), k);
	float band = fract(TIME * 0.4) * 2.8 - 0.6;
	float glint = smoothstep(0.14, 0.0, abs(wave - band));
	float spark = step(0.988, hash(floor(UV * vec2(64.0, 30.0)) + floor(TIME * 6.0)));
	COLOR = vec4(shown(mix(c, vec3(1.0), glint + spark), 0.0), washed((0.10 + glint * 0.6 + spark * 0.8) * strength));
}
