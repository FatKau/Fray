shader_type canvas_item;
render_mode blend_add;
#include "res://shaders/hdr.gdshaderinc"
// A one-off iridescent gleam: two diagonal bands sweep across, leaving twinkling pixel stars.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(160.0, 180.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 hue(float h) { return 0.62 + 0.38 * cos(6.28318 * (h + vec3(0.0, 0.33, 0.67))); }
void fragment() {
	vec2 cell = floor(UV * size / 4.0);
	vec2 uv = (cell + 0.5) * 4.0 / size;
	vec2 p = uv * 2.0 - 1.0;
	float soft = smoothstep(1.0, 0.55, length(p));
	float diag = (uv.x + uv.y) * 0.5;
	float head = progress * 1.7 - 0.3;
	float band = smoothstep(0.09, 0.0, abs(diag - head));
	vec3 c = mix(vec3(1.0), hue(diag * 0.8), 0.6) * band * 0.35;
	// Stars light up behind the band, each with a little cross.
	vec2 g = floor(cell / 5.0), o = mod(cell, 5.0) - 2.0;
	float arm = step(min(abs(o.x), abs(o.y)), 0.5) * step(abs(o.x) + abs(o.y), 1.0 + floor(hash(g) * 2.0));
	float twinkle = max(0.0, sin(progress * 22.0 + hash(g * 3.1) * 6.28));
	c += mix(vec3(1.0), hue(hash(g)), 0.5) * arm * step(0.93, hash(g * 1.7)) * twinkle * step(diag, head) * 0.6;
	float fade = smoothstep(0.0, 0.08, progress) * smoothstep(1.0, 0.7, progress);
	COLOR = vec4(shown(c * fade * soft, 0.8), 1.0);
}
