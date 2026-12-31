shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Living ground: a slow tide of colour drifts through the bright edges, a faint pixel grid surfaces in the rock as it
// passes, and every bullet that lands sends a ring of light out through the stone from where it struck.
uniform vec4 warm : source_color = vec4(1.0, 0.44, 0.81, 1.0);
uniform vec4 cool : source_color = vec4(0.36, 0.55, 1.0, 1.0);
uniform vec4 hits[10];            // where, seconds since, strength
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
float bayer(vec2 c) {
	vec2 a = mod(c, 2.0), b = mod(floor(c / 2.0), 2.0);
	return (4.0 * mod(2.0 * a.x + 3.0 * a.y, 4.0) + mod(2.0 * b.x + 3.0 * b.y, 4.0)) / 16.0;
}
void fragment() {
	vec2 cell = floor(at / 6.0);
	vec2 p = cell * 6.0;
	vec3 c = seen(COLOR.rgb);
	float struck = 0.0;
	float light = dot(c, vec3(0.3, 0.59, 0.11));
	float edge = smoothstep(0.35, 0.65, light);
	float tide = sin(p.x * 0.0021 + p.y * 0.0034 - TIME * 0.55) * 0.6 + sin(p.x * -0.0013 + p.y * 0.0019 - TIME * 0.31) * 0.4;
	// Edges lean towards pink, then blue, keeping their brightness.
	vec3 lean = tide > 0.0 ? seen4(warm).rgb : seen4(cool).rgb;
	c = mix(c, lean * (light / max(0.2, dot(lean, vec3(0.3, 0.59, 0.11)))), abs(tide) * 0.26 * edge);
	// In the rock: a slow breath, and grid lines that show only at the crest.
	vec2 g = mod(cell, 10.0);
	float grid = max(step(g.x, 0.5), step(g.y, 0.5));
	float crest = smoothstep(0.35, 0.95, tide);
	c += (1.0 - edge) * (seen4(warm).rgb * 0.022 * (tide * 0.5 + 0.5) + mix(seen4(cool).rgb, seen4(warm).rgb, 0.5) * grid * crest * 0.075);
	// Rings from bullets, dithered out as they widen.
	for (int i = 0; i < 10; i++) {
		float age = hits[i].z;
		if (hits[i].w <= 0.0 || age > 0.7) continue;
		float k = age / 0.7;
		float d = distance(p, hits[i].xy);
		float ring = smoothstep(26.0, 0.0, abs(d - 230.0 * sqrt(k) * hits[i].w));
		float glow = smoothstep(80.0, 0.0, d) * (1.0 - k) * (1.0 - k);
		float v = (ring * 0.55 + glow * 0.6) * (1.0 - k);
		struck = max(struck, v);
		c += mix(vec3(0.49, 0.98, 1.0), seen4(warm).rgb, k) * floor(v * 5.0 + bayer(cell)) / 5.0 * 0.55;
	}
	COLOR.rgb = shown(c, struck);
}
