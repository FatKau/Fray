shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/hdr.gdshaderinc"
// A scanning pod of light: hex lattice wrapped round a cylinder, two rising helices, motes and a base ring.
uniform float power : hint_range(0.0, 1.0) = 0.2;     // wakes up when someone stands in it
uniform float surge : hint_range(0.0, 1.0) = 0.0;     // the flash of a class change
uniform float glow = 0.0;                             // overall strength; a fade has to be done here
uniform vec4 tint : source_color = vec4(0.73, 0.4, 1.0, 1.0);
uniform vec4 strand_a : source_color = vec4(0.18, 0.9, 1.0, 1.0);
uniform vec4 strand_b : source_color = vec4(1.0, 0.31, 0.85, 1.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float hex(vec2 p) {
	vec2 s = vec2(1.0, 1.732);
	vec2 a = mod(p, s) - s * 0.5, b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return smoothstep(0.42, 0.49, max(g.x, dot(g, vec2(0.5, 0.866))));
}
void fragment() {
	vec2 cells = vec2(75.0, 130.0);
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	float x = uv.x * 2.0 - 1.0;
	float side = sqrt(max(0.0, 1.0 - x * x));
	float round_ = asin(clamp(x, -1.0, 1.0));
	float fade = smoothstep(0.0, 0.25, uv.y) * step(abs(x), 0.98);
	vec3 cyan = seen4(strand_a).rgb, pink = seen4(strand_b).rgb;
	vec3 c = seen4(tint).rgb * (0.12 + pow(abs(x), 6.0) * 0.6) * fade;
	c += seen4(tint).rgb * hex(vec2(round_ * 4.0 + TIME * 0.7, uv.y * 14.0 - TIME * 0.4)) * (0.25 + 0.75 * step(0.86, hash(floor(vec2(round_ * 4.0 + TIME * 0.7, uv.y * 8.0)) + floor(TIME * 3.0)))) * fade * 0.2;
	for (int i = 0; i < 2; i++) {
		float ph = uv.y * 11.0 + TIME * 1.6 + float(i) * 3.14159;
		float strand = smoothstep(0.11, 0.02, abs(x - sin(ph) * 0.82));
		c += mix(cyan, pink, float(i)) * strand * 0.4 * (0.45 + 0.55 * step(0.0, cos(ph))) * fade;
	}
	float scan = smoothstep(0.045, 0.0, abs(uv.y - (1.0 - fract(TIME * 0.35))));
	c += mix(cyan, vec3(1.0), 0.4) * scan * side * 0.35;
	vec2 mote = floor(vec2(uv.x * 26.0, uv.y * 40.0 + TIME * (6.0 + floor(uv.x * 26.0))));
	c += vec3(1.0) * step(0.992, hash(mote)) * fade * side;
	float base = smoothstep(0.035, 0.0, abs(length(vec2(x, (uv.y - 0.94) * 16.0)) - 0.9) - 0.04);
	c += mix(cyan, pink, 0.5 + 0.5 * sin(TIME * 4.0 + round_ * 6.0)) * base * 0.9;
	float band = smoothstep(0.09, 0.0, abs(uv.y - (1.0 - surge)));
	c += (vec3(1.0) * band * 2.5 + seen4(tint).rgb * surge * 0.9) * step(0.001, surge) * side;
	COLOR = vec4(shown(c * (0.35 + 0.65 * power + surge) * glow, 0.4 + surge), 1.0);
}
