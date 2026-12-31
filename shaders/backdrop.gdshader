shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
uniform vec4 top : source_color = vec4(0.16, 0.1, 0.2, 1.0);
uniform vec4 bottom : source_color = vec4(0.27, 0.27, 0.45, 1.0);
void fragment() {
	vec2 p = FRAGCOORD.xy;
	float weave = (sin(p.x * 1.2) * 0.5 + sin(p.y * 1.2) * 0.5) * 0.008;
	float quilt = min(abs(fract((p.x + p.y) / 260.0) - 0.5), abs(fract((p.x - p.y) / 260.0) - 0.5));
	float along = step(0.4, fract((p.x) / 16.0));
	COLOR = vec4(shown(mix(seen4(top).rgb, seen4(bottom).rgb, UV.y) + weave + smoothstep(0.008, 0.004, quilt) * along * 0.06, 0.0), 1.0);
}
