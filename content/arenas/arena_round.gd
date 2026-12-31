@tool
class_name ArenaRound extends Node2D
## Round ground to stand on. The position is the middle of the circle.
@export var radius := 700.0:
	set(v): radius = v; queue_redraw()
## How far left and right of the middle feet still hold. Past it the side is too steep. Keep under 0.86 of the radius.
@export var span := 594.0:
	set(v): span = v; queue_redraw()
## Jump up through it, and shots pass.
@export var one_way := false
## Speed of the surface in px per second as the fight starts, and once it is up to speed. Plus rolls to the right.
@export var roll := 0.0
@export var roll_max := 0.0
@export_enum("log", "rainbow") var look := "log"
var turn := 0.0

const BANDS := ["ff5a7a", "ffa04d", "ffe066", "7dffb0", "7df9ff", "a98bff"]

func _draw() -> void:
	if look == "rainbow":
		var half := asin(span / radius)
		for i in BANDS.size():
			draw_arc(Vector2.ZERO, radius - 9.0 - i * 18.0, -PI * 0.5 - half, -PI * 0.5 + half, 72, Color(BANDS[i], 0.9), 18.5)
		draw_arc(Vector2.ZERO, radius - 3.0, -PI * 0.5 - half, -PI * 0.5 + half, 72, Style.LIGHT, 6.0)
		return
	# The cut end of a log: bark, then one long ring winding in to the heart.
	draw_circle(Vector2.ZERO, radius, Color("3a1d3f"))
	draw_circle(Vector2.ZERO, radius - 46.0, Color("a8687a"))
	draw_circle(Vector2.ZERO, radius - 62.0, Color("d99a8c"))
	for i in 40:
		var a := turn + i * TAU / 40.0
		var d := Vector2.from_angle(a)
		draw_line(d * (radius - 6.0), d.rotated(0.03) * (radius - 40.0), Color("6b3a5c"), 9.0)
	var ring := PackedVector2Array()
	var turns := 5.0
	for i in 241:
		var k := i / 240.0
		ring.append(Vector2.from_angle(turn + k * turns * TAU) * lerpf(18.0, radius - 80.0, k))
	draw_polyline(ring, Color("8a4a62"), 11.0)
	for a in [0.7, 2.9, 4.6]:
		var d := Vector2.from_angle(turn + a)
		draw_line(d * radius * 0.45, d * (radius - 64.0), Color("8a4a62"), 7.0)
	draw_arc(Vector2.ZERO, radius - 4.0, 0, TAU, 128, Style.GOLD, 8.0)
