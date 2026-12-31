shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// For pixel sprites: rows slip sideways in bursts, with scanlines and split colours.
uniform float power : hint_range(0.0, 1.0) = 0.5;
uniform float waterline = 2.0;   // screen height below which the sprite is under water
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void fragment() {
	vec2 uv = UV;
	float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
	float beat = floor(TIME * 8.0);
	float burst = step(1.0 - 0.16 * power, hash(beat + 0.5));
	uv.x += burst * step(0.7, hash(floor(row / 4.0) + beat)) * (hash(row + beat) - 0.5) * 0.25;
	uv.x = floor(uv.x / TEXTURE_PIXEL_SIZE.x) * TEXTURE_PIXEL_SIZE.x + TEXTURE_PIXEL_SIZE.x * 0.5;
	vec4 c = texture(TEXTURE, uv);
	c.rgb = seen(c.rgb);
	float side = TEXTURE_PIXEL_SIZE.x * (1.0 + burst * 2.0);
	vec4 ghost_a = texture(TEXTURE, uv + vec2(side, 0)), ghost_b = texture(TEXTURE, uv - vec2(side, 0));
	float edge = max(ghost_a.a, ghost_b.a) * (1.0 - c.a) * power;
	c.rgb = mix(c.rgb, mix(vec3(1.0, 0.31, 0.85), vec3(0.18, 0.9, 1.0), step(ghost_b.a, ghost_a.a)), step(c.a, 0.01));
	c.a = max(c.a, edge);
	c.rgb *= 0.9 + 0.1 * step(0.5, fract(row * 0.5 - TIME * 4.0));
	c.rgb += smoothstep(0.03, 0.0, abs(fract(UV.y - TIME * 0.3) - 0.5)) * 0.35 * power;
	if (SCREEN_UV.y > waterline) c.a = 0.0;
	c *= COLOR.a;
	COLOR = vec4(shown(c.rgb, 0.0), c.a);
}
