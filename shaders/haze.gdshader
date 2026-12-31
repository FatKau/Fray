shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Distance haze that stays solid: the layer is mixed into the sky's colour, so nothing behind shows through.
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 haze : source_color = vec4(0.5, 0.4, 0.7, 1.0);
uniform float amount = 0.0;
// Darkens, and holds bright parts down, so bullets stand out. The same sum is in backdrop.gdshader and MatchView.tame().
uniform float shade = 1.0;
uniform float cap = 1.0;
vec3 tame(vec3 c) {
	c = min(c, vec3(1.0)) * shade;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	if (l <= cap) return c;
	// Pale skies turn to dusk rather than grey.
	return c * (cap + (l - cap) * 0.3) / l * mix(vec3(1.0), vec3(0.86, 0.86, 1.3), smoothstep(cap, cap + 0.3, l));
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	t.rgb = seen(t.rgb);
	COLOR = vec4(shown(tame(mix(t.rgb * seen4(tint).rgb, seen4(haze).rgb, amount)), 0.0), t.a);
}
