shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Whole-screen CRT: colour fringing, bloom on bright things, scanlines and an occasional VHS tear.
uniform sampler2D screen : hint_screen_texture, filter_linear;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from = uv - 0.5;
	vec2 fr = from * dot(from, from) * 0.003;
	float peak = hdr_peak();
	vec3 c = min(seen(vec3(texture(screen, uv + fr).r, texture(screen, uv).g, texture(screen, uv - fr).b)), vec3(peak));
	vec3 most = max(c, vec3(1.0));      // bloom spreads light, but never lifts white paint past white
	vec3 bloom = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		vec3 s = min(seen(texture(screen, uv + vec2(cos(a), sin(a)) * SCREEN_PIXEL_SIZE * (i % 2 == 0 ? 6.0 : 12.0)).rgb), vec3(peak));
		bloom += max(s - 0.55, 0.0);
	}
	c += bloom * 0.11;
	c *= 0.975 + 0.025 * sin(FRAGCOORD.y * 2.1);
	c *= 1.0 - dot(from, from) * 0.35;
	c = min(c, most);
	// Neon outshines white on an HDR screen: strong, bright colours, but not whites or anything dim, so walls, words and
	// backdrops stay as they are. What is brighter than white already was lit where it was drawn.
	float top = max(c.r, max(c.g, c.b));
	float pure = (top - min(c.r, min(c.g, c.b))) / max(top, 0.001);
	float neon = smoothstep(0.7, 1.0, top) * smoothstep(0.25, 0.55, pure) * (1.0 - smoothstep(1.02, 1.15, top));
	COLOR = vec4(shown(min(c, vec3(peak)), neon * 0.45), 1.0);
}
