shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A ring that bends and splits the picture behind it as it grows.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.16, 0.0, abs(r - progress));
	float fade = 1.0 - progress;
	vec2 push = normalize(p + 0.0001) * ring * fade * 45.0 * SCREEN_PIXEL_SIZE;
	vec3 c = seen(vec3(texture(screen, SCREEN_UV - push * 1.5).r, texture(screen, SCREEN_UV - push).g, texture(screen, SCREEN_UV - push * 0.4).b));
	c += mix(vec3(0.18, 0.9, 1.0), vec3(1.0, 0.31, 0.85), 0.5 + 0.5 * sin(atan(p.y, p.x) * 6.0 + TIME * 8.0)) * ring * fade * 1.1;
	COLOR = vec4(shown(c, ring * fade * 0.7), step(r, 1.0) * clamp(ring * 3.0, 0.0, 1.0) * step(0.001, progress));
}
