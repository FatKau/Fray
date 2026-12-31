shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Toxic Cloud: fumes that churn and curl in big pixels, lit from the upper left, with bubbles rising and skulls surfacing in them.
// The quad covers REACH times the radius that hurts; the ring of dots sits on that radius.
uniform float reach = 1.2;
uniform vec2 cells = vec2(75.0);
uniform float age = 0.0;                              // seconds, by the game's clock, so it stops and slows with it
uniform float seed = 0.0;
uniform float size = 1.0;                             // how far it has spread
uniform float gone : hint_range(0.0, 1.0) = 0.0;      // how far it has broken up
uniform float kick : hint_range(0.0, 1.0) = 0.0;      // the flare as it bursts or is fed
const vec3 DEEP = vec3(0.24, 0.08, 0.40);
const vec3 DARK = vec3(0.10, 0.42, 0.38);
const vec3 MID = vec3(0.45, 0.85, 0.14);
const vec3 LIT = vec3(0.82, 1.0, 0.22);
const vec3 HOT = vec3(0.96, 1.0, 0.68);
// 9 by 9, a row to a number: 1 is bone.
const int SKULL[9] = int[](124, 254, 511, 307, 307, 511, 238, 124, 84);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * noise(p) + 0.3 * noise(p * 2.1) + 0.15 * noise(p * 4.3); }

// The cloud is a heap of round puffs that roll about each other. Gives which way the surface faces here (xy),
// how thick it is (z), and how far inside the outline this is (w, below 0 for outside).
vec4 heap(vec2 p) {
	vec4 top = vec4(0.0, 0.0, 0.0, -1.0);
	for (int i = 0; i < 13; i++) {
		float f = float(i);
		bool outer = i < 8;
		float own = hash(vec2(f, seed));
		// The outer puffs roll one way and the inner ones the other.
		float way = outer ? f * 6.28318 / 8.0 + age * 0.45 : f * 6.28318 / 5.0 - age * 0.7;
		float wide = (outer ? 0.32 : 0.36) + 0.05 * own + 0.035 * sin(age * (2.0 + own * 2.0) + f * 2.4);
		// Whatever its size, no puff goes past the radius that hurts.
		float out_ = outer ? 0.98 - wide - 0.07 * (0.5 + 0.5 * sin(age * 1.3 + f * 4.1)) : 0.34 + 0.1 * sin(age + f * 1.7);
		vec2 to = p - vec2(cos(way), sin(way)) * out_ * size;
		wide *= mix(0.5, 1.0, size) * (1.0 - gone * (0.35 + 0.65 * own));
		float inside = wide - length(to);
		if (inside <= 0.0) continue;
		float high = sqrt(wide * wide - dot(to, to)) + (outer ? 0.0 : 0.05);
		if (high > top.z) top.xyz = vec3(to / wide, high);
		top.w = max(top.w, inside);
	}
	return top;
}

void fragment() {
	vec2 cell = floor(UV * cells);
	vec2 p = ((cell + 0.5) / cells * 2.0 - 1.0) * reach;
	float dither = (mod(cell.x + cell.y * 2.0, 4.0) - 1.5) / 14.0;
	// Curls the puffs' outlines into fumes.
	vec2 curl = vec2(fbm(p * 5.0 + vec2(seed, age * 0.9)), fbm(p * 5.0 + vec2(age * 0.7, seed + 9.0))) - 0.5;
	vec4 h = heap(p + curl * 0.2);
	float r = length(p);
	vec3 c = DEEP;
	float a = 0.0;
	if (h.w > 0.0) {
		float lit = 0.55 - dot(h.xy, vec2(0.34, 0.52)) + (fbm(p * 7.0 - vec2(0.0, age * 0.8)) - 0.5) * 0.3 + kick * 0.35;
		float step_ = floor(clamp(lit + dither, 0.0, 0.999) * 4.0);
		c = step_ < 1.0 ? DEEP : step_ < 2.0 ? DARK : step_ < 3.0 ? MID : LIT;
		// Thinner in the middle, so whoever is in there can still be seen, and wispy where it ends.
		a = mix(0.36, 0.56, smoothstep(0.2, 0.9, r)) + 0.05 * step_;
		if (h.w < 0.03 && (kick < 0.1 && mod(cell.x + cell.y, 2.0) < 0.5)) a *= 0.35;
		else if (h.w < 0.03 + kick * 0.05) c = mix(c, HOT, max(kick, 0.35));
	}
	// Dots mark exactly how far it reaches.
	float round_ = atan(p.y, p.x) / 6.28318 * 20.0 + age * 0.8;
	if (abs(r - 0.985 * size) < 0.022 && fract(round_) < 0.2) { c = LIT; a = max(a, 0.75); }

	// Bubbles wobble up through it and pop near the top.
	for (int i = 0; i < 5; i++) {
		float f = float(i);
		float b = age * (0.45 + 0.3 * hash(vec2(f, seed))) + hash(vec2(seed, f));
		float up = fract(b), lap = floor(b);
		vec2 at = vec2((hash(vec2(f + lap, seed + 1.0)) - 0.5) * 1.3 + sin(b * 11.0) * 0.03, 0.62 - up * 1.25);
		float wide = (0.05 + 0.05 * hash(vec2(f, lap))) * (0.5 + up);
		float pop = smoothstep(0.88, 1.0, up);
		float away = length(p - at);
		if (abs(away - wide * (1.0 + pop * 1.6)) < 0.02 && (pop == 0.0 || hash(cell) > pop)) { c = HOT; a = 0.85; }
		else if (away < wide && pop == 0.0) { c = mix(c, LIT, 0.45); }
	}

	// Skulls: one at a time drifts up, forms and comes apart again.
	float beat = age / 1.15 + 0.15;
	float turn_ = floor(beat), k = fract(beat);
	vec2 home = (vec2(hash(vec2(turn_, seed)), hash(vec2(seed, turn_ + 3.0))) - 0.5) * vec2(0.95, 0.55) + vec2(0.0, 0.2 - k * 0.35);
	vec2 bit = floor(((p - home) * cells / (2.0 * reach) + vec2(sin(k * 9.0 + floor(p.y * 9.0)) * 0.8, 0.0)) / 2.0) + 4.0;
	if (bit.x >= 0.0 && bit.x < 9.0 && bit.y >= 0.0 && bit.y < 9.0) {
		float there = smoothstep(0.0, 0.3, k) * smoothstep(1.0, 0.6, k) * (1.0 - gone);
		if (((SKULL[int(bit.y)] >> int(bit.x)) & 1) == 1) {
			if (hash(cell + turn_) < there * 1.3 && a > 0.0) { c = mix(c, HOT, 0.8); a = max(a, 0.78 * there); }
		} else if (bit.y > 1.0 && bit.y < 7.0 && bit.x > 0.0 && bit.x < 8.0) { c = mix(c, DEEP, there); a = mix(a, 0.8, there); }
	}

	COLOR = vec4(shown(c, kick * 0.6 + 0.3 * smoothstep(0.85, 1.0, c.g)), a * (1.0 - gone * 0.6));
}
