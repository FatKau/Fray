shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Thimble-style dimpled dome. amount fades it in and out.
uniform vec4 colour : source_color = vec4(0.8, 0.87, 0.95, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec2 g = p / (0.4 + 0.6 * z) * 6.0;
	g.x += mod(floor(g.y), 2.0) * 0.5;
	float dimple = smoothstep(0.38, 0.28, length(fract(g) - 0.5));
	float rim = smoothstep(0.7, 0.97, r);
	float shine = smoothstep(0.5, 0.0, length(p - vec2(-0.35, -0.45)));
	float a = (0.18 + rim * 0.75 + dimple * 0.16 + shine * 0.3) * smoothstep(1.0, 0.96, r);
	COLOR = vec4(shown(seen4(colour).rgb + shine * 0.3 - dimple * 0.12, rim * 0.5), washed(a * amount));
}
