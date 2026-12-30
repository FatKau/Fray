@tool
class_name ArenaSpawn extends Node2D
## Where a fighter's feet start. Place it on top of a block. Use at least 4 per map.
func _draw() -> void:
	if Engine.is_editor_hint(): draw_rect(Rect2(-30, -72, 60, 72), Color.GREEN, false, 3.0)
