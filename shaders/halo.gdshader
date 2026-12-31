shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/hdr.gdshaderinc"
// The shrine's great wheel of light: counter-turning rings of runes, rays and a slow breath.
uniform float cells = 120.0;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float ring(float r, float at, float w) { return step(abs(r - at), w); }
void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x) / 6.28318;
	vec3 pink = vec3(1.0, 0.31, 0.85), cyan = vec3(0.18, 0.9, 1.0);
	vec3 c = vec3(0.0);
	c += pink * ring(r, 0.93, 0.012) + cyan * ring(r, 0.72, 0.01) + pink * ring(r, 0.38, 0.01) * 0.6;
	// Runes: blocks that switch on and off as their ring turns.
	float outer = floor(fract(a + TIME * 0.025) * 48.0);
	c += cyan * ring(r, 0.84, 0.045) * step(0.45, hash(outer + floor(r * 30.0) * 7.0)) * step(fract(fract(a + TIME * 0.025) * 48.0), 0.7);
	float inner = fract(a - TIME * 0.04) * 12.0;
	c += pink * ring(r, 0.58, 0.07) * smoothstep(0.1, 0.0, abs(abs(fract(inner) - 0.5) * 0.5 - (r - 0.51) * 1.6)) * 0.9;
	c += mix(pink, cyan, 0.5 + 0.5 * sin(TIME)) * pow(abs(sin((a + TIME * 0.012) * 6.28318 * 8.0)), 24.0) * smoothstep(1.0, 0.4, r) * step(0.4, r) * 0.35;
	c += pink * smoothstep(0.55, 0.0, r) * (0.18 + 0.06 * sin(TIME * 1.6));
	COLOR = vec4(shown(c * step(r, 1.0), 0.6), 0.4);
}
