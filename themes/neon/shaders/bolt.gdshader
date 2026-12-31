shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
uniform vec4 colour : source_color = vec4(0.25, 0.9, 1.0, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float zig(float x, float s) { float i = floor(x); return mix(hash(i + s), hash(i + 1.0 + s), fract(x)) - 0.5; }
void fragment() {
	float s = floor(TIME * 30.0);
	float x = floor(UV.x * 64.0) / 64.0;
	float a = abs(UV.y - 0.5 + zig(x * 11.0, s) * 0.7 * sin(x * 3.1416));
	float b = abs(UV.y - 0.5 + zig(x * 7.0, s + 13.0) * 0.8 * sin(x * 3.1416));
	float core = max(smoothstep(0.06, 0.02, a), smoothstep(0.03, 0.01, b));
	float glow = smoothstep(0.3, 0.0, min(a, b)) * 0.5;
	vec3 c = mix(seen4(colour).rgb, vec3(1.0, 0.31, 0.85), step(b, a));
	COLOR = vec4(shown(mix(c, vec3(1.0), core), 1.0), max(core, glow) * amount);
}
