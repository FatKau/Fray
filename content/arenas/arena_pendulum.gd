@tool
class_name ArenaPendulum extends Node2D
## A heavy ball on a chain that knocks fighters flying and stops shots. The position is where the chain hangs from.
@export var length := 800.0:
	set(v): length = v; queue_redraw()
@export var radius := 130.0:
	set(v): radius = v; queue_redraw()
## How far it swings each way, in degrees.
@export var swing := 55.0
@export var period := 3.4
var ball := Vector2.INF          # from the position; set by the view

func to_data(at: Vector2) -> Dictionary:
	return {"pos": at, "length": length, "radius": radius, "angle": deg_to_rad(swing), "period": period}

func _draw() -> void:
	var at := ball if ball != Vector2.INF else Vector2(0, length)
	var way := at.normalized()
	draw_line(Vector2.ZERO, at, Style.INK, 20.0)
	var links := int(length / 44.0)
	for i in links: draw_line(way * i * 44.0, way * (i * 44.0 + 28.0), Style.MARBLE, 9.0)
	draw_circle(at, radius, Style.INK)
	draw_circle(at, radius - 8.0, Style.ROCK_LIT)
	var ring := PackedVector2Array()
	for i in 91: ring.append(at + Vector2.from_angle(way.angle() + i / 90.0 * TAU * 2.5) * lerpf(8.0, radius - 26.0, i / 90.0))
	draw_polyline(ring, Style.MARBLE, 8.0)
	draw_arc(at, radius - 5.0, 0, TAU, 64, Style.GOLD, 9.0)
