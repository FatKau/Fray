class_name Puff extends Node2D
## Placeholder effect: a spray of felt scraps or a growing ring.
var bits := []
var colour := Color.WHITE
var radius := 0.0
var t := 0.0
const LIFE := 0.45

static func spawn(on: Node, at: Vector2, c: Color, n: int, speed: float, dir := Vector2.ZERO) -> void:
	var p := Puff.new()
	p.position = at
	p.colour = c
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * speed * randf_range(0.2, 1.0) + dir * speed * 0.5
		p.bits.append([Vector2.ZERO, v, randf_range(4, 10), randf() * TAU])
	on.add_child(p)

static func ring(on: Node, at: Vector2, c: Color, r: float) -> void:
	var p := Puff.new()
	p.position = at
	p.colour = c
	p.radius = r
	on.add_child(p)

func _ready() -> void: self_modulate = Hdr.glow(0.6)

func _process(dt: float) -> void:
	t += dt
	if t > LIFE: queue_free()
	for b in bits:
		b[1] = b[1] * (1.0 - 4.0 * dt) + Vector2(0, 700 * dt)
		b[0] += b[1] * dt
	queue_redraw()

func _draw() -> void:
	var k := t / LIFE
	var c := Color(colour, 1.0 - k * k)
	for b in bits:
		draw_set_transform(b[0], b[3] + t * 6.0)
		var s: float = b[2] * (1.0 - k * 0.6)
		draw_rect(Rect2(-s, -s * 0.6, s * 2, s * 1.2), c)
	draw_set_transform(Vector2.ZERO)
	if radius > 0.0: draw_arc(Vector2.ZERO, radius * sqrt(k), 0, TAU, 40, c, 10.0 * (1.0 - k) + 1.0)
