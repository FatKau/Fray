shader_type canvas_item;
#include "res://shaders/hdr.gdshaderinc"
// Chrome lettering that glitches now and then.
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void vertex() {
	float beat = floor(TIME * 10.0);
	if (hash(beat) > 0.93) VERTEX.x += (hash(beat + floor(VERTEX.y / 14.0)) - 0.5) * 18.0;
}
void fragment() {
	float k = fract(FRAGCOORD.y / 90.0 - TIME * 0.25);
	vec3 chrome = mix(vec3(0.18, 0.9, 1.0), vec3(1.0, 0.31, 0.85), abs(k - 0.5) * 2.0);
	chrome = mix(chrome, vec3(1.0), smoothstep(0.08, 0.0, abs(k - 0.25)));
	vec3 ink = seen(COLOR.rgb);
	if (ink.r + ink.g + ink.b > 1.5) COLOR.rgb = shown(chrome * (fract(FRAGCOORD.y / 5.0) < 0.25 ? 0.6 : 1.0), 0.3);
}
