class_name Trails extends Node2D
## The dashed path each shot takes. More dashes mean more damage; the patches behind the shot change their look.
const LINGER := 1.2            # seconds a path stays after its shot is gone
const BASE_SPACING := 90.0     # world pixels between dashes at base damage
var _paths := {}               # shot id -> {points, marks, colour, shot, gone}
var _t := 0.0

## Call once per simulation tick.
func record(sim: Sim, colours: Array) -> void:
	var live := {}
	for s in sim.shots:
		live[s.id] = true
		if not _paths.has(s.id):
			var c: Color = colours[s.owner].lightened(0.2)
			if s.burn > 0.0: c = c.lerp(Color("ff8a3d"), 0.7)
			if s.slow > 0.0: c = c.lerp(Color("bfe9ff"), 0.7)
			_paths[s.id] = {"points": [s.pos], "powers": [s.damage], "marks": [], "colour": c, "gone": 0.0, "vel": s.vel,
				"radius": s.radius, "damage": s.damage, "explode": s.explode, "chain": s.chain, "homing": s.homing, "pierce": s.pierce}
			continue
		var p: Dictionary = _paths[s.id]
		# A sudden flip of direction is a bounce.
		if (signf(s.vel.x) != signf(p.vel.x) and absf(p.vel.x) > 60.0) or (s.vel.y < 0.0 and p.vel.y > 120.0): p.marks.append(s.pos)
		p.vel = s.vel
		p.points.append(s.pos)
		p.powers.append(s.damage)
	for id in _paths:
		if not live.has(id) and _paths[id].gone == 0.0: _paths[id].gone = 0.001

func clear() -> void: _paths.clear()

func _process(dt: float) -> void:
	_t += dt
	self_modulate = Hdr.glow(0.35)
	for id in _paths.keys():
		if _paths[id].gone > 0.0:
			_paths[id].gone += dt
			if _paths[id].gone > LINGER: _paths.erase(id)
	queue_redraw()

func _diamond(at: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), c)

func _draw() -> void:
	for p in _paths.values():
		var fade: float = 1.0 - p.gone / LINGER
		var c := Color(p.colour, 0.7 * fade)
		# Heavier shots leave a thicker line.
		var width := clampf(p.radius * 0.42, 3.0, 9.0)
		var points: Array = p.points
		# Dashes per length of path grow in step with damage: twice the damage, twice the dashes.
		var phase := 0.0                             # counted in dashes, so spacing can change along the way
		for i in range(1, points.size()):
			var a: Vector2 = points[i - 1]
			var b: Vector2 = points[i]
			var long := a.distance_to(b)
			if long > 150.0 or long < 0.01: continue    # teleported, or not moving
			var along := (b - a) / long
			var side := along.orthogonal()
			var spacing := clampf(BASE_SPACING * Tuning.BASE.damage / maxf(p.powers[i], 1.0), 20.0, 200.0)
			var span := long / spacing
			# Each dash begins on a whole number of the count and covers 45% of one.
			for n in range(int(phase), int(phase + span) + 1):
				var from := maxf(phase, n)
				var to := minf(phase + span, n + 0.45)
				if to <= from: continue
				var u := a + along * (from - phase) * spacing
				var v := a + along * (to - phase) * spacing
				if p.homing > 0.0:                        # seeking shots wriggle
					u += side * sin(from * spacing * 0.04) * 9.0
					v += side * sin(to * spacing * 0.04) * 9.0
				if p.chain > 0:                           # chaining shots crackle
					u += side * (8.0 if n % 2 == 0 else -8.0)
					v += side * (-8.0 if n % 2 == 0 else 8.0)
				if p.pierce > 0:                          # piercing shots leave arrowheads
					if from == n: draw_polyline(PackedVector2Array([u - along * 9.0 + side * 8.0, u, u - along * 9.0 - side * 8.0]), c, width * 0.6)
				else: draw_line(u, v, c, width)
			phase += span
		for m in p.marks: _diamond(m, 9.0, c)
		if p.explode > 0.0:                               # the blast it will make, or made
			var end: Vector2 = points[-1]
			var dots := 20
			for k in dots:
				_diamond(end + Vector2.from_angle(k * TAU / dots + _t) * p.explode, 4.0, Color(c, c.a * (0.9 if p.gone > 0.0 else 0.35)))
