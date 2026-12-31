@tool
class_name ArenaSlope extends Node2D
## A sloping deck to walk on, with a hull under it that stops shots. The position is one end; reach is where the other end is.
## Keep it gentler than 45 degrees.
@export var reach := Vector2(600, 390):
	set(v): reach = v; queue_redraw()
## How far below the position the hull goes.
@export var depth := 760.0:
	set(v): depth = v; queue_redraw()

func to_ground(at: Vector2) -> Dictionary:
	return {"pos": at + reach * 0.5, "span": absf(reach.x) * 0.5, "radius": 1.0, "slope": reach.y / reach.x, "one_way": true, "roll": 0.0, "roll_max": 0.0}

## Upright blocks filling the hull, just under the deck so feet never catch on them.
func hull(at: Vector2) -> Array:
	var g := to_ground(at)
	var out := []
	var n := maxi(1, roundi(absf(reach.x) / 50.0))
	var w := absf(reach.x) / n
	for i in n:
		var x := minf(at.x, at.x + reach.x) + w * i
		var top := maxf(Ground.top_at(g, x - 34.0), Ground.top_at(g, x + w + 34.0))
		out.append({"rect": Rect2(x, top, w, maxf(20.0, at.y + depth - top)), "one_way": false, "fades": false, "belt": 0.0, "pulse": -1, "hull": true})
	return out

func _draw() -> void:
	# The front half of a ship, broken off, its bow in the air.
	var wood := Color("5a3048")
	var side := PackedVector2Array([Vector2(-14, -34), reach, reach + Vector2(26, 44), reach + Vector2(-16, 86), reach + Vector2(22, 140), reach + Vector2(4, depth - reach.y),
		Vector2(reach.x * 0.62, depth), Vector2(reach.x * 0.3, depth * 0.72), Vector2(reach.x * 0.05, depth * 0.45), Vector2(-14, depth * 0.3)])
	draw_colored_polygon(side, wood)
	for k in [0.2, 0.36, 0.52, 0.68]:
		var from := Vector2(reach.x * maxf(0.0, k - 0.28) * 0.6 - 10.0, depth * k)
		draw_line(from, Vector2(reach.x, minf(reach.y + depth * k * 0.95, depth)), Color("3d1f38"), 6.0)
	for at in [Vector2(reach.x * 0.2, reach.y * 0.2 + 150), Vector2(reach.x * 0.52, reach.y * 0.52 + 140)]:
		draw_circle(at, 34.0, Color("d9a066"))
		draw_circle(at, 25.0, Style.INK)
	side.append(side[0])
	draw_polyline(side, Style.CYAN, 4.0)
	draw_line(Vector2.ZERO, reach, Color("8a4f55"), 20.0)
	draw_line(Vector2(0, -4), reach + Vector2(0, -4), Style.LIGHT, 8.0)
