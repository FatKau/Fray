shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Readout glass: scanlines, a travelling light round the edge and a faint drifting grid.
uniform vec2 size = vec2(360.0, 270.0);
uniform vec4 tint : source_color = vec4(0.18, 0.9, 1.0, 1.0);
void fragment() {
	vec2 p = UV * size;
	vec2 d = min(p, size - p);
	float edge = step(min(d.x, d.y), 3.0);
	float round_ = atan(UV.y - 0.5, UV.x - 0.5) / 6.28318;
	float runner = pow(fract(round_ * 2.0 - TIME * 0.6), 6.0);
	vec3 c = vec3(0.07, 0.02, 0.18);
	c += seen4(tint).rgb * 0.10 * step(0.94, fract((p.x + TIME * 12.0) / 24.0));
	c += seen4(tint).rgb * 0.10 * step(0.94, fract((p.y - TIME * 8.0) / 24.0));
	c += seen4(tint).rgb * 0.08 * step(0.5, fract(p.y / 4.0));
	c += seen4(tint).rgb * smoothstep(30.0, 0.0, abs(p.y - fract(TIME * 0.45) * (size.y + 60.0) + 30.0)) * 0.22;
	c = mix(c, mix(seen4(tint).rgb, vec3(1.0, 0.31, 0.85), runner) + runner, edge);
	float cut = step(p.x + p.y, 22.0) + step((size.x - p.x) + (size.y - p.y), 22.0);
	COLOR = vec4(shown(c, edge * 0.4), (0.9 - cut) * COLOR.a);
}
