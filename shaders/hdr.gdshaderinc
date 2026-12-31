// Fray's colours are mixed the way they are painted (sRGB). With HDR on, Godot hands shaders linear light and wants it back.
// So: seen() on every texture, COLOR, colour uniform or screen that is read, shown() on what goes out. Give every colour
// uniform the source_color hint: Godot converts any Color it is handed, but a default only with the hint. The Compatibility renderer has no HDR, and there both change nothing.
global uniform float hdr_gain;      // how many times brighter than white the brightest lights may be; 1 on a normal screen

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen(vec3 c) { return c; }
vec3 shown(vec3 c, float lit) { return c; }
float hdr_peak() { return 1.0; }
float washed(float a) { return a; }
#else
vec3 seen(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
// lit: 0 for paint, 1 for a light source that should outshine white on an HDR screen.
vec3 shown(vec3 c, float lit) {
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) * mix(1.0, hdr_gain, clamp(lit, 0.0, 1.0));
}
// The brightest value there may be, as seen() gives it.
float hdr_peak() { return seen(vec3(hdr_gain)).r; }
// A pale see-through layer covers more when light is mixed than when paint is: this gives it back its strength.
float washed(float a) { return pow(clamp(a, 0.0, 1.0), 1.7); }
#endif
vec4 seen4(vec4 c) { return vec4(seen(c.rgb), c.a); }
