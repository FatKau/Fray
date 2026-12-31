shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// A pixel-art bullet with two rims: its owner's colour, then a dark one, so it shows on any background. Tint with modulate.
// The art is drawn 4 pixels to one and needs two art pixels of space all round.
const vec2 STEPS[8] = vec2[](vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1), vec2(1, 1), vec2(-1, 1), vec2(1, -1), vec2(-1, -1));
varying vec4 tint;
void vertex() { tint = COLOR; }
float inside(vec2 uv) { return step(0.0, min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y))); }
void fragment() {
	vec3 own = seen(tint.rgb);
	vec4 t = texture(TEXTURE, UV);
	t.rgb = seen(t.rgb);
	if (t.a < 0.1) {
		vec2 one = TEXTURE_PIXEL_SIZE * 4.0;
		float near = 0.0, far = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 p = UV + STEPS[i] * one, q = p + STEPS[i] * one, r = UV + STEPS[i + 4] * one;
			near = max(near, step(0.1, texture(TEXTURE, p).a) * inside(p));
			far = max(far, max(step(0.1, texture(TEXTURE, q).a) * inside(q), step(0.1, texture(TEXTURE, r).a) * inside(r)));
		}
		t = near > 0.0 ? vec4(own, 1.0) : vec4(0.05, 0.015, 0.12, far);
	}
	COLOR = vec4(shown(t.rgb, smoothstep(0.35, 0.9, max(t.r, max(t.g, t.b))) * 0.8), t.a * tint.a);
}
