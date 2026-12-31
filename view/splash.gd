class_name Splash extends Node2D
## Pixel sprays, snapped to the art's grid. A bullet on a wall: a fan of squares split into cyan and pink, with a few
## glitch bars. A landing: droplets thrown out low to both sides that stick to the floor and fade.
const PX := 5.0
var _bits := []                # [place, speed, size, colour, stuck]
var _bars := []                # [place, width, colour, start]
var _face := Vector2.UP        # away from the surface
var _life := 0.34
var _t := 0.0
var _floor := false

static func wall(on: Node, at: Vector2, face: Vector2, colour: Color, power: float) -> void:
	var s := Splash.new()
	s.position = at
	s._face = face
	var side := face.orthogonal()
	for i in clampi(roundi(9.0 * sqrt(power)), 5, 16):
		var v := face.rotated(randf_range(-1.25, 1.25)) * randf_range(120, 480) * clampf(sqrt(power), 0.6, 1.6)
		s._bits.append([Vector2.ZERO, v, randf_range(0.8, 2.0), colour.lightened(0.45) if i % 3 == 0 else Style.CYAN if i % 3 == 1 else Style.PINK, false])
	for i in 4: s._bars.append([side * randf_range(-26, 26) + face * randf_range(0, 16), randf_range(14, 44), [Style.CYAN, Style.PINK, Style.LIGHT][i % 3], i * 0.03])
	on.add_child(s)

static func land(on: Node, at: Vector2, colour: Color, speed: float) -> void:
	var s := Splash.new()
	s.position = at
	s._floor = true
	s._life = 0.75
	var k := clampf(speed / 1400.0, 0.3, 1.3)
	for i in roundi(8 + 12 * k):
		var way := -1.0 if i % 2 == 0 else 1.0
		s._bits.append([Vector2(way * randf_range(6, 26), -2), Vector2(way * randf_range(90, 420), randf_range(-330, -60)) * k, randf_range(0.8, 2.2), colour.lightened(randf_range(0.0, 0.5)) if i % 4 else Style.PINK, false])
	on.add_child(s)

func _ready() -> void: self_modulate = Hdr.glow(0.7)

func _process(dt: float) -> void:
	_t += dt
	if _t > _life: queue_free()
	for b in _bits:
		if b[4]: continue
		b[1] = b[1] * (1.0 - (1.5 if _floor else 5.0) * dt) + Vector2(0, (1700.0 if _floor else 500.0) * dt)
		b[0] += b[1] * dt
		if _floor and b[1].y > 0.0 and b[0].y >= -2.0:
			b[0].y = -2.0
			b[4] = true
	queue_redraw()

func _snap(p: Vector2) -> Vector2: return (p / PX).round() * PX

func _draw() -> void:
	var k := _t / _life
	for b in _bits:
		var size := Vector2.ONE * PX * maxf(1.0, roundf(b[2] * (1.0 - k * 0.5)))
		if b[4]: size = Vector2(size.x * 2.0, PX * (1.0 if k < 0.7 else 0.6))      # a droplet flattens where it lands
		draw_rect(Rect2(_snap(b[0]) - size * 0.5, size), Color(b[3], 1.0 - k * k))
	if _bars.is_empty(): return
	for b in _bars:
		var on: float = _t - b[3]
		if on < 0.0 or on > 0.11: continue
		var w: float = b[1] * (1.0 - on / 0.11 * 0.6)
		draw_rect(Rect2(_snap(b[0]) - Vector2(w * 0.5, PX * 0.3), Vector2(w, PX * 0.6)), Color(b[2], 0.75))
	# The split ring: the same arc three times, a pixel apart.
	var r := 8.0 + 38.0 * sqrt(k)
	for c in [[Vector2(-3, 0), Style.CYAN], [Vector2(3, 0), Style.PINK], [Vector2.ZERO, Style.LIGHT]]:
		for i in 9:
			var a := _face.angle() + lerpf(-1.35, 1.35, i / 8.0)
			draw_rect(Rect2(_snap(Vector2.from_angle(a) * r) + c[0] - Vector2.ONE * PX * 0.35, Vector2.ONE * PX * 0.7), Color(c[1], 0.55 * (1.0 - k)))
