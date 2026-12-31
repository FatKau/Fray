class_name SharkView extends Node2D
## The shark on a map with a deep end. The simulation says where it is and who it is after; this draws it.
## It swims with its whole body, turns pink and opens its jaws on the charge, and snaps them shut on a bite.
const BACK := Color("35469a")
const BELLY := Color("93a4e6")
const HINGE := Vector2(112, 28)
var sim: Sim
var _t := 0.0
var _face := 1.0                 # 1 looking right, -1 left, passing through 0 as it turns
var _pitch := 0.0
var _open := 0.0                 # the jaws, 0 to 1
var _rage := 0.0                 # 0 cruising, 1 after someone

## from: where it was a tick ago, k: how far into this tick we are.
func follow(from: Variant, k: float, dt: float) -> void:
	visible = sim.arena_idx >= 0 and not sim.shark.is_empty() and sim.phase != Sim.Phase.PICK
	if not visible: return
	var s: Dictionary = sim.shark
	position = s.pos if from == null or from.distance_to(s.pos) > 200.0 else from.lerp(s.pos, k)
	var to: Vector2 = s.vel
	if s.prey >= 0: to = sim.fighters[s.prey].pos - s.pos
	if absf(to.x) > 20.0: _face = move_toward(_face, signf(to.x), dt * 7.0)
	_pitch = lerp_angle(_pitch, atan2(to.y, maxf(absf(to.x), 1.0)), 1.0 - exp(-(16.0 if s.prey >= 0 else 4.0) * dt))
	_rage = move_toward(_rage, 1.0 if s.prey >= 0 or s.bite > 0 else 0.0, dt * 6.0)
	# Wide open all the way in, then shut in a moment.
	_open = move_toward(_open, 0.0 if s.bite > 0 else _rage, dt * (14.0 if s.bite > 0 else 5.0))
	_t += dt * lerpf(4.5, 17.0, _rage)
	queue_redraw()

## The body bends more towards the tail.
func _bend(p: Vector2) -> Vector2:
	var k := clampf((150.0 - p.x) / 400.0, 0.0, 1.2)
	return p + Vector2(0, sin(_t + p.x * 0.011) * 30.0 * k * k)

func _shape(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points.map(func(p): return _bend(p)))

func _draw() -> void:
	var side := signf(_face) if _face != 0.0 else 1.0
	draw_set_transform(Vector2.ZERO, _pitch * side, Vector2(side * maxf(0.12, absf(_face)), 1.0))
	var rim := Style.CYAN.lerp(Style.PINK, _rage)
	# A rush of water behind it.
	if _rage > 0.0:
		for i in 7:
			var y := -78.0 + i * 25.0
			var from := -230.0 - fposmod(_t * 40.0 + i * 47.0, 120.0)
			draw_line(Vector2(from, y), Vector2(from - 90.0 - 22.0 * (i % 3), y), Color(rim, 0.45 * _rage), 5.0)
	# Its head tips back as the jaw drops.
	var up := -0.3 * _open
	var lip := []
	for p in [Vector2(112, 28), Vector2(150, 24), Vector2(190, 16), Vector2(222, 6), Vector2(240, -10)]: lip.append(HINGE + (p - HINGE).rotated(up))
	var nose := []
	for p in [Vector2(222, -26), Vector2(186, -42)]: nose.append(HINGE + (p - HINGE).rotated(up))
	var jaw := []
	for p in [Vector2(112, 28), Vector2(150, 27), Vector2(186, 21), Vector2(204, 20), Vector2(192, 36), Vector2(156, 52), Vector2(104, 60)]: jaw.append(HINGE + (p - HINGE).rotated(0.62 * _open))
	# The far fins, darker.
	_part([Vector2(20, 46), Vector2(-40, 50), Vector2(-62, 112)], BACK.darkened(0.45), rim, 0.45)
	# Tail: a tall crescent that sweeps.
	var sweep := 0.72 + 0.28 * absf(cos(_t + 0.6))
	_part([Vector2(-188, -12), Vector2(-232, -50 * sweep), Vector2(-292, -122 * sweep), Vector2(-262, -30), Vector2(-250, 2), Vector2(-274, 82 * sweep), Vector2(-224, 34 * sweep), Vector2(-188, 12)], BACK.darkened(0.1), rim)
	# Back fins.
	_part([Vector2(42, -66), Vector2(-14, -142), Vector2(-34, -138), Vector2(-40, -62)], BACK.darkened(0.1), rim)
	_part([Vector2(-128, -36), Vector2(-160, -62), Vector2(-162, -26)], BACK.darkened(0.1), rim)
	_part([Vector2(-112, 32), Vector2(-150, 62), Vector2(-150, 22)], BACK.darkened(0.2), rim)
	if _open > 0.08:
		var mouth := PackedVector2Array(lip.slice(0, 4))
		for i in [3, 2, 1]: mouth.append(jaw[i])
		draw_colored_polygon(mouth, Color("4a0d3a"))
	draw_colored_polygon(PackedVector2Array(jaw), BELLY)
	# The body: dark above, pale below.
	var body := [Vector2(104, 60), Vector2(50, 64), Vector2(-10, 58), Vector2(-80, 42), Vector2(-150, 22), Vector2(-196, 11), Vector2(-196, -11), Vector2(-150, -31), Vector2(-80, -55), Vector2(0, -72), Vector2(80, -68), Vector2(140, -56)]
	var whole := _shape(body)
	whole.append_array(PackedVector2Array([nose[1], nose[0], lip[4], lip[3], lip[2], lip[1], lip[0]]))
	draw_colored_polygon(whole, BACK)
	var pale := _shape([Vector2(104, 58), Vector2(50, 62), Vector2(-10, 56), Vector2(-80, 40), Vector2(-150, 21), Vector2(-150, 10), Vector2(-80, 18), Vector2(-10, 26), Vector2(50, 30)])
	pale.append_array(PackedVector2Array([lip[2] + Vector2(0, -10), lip[2], lip[1], lip[0]]))
	draw_colored_polygon(pale, BELLY)
	var line := whole.duplicate()
	line.append(whole[0])
	draw_polyline(line, rim, 4.5)
	draw_polyline(PackedVector2Array(jaw), rim, 4.5)
	# Teeth along both jaws.
	if _open > 0.08:
		for i in 6: _tooth(lip, 0.12 + i * 0.15, 20.0 * _open, 1.0)
		for i in 5: _tooth(jaw.slice(0, 4), 0.2 + i * 0.17, 17.0 * _open, -1.0)
	# Gills, the near fin and the eye.
	for i in 4: draw_polyline(_shape([Vector2(92 - i * 15, -22), Vector2(86 - i * 15, 2), Vector2(92 - i * 15, 24)]), BACK.darkened(0.45), 4.0)
	_part([Vector2(36, 40), Vector2(-34, 46), Vector2(-86, 128), Vector2(-62, 128)], BACK.lightened(0.08), rim)
	var eye := HINGE + (Vector2(158, -20) - HINGE).rotated(up)
	draw_circle(eye, 17.0, Color(rim, 0.25 + 0.2 * _rage))
	draw_circle(eye, 10.0, Style.INK)
	draw_circle(eye, 6.5, Hdr.beam(Style.LIGHT.lerp(Style.PINK, _rage), 0.4 + 0.6 * _rage))
	draw_line(eye + Vector2(-15, -13), eye + Vector2(14, -5), Style.INK, 6.0)      # a scowl

func _part(points: Array, c: Color, rim: Color, glow := 1.0) -> void:
	var p := _shape(points)
	draw_colored_polygon(p, c)
	draw_polyline(p, Color(rim, glow), 4.0)

## A tooth part of the way along a line of points. way: 1 points down, -1 up.
func _tooth(along: Array, k: float, long: float, way: float) -> void:
	var at := k * (along.size() - 1)
	var i := mini(int(at), along.size() - 2)
	var p: Vector2 = along[i].lerp(along[i + 1], at - i)
	var on: Vector2 = (along[i + 1] - along[i]).normalized()
	draw_colored_polygon(PackedVector2Array([p - on * 7.0, p + on * 7.0, p + on.orthogonal() * -way * long]), Style.LIGHT)
