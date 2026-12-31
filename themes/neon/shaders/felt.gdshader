shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Neon chassis. Same inputs as the felt shader: dye = player colour, trim_map = where the lights are,
// wear 0 = whole, 1 = wrecked (dead pixels, torn scanlines, sparking circuits).
uniform vec4 dye : source_color = vec4(0.18, 0.9, 1.0, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 stuffing : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform sampler2D trim_map : hint_default_black;
// Skins repaint parts of the character itself. Alpha 0 leaves a part as it was.
uniform vec4 skin_trim : source_color = vec4(0.0);      // the bands: headband, collar, stripe, laurel
uniform vec4 skin_body : source_color = vec4(0.0);
uniform float skin_cycle = 0.0;                          // 1 = the bands run through the rainbow
// Light and shade painted here, not into the art, so turning a sprite over does not swap them.
uniform float form_light = 0.0;
uniform float rim = 1.0;                                 // 0 for paint and masks, which keep their own colours at the edge
uniform bool mirrored = false;                           // the sprite is flipped left to right
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { tint = COLOR; }
void fragment() {
	vec2 uv = UV;
	float tear = step(1.0 - wear * 0.12, hash(vec2(floor(UV.y * 24.0), floor(TIME * 9.0))));
	uv.x += tear * (hash(vec2(floor(UV.y * 24.0), 1.0)) - 0.5) * 0.14 * wear;
	vec4 t = texture(TEXTURE, uv);
	t.rgb = seen(t.rgb);
	float light = texture(trim_map, uv).r;
	vec3 c = t.rgb;
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0 - UV.y * 12.0);
	// Repaint the body by its own shading. Ink outlines and warm skin tones are left alone.
	float lum = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	float paint = (1.0 - light) * step(0.07, lum) * step(t.r, t.b) * seen4(skin_body).a;
	c = mix(c, seen4(skin_body).rgb * (0.3 + lum * 1.1), paint);
	vec3 band = mix(seen4(dye).rgb, seen4(skin_trim).rgb, seen4(skin_trim).a);
	vec3 rainbow = 0.6 + 0.4 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + TIME * 0.35 + UV.y * 1.5));
	band = mix(band, rainbow, skin_cycle);
	c = mix(c, band * (0.45 + t.r * 0.75) * pulse, light);
	// Lit from the upper left of the screen, in three tones dithered at the art's pixel size.
	vec2 art = floor(UV * 64.0);
	float sx = mirrored ? 63.0 - art.x : art.x;
	float shade = (sx - 14.0) / 38.0 * 0.75 + (art.y - 10.0) / 44.0 * 0.25 + (mod(art.x + art.y, 2.0) - 0.5) * 0.09;
	// Warm skin is left clean: a band of shade across a face reads as a smudge.
	float form = form_light * (1.0 - light) * step(0.07, lum) * step(t.r, t.b);
	c = mix(c, mix(c, vec3(1.0), 0.38), form * step(shade, 0.34));
	c = mix(c, c * vec3(0.55, 0.5, 0.78), form * step(0.62, shade));
	// Rim light in the player's colour.
	vec2 o = TEXTURE_PIXEL_SIZE * 5.0;
	float inner = texture(TEXTURE, uv + vec2(o.x, 0)).a * texture(TEXTURE, uv - vec2(o.x, 0)).a * texture(TEXTURE, uv + vec2(0, o.y)).a * texture(TEXTURE, uv - vec2(0, o.y)).a;
	c = mix(c, seen4(dye).rgb, (1.0 - inner) * t.a * 0.55 * rim);
	vec2 block = floor(UV * 20.0);
	float dead = step(hash(block), wear * 0.3) * (1.0 - light);
	float spark = step(0.86, hash(block + floor(TIME * 12.0)));
	c = mix(c, mix(vec3(0.03, 0.01, 0.08), vec3(1.0, 0.6, 0.9), spark), dead);
	COLOR = vec4(shown(mix(c, vec3(1.0), flash), max(max(light * 0.4, dead * spark), flash * 0.5)), t.a) * tint;
}
