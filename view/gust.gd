class_name Gust extends Node2D
## A short, sharp puff of wind off David's fist: three thin slivers of air that dart forward and thin out.
## Looks only. The shot itself does the hitting.
const LIFE := 0.16
const SLIVERS := [[0.0, 58.0, 7.0, 0.9], [-13.0, 36.0, 4.0, 0.55], [12.0, 30.0, 4.0, 0.45]]   # across, length, width, alpha
const STEPS := 8
var tint := Color.WHITE
var _t := 0.0

static func spawn(on: Node, at: Vector2, aim: Vector2, colour: Color) -> void:
	var g := Gust.new()
	g.position = at
	g.rotation = aim.angle()
	g.tint = colour.lerp(Color("eaf6ff"), 0.7)
	g.z_index = 8
	on.add_child(g)

func _ready() -> void: self_modulate = Hdr.glow(0.6)

func _process(dt: float) -> void:
	_t += dt / LIFE
	if _t >= 1.0: queue_free()
	queue_redraw()

func _draw() -> void:
	if _t >= 1.0: return
	var out := 1.0 - (1.0 - _t) * (1.0 - _t)
	for s in SLIVERS:
		# Pointed at both ends, bowed a little away from the middle.
		var top := PackedVector2Array()
		var under := PackedVector2Array()
		for i in STEPS + 1:
			var u := i / float(STEPS)
			var mid := Vector2(out * 34.0 + u * s[1], s[0] * (1.0 - u * 0.5))
			var half: float = s[2] * 0.5 * sin(u * PI) * (1.0 - _t * 0.7)
			top.append(mid - Vector2(0, half))
			if i > 0 and i < STEPS: under.append(mid + Vector2(0, half))
		under.reverse()
		top.append_array(under)
		draw_colored_polygon(top, Color(tint, s[3] * (1.0 - _t * _t)))
