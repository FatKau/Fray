shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// The mirror pool: everything above the waterline, flipped, rippled, pixelated and sunk into violet.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float waterline = 0.5;          // screen height of the surface, 0 to 1
uniform vec2 cells = vec2(110.0, 30.0);
uniform vec2 stir[4];                   // x: where someone stands, 0-1 across the pool; y: how fast they move
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(UV * cells);
	vec2 uv = (cell + 0.5) / cells;
	float depth = uv.y;
	// Two crossing swells, plus rings spreading from anyone standing on the water.
	float wave = sin(cell.y * 0.9 - TIME * 2.2 + cell.x * 0.07) * 0.6 + sin(cell.y * 0.37 + TIME * 1.3) * 0.4;
	float ring = 0.0;
	for (int i = 0; i < 4; i++) {
		if (stir[i].x < 0.0) continue;
		float d = length(vec2((uv.x - stir[i].x) * 4.0, depth));
		ring += sin(d * 26.0 - TIME * 7.0) * smoothstep(0.9, 0.0, d) * stir[i].y;
	}
	float push = (wave * depth * 1.6 + ring * 1.4) * 3.0 * SCREEN_PIXEL_SIZE.x;
	// Sampled smoothly: snapping to a screen grid made it crawl while the camera eased to a stop.
	float drop = SCREEN_UV.y - waterline;
	vec2 from = vec2(SCREEN_UV.x + push, waterline - drop - 2.0 * SCREEN_PIXEL_SIZE.y);
	vec3 mirrored = seen(vec3(texture(screen, from + vec2(push * 0.4, 0.0)).r, texture(screen, from).g, texture(screen, from - vec2(push * 0.4, 0.0)).b));
	vec3 deep = vec3(0.10, 0.06, 0.28);
	float dither = (mod(cell.x + cell.y * 2.0, 4.0) - 1.5) / 16.0;
	float sink = clamp(floor((depth * 0.85 + dither) * 5.0) / 5.0, 0.0, 1.0);
	vec3 c = mix(mirrored * vec3(0.85, 0.92, 1.1), deep, sink);
	// Glints that ride the swell, and the bright lip of the surface.
	c += vec3(0.49, 0.98, 1.0) * step(0.985, hash(cell + floor(TIME * 3.0))) * (1.0 - depth);
	c += vec3(1.0, 0.44, 0.81) * step(0.92, wave) * step(0.6, hash(vec2(cell.y, floor(cell.x / 9.0)))) * 0.25;
	if (cell.y < 1.0) c = vec3(0.49, 0.98, 1.0);
	// The rim of the pool curves in at the corners.
	float side = min(uv.x, 1.0 - uv.x);
	COLOR = vec4(shown(c, 0.0), step((depth - 0.55) * 0.12, side));
}
