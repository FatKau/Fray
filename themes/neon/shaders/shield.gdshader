shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Each character guards in their own way. style: 0 hard-light dome, 1 bubble (dolphin),
// 2 veil (ninja), 3 marble shards (bust), 4 fox fire (kitsune).
uniform vec4 colour : source_color = vec4(0.25, 0.9, 1.0, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform int style = 0;
float hex(vec2 p) {
	vec2 s = vec2(1.0, 1.732);
	vec2 a = mod(p, s) - s * 0.5, b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return smoothstep(0.40, 0.48, max(g.x, dot(g, vec2(0.5, 0.866))));
}
vec4 dome(vec2 p) {
	float r = length(p);
	float z = sqrt(max(0.0, 1.0 - r * r));
	float lat = hex(p / (0.45 + 0.55 * z) * 5.0);
	float scan = smoothstep(0.25, 0.0, abs(p.y - (fract(TIME * 0.9) * 2.6 - 1.3)));
	float rim = smoothstep(0.75, 0.98, r);
	vec3 c = mix(seen4(colour).rgb, vec3(1.0, 0.35, 0.85), smoothstep(-0.6, 0.8, p.y));
	return vec4(c + scan * 0.4, (0.10 + lat * 0.45 + rim * 0.7 + scan * 0.2) * smoothstep(1.0, 0.96, r));
}
// A soap bubble: clear middle, wobbling skin, shifting colours and two highlights.
vec4 bubble(vec2 p) {
	float a = atan(p.y, p.x);
	float r = length(p) * (1.0 + sin(a * 3.0 + TIME * 4.0) * 0.025 + sin(a * 5.0 - TIME * 3.0) * 0.018);
	float skin = smoothstep(0.66, 0.93, r);
	vec3 film = 0.72 + 0.28 * cos(6.28318 * (r * 1.6 + a * 0.16 - TIME * 0.25 + vec3(0.0, 0.33, 0.67)));
	vec3 c = mix(vec3(0.55, 0.92, 1.0), film, 0.55);
	float shine = smoothstep(0.20, 0.08, length((p - vec2(-0.38, -0.44)) * vec2(1.0, 1.5)));
	shine += smoothstep(0.09, 0.03, length(p - vec2(0.45, 0.42)));
	// Little bubbles rising inside.
	float fizz = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = fract(TIME * 0.5 + float(i) * 0.213);
		vec2 q = vec2(sin(float(i) * 2.4) * 0.5 + sin(TIME * 2.0 + float(i)) * 0.05, 0.65 - k * 1.3);
		fizz += smoothstep(0.02, 0.0, abs(length(p - q) - 0.055)) * (1.0 - k);
	}
	float alpha = (0.07 + skin * 0.62 + shine * 0.9 + fizz * 0.8) * smoothstep(0.97, 0.93, r);
	return vec4(c + shine + fizz * 0.4, alpha);
}
// A silk veil hanging from a point above the head, its folds swaying.
vec4 veil(vec2 p) {
	float drop = clamp((p.y + 0.86) / 1.72, 0.0, 1.0);
	float sway = sin(p.y * 3.0 - TIME * 3.5) * 0.07 * drop;
	float half_ = 0.14 + 0.62 * pow(drop, 0.55);
	float x = (p.x - sway) / half_;
	float hem = 0.80 + sin(x * 9.0 + TIME * 4.0) * 0.06;
	float inside = step(abs(x), 1.0) * step(-0.86, p.y) * step(p.y, hem);
	float fold = 0.5 + 0.5 * sin(x * 11.0 + sin(p.y * 4.0 - TIME * 2.0) * 1.3);
	float edge = max(smoothstep(0.82, 1.0, abs(x)), smoothstep(hem - 0.07, hem, p.y));
	vec3 c = mix(vec3(0.20, 0.12, 0.48), vec3(0.66, 0.50, 1.0), fold);
	c = mix(c, seen4(colour).rgb, edge);
	return vec4(c, (0.28 + fold * 0.26 + edge * 0.45) * inside);
}
// Slabs of marble circling, gold-veined.
vec4 shards(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * 1.3;
	float k = fract(a / 6.28318 * 7.0);
	float which = floor(a / 6.28318 * 7.0);
	float thick = 0.11 + 0.035 * sin(which * 2.3);
	float slab = step(abs(r - 0.80 - 0.04 * sin(which * 4.1 + TIME * 2.0)), thick) * step(0.12, k) * step(k, 0.86);
	float vein = step(0.9, fract(k * 2.0 + r * 5.0 + which * 0.37));
	vec3 c = mix(vec3(0.78, 0.72, 1.0), vec3(1.0, 0.96, 1.0), step(k, 0.4));
	c = mix(c, vec3(1.0, 0.78, 0.35), vein);
	float haze = smoothstep(0.95, 0.6, r) * smoothstep(0.35, 0.8, r) * 0.18;
	return vec4(c, max(slab * 0.95, haze));
}
// Fox fire: a ring of flickering flame and three little spirit lights.
vec4 foxfire(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float lick = sin(a * 9.0 + TIME * 7.0) * 0.05 + sin(a * 5.0 - TIME * 9.0) * 0.045 + max(0.0, -p.y) * 0.1;
	float ring = smoothstep(0.13, 0.0, abs(r - 0.68 - lick));
	float orbs = 0.0;
	for (int i = 0; i < 3; i++) {
		float t = TIME * 2.6 + float(i) * 2.094;
		orbs += smoothstep(0.16, 0.02, length(p - vec2(cos(t), sin(t)) * 0.74));
	}
	vec3 c = mix(vec3(1.0, 0.32, 0.72), vec3(1.0, 0.82, 0.45), smoothstep(0.55, 0.8, r - lick));
	c = mix(c, vec3(0.75, 0.97, 1.0), clamp(orbs, 0.0, 1.0));
	return vec4(c, clamp(ring * 0.85 + orbs + smoothstep(0.7, 0.2, r) * 0.08, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec4 c = style == 1 ? bubble(p) : style == 2 ? veil(p) : style == 3 ? shards(p) : style == 4 ? foxfire(p) : dome(p);
	COLOR = vec4(shown(c.rgb, c.a * 0.5), washed(c.a * amount));
}
