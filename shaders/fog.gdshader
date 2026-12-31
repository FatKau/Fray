shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A faint, soft haze drifting between the islands. No hard edges: it fades out at every side.
uniform vec4 colour : source_color = vec4(0.82, 0.76, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.2;
uniform vec2 scale = vec2(6.0, 2.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * scale;
	float n = 0.6 * noise(p + vec2(TIME * 0.05, 0.0)) + 0.3 * noise(p * 2.3 - vec2(TIME * 0.08, TIME * 0.01))
		+ 0.1 * noise(p * 5.0 + vec2(TIME * 0.12, 0.0));
	float edge = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.55, UV.y) * smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	COLOR = vec4(shown(seen4(colour).rgb, 0.0), washed(smoothstep(0.25, 0.85, n) * edge * strength));
}
