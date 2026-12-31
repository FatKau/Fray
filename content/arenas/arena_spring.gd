@tool
class_name ArenaSpring extends Node2D
## Throws fighters who step on it. Place it on top of a block.
## Art: save content/arenas/spring.png to replace the drawing (96 px wide, bottom edge on the ground).
## Speed in px per second. Up is negative: -1500 rises about 300 px, -2000 about 540 px. x of 0 keeps the fighter's own.
@export var launch := Vector2(0, -2000):
	set(v): launch = v; queue_redraw()
var _squash := 0.0
var _art: Texture2D            # held on to: a picture nobody keeps is thrown away after drawing, and shows as a white box

func bounce() -> void: _squash = 1.0

func _process(dt: float) -> void:
	if _squash <= 0.0: return
	_squash = maxf(0.0, _squash - dt * 4.0)
	queue_redraw()

func _draw() -> void:
	var up := 1.0 + sin(_squash * PI * 3.0) * _squash * 0.8
	if _art == null: _art = Content.find("res://content/arenas/spring", [".png", ".svg"])
	var tex := _art
	if tex != null:
		var h := tex.get_height() * 96.0 / tex.get_width() * up
		draw_texture_rect(tex, Rect2(-48, -h, 96, h), false)
		return
	var tilt := clampf(launch.x / 60.0, -18.0, 18.0)
	var top := -24.0 * up
	for i in 5:
		var a := Vector2(-22 if i % 2 == 0 else 22, 0) + Vector2(tilt * i / 5.0, top * i / 5.0)
		var b := Vector2(22 if i % 2 == 0 else -22, 0) + Vector2(tilt * (i + 1) / 5.0, top * (i + 1) / 5.0)
		draw_line(a, b, Color("cfd6e4"), 5.0)
	draw_line(Vector2(-44 + tilt, top), Vector2(44 + tilt, top), Color("1d1226"), 18.0)
	draw_line(Vector2(-42 + tilt, top), Vector2(42 + tilt, top), Color("ffb35c"), 11.0)
	# Chevrons show which way it throws.
	var dir := launch.normalized()
	for k in 2:
		var p := Vector2(tilt, top) + dir * (30.0 + k * 20.0)
		var side := dir.orthogonal() * 13.0
		draw_polyline([p - side - dir * 10.0, p, p + side - dir * 10.0], Color("ffd98a99"), 5.0)
	if Engine.is_editor_hint(): draw_line(Vector2.ZERO, launch * 0.15, Color.ORANGE, 3.0)
