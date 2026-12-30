shader_type canvas_item;
// Spins and wobbles a button like a tossed coin. Tint with modulate.
uniform float speed = 14.0;
uniform float wobble : hint_range(0.0, 0.6) = 0.25;
void vertex() {
	float phase = MODEL_MATRIX[3].x * 0.01;
	VERTEX *= mat2(vec2(1.0 + sin(TIME * speed + phase) * wobble * 0.5, 0.0), vec2(0.0, 1.0 - sin(TIME * speed + phase) * wobble * 0.5));
}
