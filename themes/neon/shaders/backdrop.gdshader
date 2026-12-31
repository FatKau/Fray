shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Pixelated vaporwave sky: dithered bands, a sliced sun, wave-scale sea and a rolling grid.
uniform float dream = 0.0;        // 1 = the pale, heavenly sky of the garden
uniform float px = 4.0;
// Per-map mood, set from themes/neon/moods.json.
uniform vec4 sky1 : source_color = vec4(0.04, 0.01, 0.16, 1.0);
uniform vec4 sky2 : source_color = vec4(0.20, 0.05, 0.38, 1.0);
uniform vec4 sky3 : source_color = vec4(0.52, 0.14, 0.58, 1.0);
uniform vec4 sky4 : source_color = vec4(1.0, 0.44, 0.81, 1.0);
uniform vec4 sun_top : source_color = vec4(0.95, 0.94, 1.0, 1.0);
uniform vec4 sun_low : source_color = vec4(1.0, 0.25, 0.75, 1.0);
uniform float sun_size = 0.21;
uniform vec4 sea_near : source_color = vec4(0.22, 0.10, 0.46, 1.0);
uniform vec4 sea_far : source_color = vec4(0.05, 0.02, 0.17, 1.0);
uniform vec4 glint_colour : source_color = vec4(1.0, 0.45, 0.82, 1.0);
uniform float clouds = 0.0;
uniform vec4 cloud_colour : source_color = vec4(1.0);
uniform float smog = 0.0;
uniform vec4 smog_colour : source_color = vec4(0.3, 0.3, 0.2, 1.0);
uniform float rain = 0.0;
uniform float stars = 1.0;
uniform float moon = 0.0;         // 1 = a great cratered moon over a neon grid, in place of the sun and sea
// Darkens, and holds bright parts down, so bullets stand out (see haze.gdshader).
uniform float shade = 1.0;
uniform float cap = 1.0;
vec3 tame(vec3 c) {
	c = min(c, vec3(1.0)) * shade;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	if (l <= cap) return c;
	// Pale skies turn to dusk rather than grey.
	return c * (cap + (l - cap) * 0.3) / l * mix(vec3(1.0), vec3(0.86, 0.86, 1.3), smoothstep(cap, cap + 0.3, l));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float bayer(vec2 c) {
	vec2 a = mod(c, 2.0), b = mod(floor(c / 2.0), 2.0);
	return (4.0 * mod(2.0 * a.x + 3.0 * a.y, 4.0) + mod(2.0 * b.x + 3.0 * b.y, 4.0)) / 16.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 ramp(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	t = clamp(t, 0.0, 0.999) * 3.0;
	return t < 1.0 ? mix(a, b, t) : t < 2.0 ? mix(b, c, t - 1.0) : mix(c, d, t - 2.0);
}
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / px);
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 uv = (cell + 0.5) * px / res;
	float aspect = res.x / res.y;
	float d = bayer(cell) - 0.5;
	float horizon = mix(0.64, 0.86, dream);
	// Sky: a few tones, dithered between.
	float t = floor((uv.y / horizon + d * 0.14) * 9.0) / 9.0;
	vec3 col = mix(
		ramp(t, seen4(sky1).rgb, seen4(sky2).rgb, seen4(sky3).rgb, seen4(sky4).rgb),
		ramp(t, vec3(0.30, 0.28, 0.72), vec3(0.60, 0.50, 0.92), vec3(0.96, 0.68, 0.93), vec3(0.84, 0.97, 1.0)), dream);
	float star = step(0.9988, hash(cell)) * step(uv.y, horizon * 0.55);
	float lit = star * stars * 0.6;
	col += star * stars * (0.5 + 0.5 * sin(TIME * 2.0 + hash(cell * 7.0) * 30.0)) * 0.8;
	// Sun, with slits that widen towards its foot and crawl downwards.
	float sun_y = mix(0.42, 0.34, dream);
	vec2 s = (uv - vec2(0.5, sun_y)) * vec2(aspect, 1.0);
	float r = max(mix(sun_size, 0.13, dream), 0.001);
	// Counted in whole art pixels, one width to a slit, so a thin one cannot blink on and off as it moves.
	float period = max(2.0, floor(res.y / 22.0 / px + 0.5));
	float row = cell.y - floor(sun_y * res.y / px);
	float phase = mod(row - floor(TIME * 0.3 * period), period);
	float low = clamp((row - phase) * px / res.y / r, 0.0, 1.0);
	float slit = step(phase + 0.5, floor(low * low * 0.6 * period + 0.5));
	float halo = smoothstep(r * 2.1, r, length(s));
	col += halo * mix(seen4(sun_low).rgb * 0.35, vec3(0.35, 0.08, 0.35), dream) * step(0.01, r) * floor(halo * 4.0 + d) / 4.0;
	if (length(s) < r && slit < 0.5) {
		lit = 0.0;          // too big to shine: bullets have to stand out against it
		float down = floor((s.y / r * 0.5 + 0.5 + d * 0.15) * 6.0) / 6.0;
		col = mix(seen4(sun_top).rgb, seen4(sun_low).rgb, down);
		if (moon > 0.5) {
			col = down < 0.5 ? mix(seen4(sun_top).rgb, vec3(0.62, 0.42, 1.0), down * 2.0) : mix(vec3(0.62, 0.42, 1.0), seen4(sun_low).rgb, down * 2.0 - 1.0);
			// Craters: a dark bowl, lit along the lower edge.
			vec3 pits[8] = vec3[](vec3(-0.42, -0.38, 0.20), vec3(0.30, -0.55, 0.13), vec3(0.48, -0.08, 0.22), vec3(-0.10, 0.02, 0.12),
				vec3(-0.62, 0.12, 0.11), vec3(0.05, -0.74, 0.07), vec3(-0.12, -0.36, 0.06), vec3(0.16, 0.36, 0.15));
			for (int i = 0; i < 8; i++) {
				vec2 q = s / r - pits[i].xy;
				if (length(q) < pits[i].z) col *= length(q + vec2(0.0, pits[i].z * 0.25)) < pits[i].z * 0.85 ? 0.74 : 1.12;
			}
			col *= 1.0 - 0.3 * smoothstep(0.75, 1.0, length(s) / r);
		}
	}
	// Heaven: soft drifting cloud banks and slow rays.
	float cloud = noise(vec2(uv.x * aspect * 3.0 + TIME * 0.03, uv.y * 9.0)) + 0.5 * noise(vec2(uv.x * aspect * 9.0 - TIME * 0.05, uv.y * 22.0));
	col = mix(col, vec3(0.93, 0.78, 0.99), dream * step(1.3 - uv.y * 0.2 + d * 0.1, cloud));
	if (dream > 0.5 || uv.y > horizon) lit = 0.0;
	float ray = noise(vec2(atan(s.x, s.y) * 9.0, TIME * 0.12));
	col += dream * vec3(0.10, 0.08, 0.16) * floor(ray * 3.0 + d) / 3.0 * step(0.0, s.y) * 0.5;
	if (uv.y > horizon && dream < 0.5) {
		// A still sea: dithered depth and the sun's broken reflection.
		float depth = (uv.y - horizon) / (1.0 - horizon);
		col = mix(seen4(sea_near).rgb, seen4(sea_far).rgb, floor(depth * 5.0 + d) / 5.0);
		float glint = step(abs(s.x + sin(depth * 60.0 + TIME * 2.0) * 0.015), r * (1.0 - depth * 1.6));
		col = mix(col, seen4(glint_colour).rgb, glint * step(0.001, sun_size) * step(0.6, fract(depth * 26.0 - TIME * 0.6)));
		col += seen4(glint_colour).rgb * step(depth, 0.008);
		if (moon > 0.5) {
			// The rolling grid.
			float z = 0.16 / (depth + 0.05);
			float across = abs(fract((uv.x - 0.5) * aspect * z * 16.0) - 0.5);
			float along = fract(z * 5.0 + TIME * 0.25);
			float line = max(step(0.5 - 0.0022 * z * 16.0, across), step(along, 0.05 + z * 0.12));
			col = mix(seen4(sea_near).rgb, seen4(sea_far).rgb, floor(depth * 5.0 + d) / 5.0);
			col = mix(col, seen4(glint_colour).rgb, line * (0.35 + 0.5 * depth));
			col += seen4(glint_colour).rgb * step(depth, 0.012);
		}
	}
	if (dream < 0.5) {
		// Layered cloud banks, then low smog, then rain.
		float bank = noise(vec2(uv.x * aspect * 2.2 + TIME * 0.025, uv.y * 7.0)) + 0.5 * noise(vec2(uv.x * aspect * 7.0 - TIME * 0.04, uv.y * 18.0));
		col = mix(col, seen4(cloud_colour).rgb, step(0.001, clouds) * clamp(floor((bank - 1.25 + clouds * 0.55) * 4.0 + d) / 3.0, 0.0, 1.0) * 0.85);
		float haze = noise(vec2(uv.x * aspect * 2.0 - TIME * 0.05, uv.y * 5.0 + TIME * 0.02));
		col = mix(col, seen4(smog_colour).rgb, smog * floor(smoothstep(0.25, 0.95, uv.y) * haze * 6.0 + d) / 6.0);
		vec2 drop = vec2(cell.x + floor(cell.y * 0.25), cell.y);
		float fall = fract(drop.y / 34.0 - TIME * (2.2 + hash(vec2(drop.x, 3.0))) + hash(vec2(drop.x, 7.0)));
		col = mix(col, vec3(0.55, 0.78, 0.72), rain * step(0.86, hash(vec2(drop.x, 1.0))) * step(fall, 0.22) * 0.45);
	}
	if (dream > 0.5) {
		// Three layers of cloud tops rolling past, nearer ones lower and brighter.
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			float x = uv.x * aspect * (3.0 + k) + TIME * (0.02 + k * 0.015) + k * 7.0;
			float top = 0.66 + k * 0.11 - (noise(vec2(x, k)) * 0.09 + noise(vec2(x * 3.0, k + 4.0)) * 0.035);
			if (uv.y + d * 0.012 > top) col = mix(vec3(0.34, 0.27, 0.66), vec3(0.82, 0.66, 0.92), k / 2.0) - vec3(floor(clamp((uv.y - top) * 7.0, 0.0, 0.999) * 3.0 + d) * 0.07);
		}
	}
	COLOR = vec4(shown(tame(col), lit), 1.0);
}
