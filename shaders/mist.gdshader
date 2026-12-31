shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Spray billowing off the falls: warped noise that rises and rolls, lit from above, in dithered pixels,
// with a faint rainbow where the light catches it.
uniform vec2 cells = vec2(150.0, 90.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.9;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * noise(p) + 0.3 * noise(p * 2.1) + 0.15 * noise(p * 4.3); }
float density(vec2 uv) {
	// Two warps: one rolls the puffs outwards from the foot, one carries them up.
	vec2 from = vec2(uv.x - 0.5, uv.y - 1.0);
	vec2 q = vec2(uv.x * 5.0 - sign(from.x) * TIME * 0.35, uv.y * 3.5 + TIME * 0.55);
	vec2 w = vec2(fbm(q + TIME * 0.2), fbm(q + 7.3 - TIME * 0.15));
	float puff = fbm(q + w * 2.2);
	float shape = 1.0 - smoothstep(0.15, 1.05, length(from * vec2(2.0, 1.15)));
	return clamp((puff * 1.7 - 0.55 + shape) * shape, 0.0, 1.0);
}
void fragment() {
	vec2 cell = floor(UV * cells);
	vec2 uv = (cell + 0.5) / cells;
	float d = density(uv);
	float lit = clamp((d - density(uv - vec2(0.02, 0.06))) * 2.5 + 0.55, 0.0, 1.0);
	float dither = (mod(cell.x + cell.y * 2.0, 4.0) - 1.5) / 14.0;
	vec3 c = mix(vec3(0.38, 0.30, 0.74), vec3(0.98, 0.90, 1.0), floor(clamp(lit + dither, 0.0, 1.0) * 4.0) / 4.0);
	float r = length((uv - vec2(0.55, 1.05)) * vec2(1.4, 1.0));
	float band = smoothstep(0.07, 0.0, abs(r - 0.72));
	c = mix(c, 0.6 + 0.4 * cos(6.28318 * ((r - 0.72) * 7.0 + vec3(0.0, 0.33, 0.67))), band * 0.55);
	COLOR = vec4(shown(c, 0.0), clamp(floor((d + dither) * 5.0) / 5.0, 0.0, 1.0) * thickness);
}
