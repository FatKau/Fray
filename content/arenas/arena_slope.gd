@tool
class_name ArenaSlope extends Node2D
## Sloping ground to walk on, solid underneath. The position is one end; reach is where the other end is.
## Keep it gentler than 45 degrees.
@export var reach := Vector2(600, 390):
	set(v): reach = v; queue_redraw()
## How far below the position the hull goes.
@export var depth := 760.0:
	set(v): depth = v; queue_redraw()
## It rises and sinks this far and back, taking this many seconds. Nothing: it stays put.
@export var travel := Vector2.ZERO
@export var period := 8.0
@export_enum("ship", "sand") var look := "ship":
	set(v): look = v; queue_redraw()

func to_ground(at: Vector2) -> Dictionary:
	var g := {"pos": at + reach * 0.5, "span": absf(reach.x) * 0.5, "radius": 1.0, "slope": reach.y / reach.x, "one_way": true, "roll": 0.0, "roll_max": 0.0}
	if travel != Vector2.ZERO: g.bob = {"travel": travel, "period": period}
	return g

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
		if travel != Vector2.ZERO: out[-1].merge({"move": {"kind": "lift", "travel": travel, "period": period}, "spikes": 0.0, "spike_side": "bottom"})
	return out

func _draw() -> void:
	if look == "sand":
		_draw_sand()
		return
	# The front half of a ship, broken off, its bow in the air.
	var wood := Color("5a3048")
	var side := PackedVector2Array([Vector2(-14, -34), reach, reach + Vector2(26, 44), reach + Vector2(-16, 86), reach + Vector2(22, 140), reach + Vector2(4, depth - reach.y),
		Vector2(reach.x * 0.62, depth), Vector2(reach.x * 0.3, depth * 0.72), Vector2(reach.x * 0.05, depth * 0.45), Vector2(-14, depth * 0.3)])
	draw_colored_polygon(side, wood)
	for k in [0.2, 0.36, 0.52, 0.68]:
		var from := Vector2(reach.x * maxf(0.0, k - 0.28) * 0.6 - 10.0, depth * k)
		draw_line(from, Vector2(reach.x, minf(reach.y + depth * k * 0.95, depth)), Color("3d1f38"), 6.0)
	for at in [Vector2(reach.x * 0.2, reach.y * 0.2 + 190), Vector2(reach.x * 0.5, reach.y * 0.5 + 190), Vector2(reach.x * 0.8, reach.y * 0.8 + 190)]:
		draw_circle(at, 46.0, Color("d9a066"))
		draw_circle(at, 34.0, Style.INK)
	side.append(side[0])
	draw_polyline(side, Style.CYAN, 4.0)
	draw_line(Vector2.ZERO, reach, Color("8a4f55"), 20.0)
	draw_line(Vector2(0, -4), reach + Vector2(0, -4), Style.LIGHT, 8.0)

## One side of a dune: the one rising to the right has the light on it, up to the ridge that winds down from the top.
func _draw_sand() -> void:
	var lit := reach.y < 0.0
	var low := depth + 900.0
	var top := reach if lit else Vector2.ZERO
	var foot := Vector2.ZERO if lit else reach
	draw_colored_polygon(PackedVector2Array([top, foot, Vector2(foot.x, low), Vector2(top.x, low)]), Color("c9895f") if lit else Color("8a4f5c"))
	for i in range(1, 12):
		# Ripples blown across it.
		var wave := PackedVector2Array()
		for k in 25:
			var x := lerpf(foot.x, top.x, k / 24.0)
			var y := lerpf(foot.y, top.y, k / 24.0) + i * 85.0
			wave.append(Vector2(x, y + sin(k * 0.9 + i * 1.7) * 9.0))
		draw_polyline(wave, Color("b57552") if lit else Color("7a4355"), 5.0)
	if lit:
		var shade := PackedVector2Array([top])
		for k in 25:
			var y := k / 24.0
			shade.append(top + Vector2(-reach.x * 0.3 * y - 70.0 * sin(y * PI * 2.4) - 40.0 * sqrt(y), (low - top.y) * y))
		shade.append(Vector2(top.x, low))
		draw_colored_polygon(shade, Color("8a4f5c"))
	draw_line(foot, top, Color("ffd9a0"), 9.0)
