class_name Ruins extends Node2D
## One lap of the lobby's stonework: the ruined hall, the ground, the Colosseum and the stepping stones. None of it moves,
## so it is drawn once; Garden keeps three laps side by side and slides them along with the camera.
const HIGH := 480.0            # the hall's floor, and the pagoda's
const LOW := 600.0             # the sunken square between them
## Where the hall's wall stands, and how tall. On the right it crumbles away down the stairs, so heights there run below its own floor.
const WALL := [[-1500, -1430, 200], [-1430, -1370, 400], [-1370, -480, 640], [-480, -400, 560], [-400, -290, 480], [-290, -80, 600], [-80, 20, 680],
	[20, 100, 600], [100, 420, 680], [420, 520, 600], [520, 600, 440], [600, 680, 320], [680, 760, 200], [760, 840, 80], [840, 880, 0]]
const WINDOWS := [Rect2(-130, 40, 120, 200)]
var seats := [Vector2.ZERO, Vector2.ZERO]      # Colosseum and bookcase, from the Hub's venues

func _init() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	show_behind_parent = true

## The same "random" number every time for the same spot.
static func pick(a: float, b := 0.0) -> float: return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

func _poly(points: Array, c: Color) -> void: draw_colored_polygon(PackedVector2Array(points), c)

static func wall_height(x: float) -> float:
	for w in WALL: if x >= w[0] and x < w[1]: return w[2]
	return -INF

## A fluted column; broken ones have a jagged top in place of a capital.
func _pillar(foot: Vector2, tall: float, w := 44.0, broken := false) -> void:
	var x := foot.x - w * 0.5
	draw_rect(Rect2(x, foot.y - tall, w, tall), Style.MARBLE)
	draw_rect(Rect2(x, foot.y - tall, w * 0.22, tall), Style.LIGHT)
	draw_rect(Rect2(x + w * 0.82, foot.y - tall, w * 0.18, tall), Style.MARBLE.darkened(0.3))
	for i in 3: draw_rect(Rect2(x + w * (0.34 + i * 0.16), foot.y - tall + 8, 4, tall - 28), Style.MARBLE.darkened(0.22))
	for k in [[0.0, 16.0, 14.0], [16.0, 8.0, 10.0]]:
		draw_rect(Rect2(foot.x - w * 0.5 - k[2], foot.y - k[0] - k[1], w + k[2] * 2.0, k[1]), Style.LIGHT if k[0] == 0.0 else Style.MARBLE)
		if not broken: draw_rect(Rect2(foot.x - w * 0.5 - k[2], foot.y - tall - 24.0 + k[0], w + k[2] * 2.0, k[1]), Style.LIGHT if k[0] == 0.0 else Style.MARBLE)
	if broken: _poly([Vector2(x, foot.y - tall + 2), Vector2(x, foot.y - tall - 26), Vector2(x + w * 0.3, foot.y - tall - 8), Vector2(x + w * 0.6, foot.y - tall - 18), Vector2(x + w, foot.y - tall + 2)], Style.MARBLE)

func _draw() -> void:
	_hall()
	_colosseum(seats[0])
	_ground()
	_stones()
	_pillar(Vector2(-250, HIGH), 430.0)
	_pillar(Vector2(480, HIGH), 430.0)
	_bookcase(seats[1])

# --- The ruined hall ---------------------------------------------------------

func _hall() -> void:
	const W := 80.0
	const H := 40.0
	for row in range(-3, 17):
		var y := HIGH - (row + 1) * H
		var x := -1540.0 + posmod(row, 2) * W * 0.5
		while x < 900.0:
			var mid := Vector2(x + W * 0.5, y + H * 0.5)
			if row < 0 and x < 600.0:      # only the stairs go down that far
				x += W
				continue
			var there := wall_height(mid.x) >= (row + 1) * H and not WINDOWS.any(func(w): return w.has_point(mid))
			if there:
				var tone := pick(x, row)
				draw_rect(Rect2(x, y, W, H), Style.INK.lerp(Style.ROCK, 0.6))
				draw_rect(Rect2(x + 2, y + 2, W - 4, H - 4), Style.ROCK.lerp(Style.ROCK_LIT, 0.1 + tone * 0.45))
				draw_rect(Rect2(x + 2, y + 2, W - 4, 4), Style.ROCK_LIT.lerp(Style.MARBLE, 0.12 + tone * 0.1))
				if tone > 0.86: draw_rect(Rect2(x + 22, y + 14, 36, 12), Style.ROCK.darkened(0.2))      # a chipped face
				# A lit cap wherever nothing stands on top.
				if wall_height(mid.x) < (row + 2) * H: draw_rect(Rect2(x, y - 6, W, 8), Style.MARBLE.darkened(0.1))
			x += W
	for w in WINDOWS:
		var r: Rect2 = w.grow_individual(20, 0, 20, 0)
		draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x, 14), Style.MARBLE)
		draw_rect(Rect2(r.position.x, r.position.y - 8, r.size.x, 12), Style.MARBLE.darkened(0.15))

## Settings live in a tall bookcase set into the wall.
func _bookcase(at: Vector2) -> void:
	var r := Rect2(at.x - 105, at.y - 290, 210, 290)
	draw_rect(r.grow_individual(14, 18, 14, 0), Style.MARBLE)
	draw_rect(Rect2(r.position.x - 24, r.position.y - 30, r.size.x + 48, 14), Style.LIGHT)
	draw_rect(r, Style.INK)
	var hues := [Style.CYAN, Style.PINK, Style.MARBLE, Color("6a4fd0"), Style.GOLD, Color("3fbf9f")]
	for shelf in 5:
		var floor_ := r.position.y + (shelf + 1) * 58.0
		var x := r.position.x + 10.0
		var i := 0
		while x < r.end.x - 24.0:
			var k := pick(shelf * 7.0, i)
			var w := 12.0 + floorf(pick(i, shelf) * 3.0) * 4.0
			var h := 30.0 + floorf(k * 4.0) * 5.0
			if k > 0.12:
				var c: Color = hues[int(pick(k * 9.0, shelf) * 5.99)].darkened(0.3)
				draw_rect(Rect2(x, floor_ - h, w, h), c)
				draw_rect(Rect2(x, floor_ - h, 3, h), c.lightened(0.35))
				draw_rect(Rect2(x + 3, floor_ - h + 7, w - 3, 3), c.lightened(0.5))
			x += w + 2.0
			i += 1
		draw_rect(Rect2(r.position.x, floor_, r.size.x, 8), Style.MARBLE.darkened(0.25))

# --- The Colosseum -----------------------------------------------------------

## Two storeys of arches wrapped round a drum, the upper one broken away to the right, and columns standing in front.
func _colosseum(at: Vector2) -> void:
	const R := 430.0
	const BAYS := 11
	var stone := Style.MARBLE.lerp(Style.ROCK_LIT, 0.55)
	# Height of a level at an angle round the drum: seen from the ground, the middle stands tallest.
	var up := func(level: float, a: float) -> float: return level * (0.86 + 0.14 * cos(a))
	for i in BAYS:
		var a := lerpf(-1.42, 1.42, i / float(BAYS))
		var b := lerpf(-1.42, 1.42, (i + 1) / float(BAYS))
		var x0 := at.x + sin(a) * R
		var x1 := at.x + sin(b) * R
		var c := stone.lerp(Style.LIGHT, maxf(0.0, -sin(a)) * 0.22).darkened(maxf(0.0, sin(b)) * 0.35)
		var tops: Array = [0.0, 200.0, 370.0 if i < 7 else 300.0 if i == 7 else 200.0, 440.0 if i < 4 else 370.0 if i < 7 else 0.0]
		for s in 2:
			var lo: float = tops[s]
			var hi: float = tops[s + 1]
			if hi <= lo: continue
			var p0: Vector2 = Vector2(x0, at.y - up.call(lo, a))
			var p1: Vector2 = Vector2(x1, at.y - up.call(lo, b))
			var q0: Vector2 = Vector2(x0, at.y - up.call(hi, a))
			var q1: Vector2 = Vector2(x1, at.y - up.call(hi, b) + (34.0 if i == 7 and s == 1 else 0.0))
			_poly([p0, p1, q1, q0], c)
			if i == 7 and s == 1: continue
			# The arch: a dark opening with a rounded head, narrower round the sides.
			var w := x1 - x0
			var base := (p0.y + p1.y) * 0.5
			var tall := (base - (q0.y + q1.y) * 0.5)
			var m := (x0 + x1) * 0.5
			var pts := [Vector2(m - w * 0.3, base), Vector2(m - w * 0.3, base - tall * 0.5)]
			for k in 7: pts.append(Vector2(m, base - tall * 0.5) + Vector2(-cos(k * PI / 6.0) * w * 0.3, -sin(k * PI / 6.0) * tall * 0.24))
			pts.append(Vector2(m + w * 0.3, base))
			_poly(pts, Style.INK.lerp(Style.PINK, 0.1 if s == 0 else 0.04))
			draw_polyline(PackedVector2Array(pts), c.lightened(0.25), 4.0)
			# Half-columns between the bays, and the cornice.
			draw_line(p0, q0, c.lightened(0.3), 7.0)
			draw_line(q0, q1, Style.LIGHT.darkened(0.12), 10.0)
			draw_line(q0 + Vector2(0, 14), q1 + Vector2(0, 14), c.darkened(0.25), 5.0)
		if tops[3] > tops[2]:
			_poly([Vector2(x0, at.y - up.call(tops[2], a)), Vector2(x1, at.y - up.call(tops[2], b)), Vector2(x1, at.y - up.call(tops[3], b)), Vector2(x0, at.y - up.call(tops[3], a))], c.darkened(0.08))
			draw_rect(Rect2((x0 + x1) * 0.5 - 8, at.y - up.call((tops[2] + tops[3]) * 0.5, a) - 12, 16, 24), Style.INK)
			draw_line(Vector2(x0, at.y - up.call(tops[3], a)), Vector2(x1, at.y - up.call(tops[3], b)), Style.LIGHT, 10.0)
	# The great gate: a deep arch with a portcullis drawn half up.
	var gate := [at + Vector2(-120, 0), at + Vector2(-120, -170)]
	for k in 13: gate.append(at + Vector2(-cos(k * PI / 12.0) * 120.0, -170.0 - sin(k * PI / 12.0) * 96.0))
	gate.append(at + Vector2(120, 0))
	_poly(gate, Style.INK)
	draw_polyline(PackedVector2Array(gate), Style.LIGHT, 18.0)
	draw_polyline(PackedVector2Array(gate), Style.PINK, 5.0)
	for i in 7:
		var x := -96.0 + i * 32.0
		var top := 166.0 + sqrt(maxf(0.0, 1.0 - pow(x / 120.0, 2.0))) * 92.0
		draw_rect(Rect2(at.x + x - 3, at.y - top, 6, top - 150.0), Style.MARBLE.darkened(0.3))
		_poly([at + Vector2(x - 7, -152), at + Vector2(x + 7, -152), at + Vector2(x, -134)], Style.LIGHT)
	for y in [172.0, 206.0]: draw_rect(Rect2(at.x - 108, at.y - y, 216, 5), Style.MARBLE.darkened(0.3))
	for side in [-1.0, 1.0]:
		_pillar(at + Vector2(side * 190.0, 0), 300.0, 46.0)
		_pillar(at + Vector2(side * 330.0, 0), 300.0 if side < 0.0 else 190.0, 46.0, side > 0.0)

# --- Ground ------------------------------------------------------------------

func _ground() -> void:
	var tops := [[-1500.0, 640.0, HIGH], [880.0, 3600.0, LOW], [3840.0, 4560.0, HIGH]]
	for i in 6:
		tops.append([640.0 + i * 40.0, 680.0 + i * 40.0, 500.0 + i * 20.0])
		tops.append([3600.0 + i * 40.0, 3640.0 + i * 40.0, 580.0 - i * 20.0])
	for t in tops:
		var x0: float = t[0]
		var w: float = t[1] - t[0]
		var y: float = t[2]
		# Rock in bands that sink into the dark.
		for k in 9: draw_rect(Rect2(x0, y + k * 70.0, w + 1.0, 71.0 if k < 8 else 1200.0), Style.ROCK.lerp(Style.INK, k / 8.0))
		draw_rect(Rect2(x0, y, w + 1.0, 14), Style.MARBLE)
		draw_rect(Rect2(x0, y, w + 1.0, 5), Style.LIGHT)
		draw_rect(Rect2(x0, y + 14, w + 1.0, 5), Style.ROCK.darkened(0.45))
		if w < 100.0:
			draw_rect(Rect2(x0 if y < LOW and x0 > 2000.0 else x0 + w - 5, y, 5, 24), Style.MARBLE.darkened(0.2))
			continue
		var x := x0 + 60.0
		while x < t[1] - 40.0:
			draw_rect(Rect2(x, y + 2, 3, 12), Style.MARBLE.darkened(0.35))        # joints in the paving
			x += 80.0
	# Boulders and carved blocks buried in the rock.
	for i in 74:
		var x := -1480.0 + i * 81.0
		var top := HIGH if x < 640.0 or x > 3840.0 else LOW
		var y := top + 50.0 + pick(i, 5) * 210.0
		var w := 34.0 + pick(i, 8) * 50.0
		var h := 20.0 + pick(i, 2) * 22.0
		var c := Style.ROCK_LIT.lerp(Style.ROCK.lerp(Style.INK, 0.4), clampf((y - top) / 260.0, 0.2, 0.9))
		if pick(i, 11) > 0.55: draw_rect(Rect2(x, y, w, h), c)
		else: _poly([Vector2(x, y + h * 0.6), Vector2(x + w * 0.25, y), Vector2(x + w * 0.8, y + 4), Vector2(x + w, y + h * 0.7), Vector2(x + w * 0.5, y + h)], c)

func _stones() -> void:
	for r in [Rect2(3720, 360, 150, 24), Rect2(3750, 245, 130, 24), Rect2(4410, 360, 150, 24), Rect2(4400, 245, 130, 24)]:
		var o: Vector2 = r.position
		var w: float = r.size.x
		_poly([o, o + Vector2(w, 0), o + Vector2(w * 0.86, 26), o + Vector2(w * 0.55, 50), o + Vector2(w * 0.2, 30)], Style.ROCK)
		_poly([o, o + Vector2(w * 0.4, 0), o + Vector2(w * 0.55, 50), o + Vector2(w * 0.2, 30)], Style.ROCK_LIT)
		draw_rect(Rect2(o.x, o.y, w, 11), Style.MARBLE)
		draw_rect(Rect2(o.x, o.y, w, 4), Style.PINK)
	# Smaller ones, only for looks.
	for p in [Vector2(3660, 210), Vector2(3810, 60), Vector2(4490, 80), Vector2(4600, 200), Vector2(4340, 330), Vector2(3940, 340)]:
		_poly([p, p + Vector2(46, 0), p + Vector2(34, 16), p + Vector2(20, 26), p + Vector2(8, 12)], Style.ROCK_LIT)
		draw_rect(Rect2(p.x, p.y, 46, 5), Style.MARBLE)
