@tool
class_name ArenaBubble extends Node2D
## Somewhere a bubble of air may appear on an underwater map. The simulation picks which, and when. The position is its middle.
@export var radius := 150.0:
	set(v): radius = v; queue_redraw()
var air := 0.0                   # 0 not there, 1 fully grown
var leaving := false             # about to pop: it shivers

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color("7df9ff"), 4.0)
		return
	if air <= 0.0: return
	var t := Time.get_ticks_msec() / 1000.0
	var wobble := 0.035 if leaving else 0.012
	var fast := 26.0 if leaving else 2.6
	var rim := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		rim.append(Vector2.from_angle(a) * radius * air * (1.0 + wobble * sin(a * 3.0 + t * fast) + wobble * 0.6 * sin(a * 5.0 - t * fast * 0.7)))
	draw_colored_polygon(rim.slice(0, 48), Hdr.wash(Color(0.62, 0.92, 1.0, 0.2)))
	draw_polyline(rim, Color(Style.PINK if leaving and int(t * 8.0) % 2 else Style.CYAN, 0.95), 5.0)
	var r := radius * air
	draw_arc(Vector2.ZERO, r * 0.84, PI * 1.08, PI * 1.42, 14, Hdr.beam(Color(Style.LIGHT, 0.85), 0.6), 9.0)
	draw_circle(Vector2(-0.34, 0.62) * r, r * 0.05, Color(Style.LIGHT, 0.5))
	draw_circle(Vector2(0.5, -0.5) * r, r * 0.07, Color(Style.LIGHT, 0.4))
