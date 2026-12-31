shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// For a stretched Line2D: UV.x runs along the bolt.
uniform vec4 colour : source_color = vec4(0.72, 0.6, 1.0, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float zig(float x, float s) { float i = floor(x); return mix(hash(i + s), hash(i + 1.0 + s), fract(x)) - 0.5; }
void fragment() {
	float s = floor(TIME * 24.0);
	float y = UV.y - 0.5 + (zig(UV.x * 9.0, s) * 0.6 + zig(UV.x * 23.0, s + 7.0) * 0.25) * sin(UV.x * 3.1416);
	float d = abs(y);
	float core = smoothstep(0.07, 0.02, d);
	float glow = smoothstep(0.35, 0.0, d) * 0.55;
	COLOR = vec4(shown(mix(seen4(colour).rgb, vec3(1.0), core), 1.0), max(core, glow) * amount);
}
