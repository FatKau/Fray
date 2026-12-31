@tool
class_name ArenaCrate extends Node2D
## A loose block that falls, slides and can be shoved. The position is its top-left corner.
@export var size := Vector2(60, 60):
	set(v): size = v; queue_redraw()
## Held by a cable until shot down.
@export var hung := false:
	set(v): hung = v; queue_redraw()

## "crate", "barrel" or "powder": wooden, for a ship. Powder goes off when it is shot. Empty is the usual glass block.
@export var stuff := ""

func _draw() -> void:
	if Engine.is_editor_hint(): draw_rect(Rect2(Vector2.ZERO, size), Color("ffc14d") if not hung else Color("ff7a3d"))
