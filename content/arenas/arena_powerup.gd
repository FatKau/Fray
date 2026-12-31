@tool
class_name ArenaPowerup extends Node2D
## There from the start of every round, and soon back after it is taken.
@export var always := false
func _draw() -> void:
	if Engine.is_editor_hint(): draw_circle(Vector2.ZERO, 26, Color.YELLOW, false, 3.0)
