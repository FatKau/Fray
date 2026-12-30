@tool
class_name ArenaPowerup extends Node2D
func _draw() -> void:
	if Engine.is_editor_hint(): draw_circle(Vector2.ZERO, 26, Color.YELLOW, false, 3.0)
