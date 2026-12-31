class_name Breeze extends Node2D
## Thin streaks that show which way the wind blows, and how hard. Looks only.
const COUNT := 34
var sim: Sim
var _at := PackedVector2Array()

func _process(dt: float) -> void:
	visible = sim.arena_idx >= 0 and sim.arena().get("wind", 0.0) != 0.0
	if not visible: return
	var box: Rect2 = sim.arena().bounds
	while _at.size() < COUNT: _at.append(Vector2(randf_range(box.position.x, box.end.x), randf_range(box.position.y, box.end.y)))
	var w := sim._wind()
	for i in COUNT:
		_at[i].x = wrapf(_at[i].x + w * 4.0 * (0.7 + i % 5 * 0.15) * dt, box.position.x, box.end.x)
	queue_redraw()

func _draw() -> void:
	var w := sim._wind()
	for i in _at.size():
		draw_line(_at[i], _at[i] - Vector2(w * (0.35 + i % 4 * 0.12), 0), Color(Style.LIGHT, 0.28), 3.0)
