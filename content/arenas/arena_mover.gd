@tool
class_name ArenaMover extends ArenaBlock
## A block that moves. Place it where it should be when the fight starts. Don't combine it with fades.
enum Motion { SWING, LIFT, DRIFT, CLOSE }
@export var motion := Motion.SWING:
	set(v): motion = v; queue_redraw()
## Seconds for one full swing, or one trip there and back.
@export var period := 4.0
## Swing: length of the ropes, and how far it swings each way in degrees (minus starts to the left).
@export var rope := 800.0:
	set(v): rope = v; queue_redraw()
@export var swing := 10.0
## Close: a hedge that slides out now and then, catches people and slides back. It starts this many seconds into its wait.
@export var delay := 0.0
## Lift and close: how far it travels before it turns round.
@export var travel := Vector2(0, 300)
## Drift: px per second (minus is left). When its left edge reaches one of these it comes back in at the other.
@export var speed := -130.0
@export var drift_from := -2480.0
@export var drift_to := 2020.0
## Spikes this long stick out of one side. They hurt.
@export var spikes := 0.0:
	set(v): spikes = v; queue_redraw()

@export_enum("bottom", "top", "left") var spike_side := "bottom":
	set(v): spike_side = v; queue_redraw()

var hold := 1.0                  # share of the ropes left
var cut := false
var stir := false                # rustling: about to close
var anchor := Vector2.INF        # top of the ropes, from the block's corner

func motion_data() -> Dictionary:
	match motion:
		Motion.LIFT: return {"kind": "lift", "travel": travel, "period": period}
		Motion.DRIFT: return {"kind": "drift", "speed": speed, "from": drift_from, "to": drift_to}
		Motion.CLOSE: return {"kind": "close", "travel": travel, "period": period, "delay": delay}
	return {"kind": "swing", "rope": rope, "angle": deg_to_rad(swing), "period": period}

func _draw() -> void:
	if motion == Motion.SWING and not cut:
		var up := anchor if anchor != Vector2.INF else Vector2(0, -rope)
		for x in [size.x * 0.3, size.x * 0.7]:
			draw_line(Vector2(x, 4), up + Vector2(x, 0), Style.INK, 11.0)
			# Frayed ropes glow as they are about to go.
			draw_line(Vector2(x, 4), up + Vector2(x, 0), Style.PINK.lerp(Style.GOLD, hold), 3.0 + 4.0 * hold)
	if spikes > 0.0:
		var from: Vector2 = {"bottom": Vector2(10, size.y - 2), "top": Vector2(10, 2), "left": Vector2(2, 10)}[spike_side]
		var out: Vector2 = {"bottom": Vector2.DOWN, "top": Vector2.UP, "left": Vector2.LEFT}[spike_side] * (spikes + 2.0)
		var along := Vector2.DOWN if spike_side == "left" else Vector2.RIGHT
		var long := size.dot(along) - 20.0
		var n := maxi(1, roundi(long / 48.0))
		var w := long / n
		for i in n:
			var a := from + along * i * w
			var tip := a + along * w * 0.5 + out
			draw_colored_polygon(PackedVector2Array([a + along * 3.0, a + along * (w - 3.0), tip]), Style.MARBLE)
			draw_colored_polygon(PackedVector2Array([a + along * w * 0.5, a + along * (w - 3.0), tip]), Style.PINK)
	if stir: draw_set_transform(Vector2(randf_range(-5, 5), randf_range(-5, 5)))
	super._draw()
	if stir: draw_rect(Rect2(Vector2.ZERO, size).grow(-3.0), Color(Style.PINK, 0.9), false, 6.0)
	if hold < 1.0:
		for i in int((1.0 - hold) * 6.0) + 1:
			var x := size.x * (0.12 + 0.14 * i)
			draw_polyline(PackedVector2Array([Vector2(x, 10), Vector2(x + 14, size.y * 0.45), Vector2(x - 4, size.y * 0.6), Vector2(x + 10, size.y - 4)]), Style.INK, 4.0)
