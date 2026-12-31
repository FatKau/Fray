@tool
class_name ArenaRazor extends Node2D
## A turning wheel of blades. It cuts whoever jumps into it and stops shots. The position is its middle.
## To the tips of the blades.
@export var radius := 240.0:
	set(v): radius = v; queue_redraw()
## Turns a second. Minus is anticlockwise.
@export var turns := -0.35
var turn := 0.0

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, turn)
	var hub := radius * 0.68
	var n := maxi(8, roundi(radius / 34.0))
	for i in n:
		# Curved blades, their points leading the way round.
		var a := TAU * i / n
		var step := TAU / n * signf(turns)
		var tip := Vector2.from_angle(a + step * 0.95) * radius
		var blade := PackedVector2Array()
		for k in 7: blade.append(Vector2.from_angle(a + step * 0.95 * k / 6.0) * lerpf(hub - 6.0, radius, sin(k / 6.0 * PI * 0.5)))
		for k in range(1, 6): blade.append(tip.lerp(Vector2.from_angle(a + step * 0.75) * (hub - 6.0), k / 5.0))
		draw_colored_polygon(blade, Style.MARBLE)
		blade.append(blade[0])
		draw_polyline(blade, Style.PINK, 4.0)
	draw_circle(Vector2.ZERO, hub, Style.INK)
	draw_arc(Vector2.ZERO, hub - 5.0, 0, TAU, 72, Style.PINK, 8.0)
	draw_circle(Vector2.ZERO, hub * 0.82, Style.ROCK)
	for i in 5:
		var d := Vector2.from_angle(TAU * i / 5.0)
		draw_line(d * hub * 0.2, d * hub * 0.8, Style.ROCK_LIT, hub * 0.09)
	draw_circle(Vector2.ZERO, hub * 0.2, Style.MARBLE)
