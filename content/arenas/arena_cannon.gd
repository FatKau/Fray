@tool
class_name ArenaCannon extends Node2D
## A ship's cannon that fires by itself at whoever is nearest. Place it on top of a block; it moves with it.
## Seconds between shots.
@export var every := 6.0
## How far into its first wait it starts, so that two take turns.
@export var delay := 0.0
var tilt := 0.0                  # of the deck it stands on
var aim := Vector2(0.7, -0.7)
var hot := 0.0                   # 0 to 1 as the fuse burns down
var _shown := Vector2(0.7, -0.7)

func _process(dt: float) -> void:
	_shown = _shown.slerp(aim, 1.0 - exp(-7.0 * dt)) if absf(_shown.angle_to(aim)) > 0.001 else aim
	queue_redraw()

func _draw() -> void:
	var from := Vector2(0, -46).rotated(tilt)
	var side := _shown.orthogonal()
	# Pale iron with a bright edge, or against the night only its gold bands would show, hanging in the air.
	var iron := Color("6a6390")
	var tube := PackedVector2Array([from - _shown * 42 + side * 27, from + _shown * 88 + side * 20, from + _shown * 88 - side * 20, from - _shown * 42 - side * 27])
	draw_circle(from - _shown * 42, 27.0, Style.MARBLE)
	draw_colored_polygon(tube, iron)
	tube.append(tube[0])
	draw_polyline(tube, Style.MARBLE, 3.0)
	draw_line(from + _shown * 82 + side * 25, from + _shown * 82 - side * 25, Style.GOLD, 12.0)
	draw_line(from - side * 24, from + side * 24, Style.GOLD, 7.0)
	draw_circle(from - _shown * 42, 24.0, iron)
	draw_set_transform(Vector2.ZERO, tilt)
	draw_colored_polygon(PackedVector2Array([Vector2(-50, -8), Vector2(-26, -46), Vector2(26, -46), Vector2(50, -8)]), Color("8a4f55"))
	for x in [-34, 34]:
		draw_circle(Vector2(x, -16), 16.0, Color("3d1f38"))
		draw_circle(Vector2(x, -16), 6.0, Style.GOLD)
	draw_set_transform(Vector2.ZERO)
	if hot > 0.0:
		var spark := from - _shown * 62 + Vector2(0, -20 * (1.0 - hot))
		draw_circle(spark, 7.0 + 5.0 * sin(Time.get_ticks_msec() * 0.05), Hdr.beam(Style.GOLD))
		draw_arc(from + _shown * 88, lerpf(60.0, 22.0, hot), 0, TAU, 24, Hdr.beam(Color(Style.PINK, hot), 0.8), 5.0)
