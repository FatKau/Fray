shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Greyscale felt, dyed per player. wear 0 = new, 1 = worn out.
uniform vec4 dye : source_color = vec4(0.89, 0.67, 0.18, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec4 stuffing : source_color = vec4(0.97, 0.93, 0.84, 1.0);
uniform sampler2D trim_map : hint_default_black;  // white = trim colour
uniform sampler2D wear_map : hint_default_white;  // dark frays first, white never
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	t.rgb = seen(t.rgb);
	vec3 c = t.rgb * mix(seen4(dye).rgb, seen4(trim).rgb, texture(trim_map, UV).r) * 1.15;
	float map = texture(wear_map, UV).r;
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float fibre = soft(px * vec2(0.9, 0.25)) * 0.6 + soft(px * 0.35) * 0.4;
	// Fully worn still leaves some dyed felt, so players stay recognisable.
	float w = wear * 0.62 - map + (fibre - 0.5) * 0.12;
	if (map < 0.985 && wear > 0.001) {
		float open = smoothstep(0.0, 0.02, w);
		float rim = open * (1.0 - smoothstep(0.02, 0.09, w));
		c = mix(c, seen4(stuffing).rgb * (0.72 + 0.32 * fibre) * (0.6 + 0.45 * t.r), open);
		c = mix(c, seen4(dye).rgb * 0.4, rim * 0.75);
		t.a *= 1.0 - smoothstep(0.5, 0.56, w);
	}
	COLOR = vec4(shown(mix(c, vec3(1.0), flash), flash * 0.5), t.a) * tint;
}
