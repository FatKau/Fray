shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A pixelated fall of water: streaks at three speeds, foam at the lip and mist at the foot.
uniform vec2 cells = vec2(60.0, 90.0);
uniform vec4 deep : source_color = vec4(0.23, 0.28, 0.78, 0.92);
uniform vec4 light : source_color = vec4(0.45, 0.91, 1.0, 1.0);
uniform vec4 foam : source_color = vec4(1.0, 0.93, 1.0, 1.0);
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void fragment() {
	vec2 p = floor(UV * cells);
	float x = p.x + floor(sin(p.y * 0.17 - TIME * 3.0) + 0.5);
	float a = fract(p.y / 26.0 - TIME * (0.7 + hash(x) * 0.5) + hash(x + 7.0));
	float b = fract(p.y / 11.0 - TIME * 1.9 + hash(x * 3.0));
	vec4 c = seen4(deep);
	if (a < 0.35) c = mix(seen4(deep), seen4(light), floor((0.35 - a) / 0.35 * 3.0 + 1.0) / 3.0);
	if (b < 0.10 && hash(x + 31.0) > 0.55) c = seen4(foam);
	float mist = smoothstep(0.72, 1.0, UV.y + sin(x * 0.7 + TIME * 2.0) * 0.03);
	c = mix(c, seen4(foam), floor(mist * 4.0) / 4.0);
	if (UV.y < 0.04 + hash(x + floor(TIME * 8.0)) * 0.03) c = seen4(foam);
	// Ragged sides.
	float side = min(UV.x, 1.0 - UV.x);
	c.a *= step(0.02 + hash(p.y * 0.3 - floor(TIME * 9.0)) * 0.03, side);
	c.a *= 1.0 - smoothstep(0.92, 1.0, UV.y);
	COLOR = vec4(shown(c.rgb, 0.0), c.a);
}
