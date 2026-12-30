extends SceneTree
## Draws and synthesises stand-in art and sound. Never overwrites a file that already exists.
## Delete a file and run this again to get the placeholder back.
var noise := FastNoiseLite.new()
var part := 0
var parts := 1
var count_img := 0

func _init() -> void:
	noise.frequency = 0.09
	var a := OS.get_cmdline_user_args()
	if a.size() == 2:
		part = int(a[0])
		parts = int(a[1])
	for id in ["duffel", "pincushion", "mitten", "cosy"]:
		var dir := "res://content/classes/%s/" % id
		DirAccess.make_dir_recursive_absolute(dir)
		var sd := body_sdf.bind(id)
		img(dir + "body.png", 256, 256, func(p): return felt(sd.call(p), p, sd))
		img(dir + "wear.png", 256, 256, func(p):
			# Edges go first, and a soft patchwork decides the rest. Dark frays first, white never.
			var v := clampf(0.12 - sd.call(p) / 85.0 + noise.get_noise_2dv(p * 0.55) * 0.75, 0.04, 0.96)
			return Color(v, v, v))
		img(dir + "trim.png", 256, 256, func(p): return grey(trim(id, p, sd)))
		img(dir + "face.png", 256, 256, func(p): return face(id, p))
	var c := "res://content/classes/"
	img(c + "foot.png", 64, 48, func(p):
		var sd := func(q): return box(q - Vector2(32, 26), Vector2(24, 15), 14)
		return felt(sd.call(p), p, sd))
	img(c + "weapon.png", 128, 64, func(p):
		# A cotton-reel popper. The muzzle points right; the grip is at (30, 32).
		var reel := minf(box(p - Vector2(34, 32), Vector2(8, 24), 4), box(p - Vector2(78, 32), Vector2(8, 24), 4))
		var thread := box(p - Vector2(56, 32), Vector2(18, 16), 3)
		var barrel := box(p - Vector2(100, 32), Vector2(18, 9), 4)
		var col := Color("d9a066")
		if thread < 0 and reel > 0: col = Color("f2ead8").darkened(0.18 if int(p.x) % 6 < 2 else 0.0)
		elif barrel < 0 and reel > 0: col = Color("8d95a5")
		return edge(minf(reel, minf(thread, barrel)), col))
	img("res://content/fx/shot.png", 64, 64, func(p):
		var d: float = (p - Vector2(32, 32)).length()
		if d > 28: return Color(0, 0, 0, clampf(29 - d, 0, 1) * 0)
		for h in [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]:
			if (p - Vector2(32, 32) - h).length() < 3.6: return Color(0.25, 0.18, 0.25)
		return Color.WHITE.darkened(0.25 if d > 19 and d < 22 else (0.12 if d > 26 else 0.0)))
	img("res://content/fx/scrap.png", 32, 32, func(p): return edge(box(p - Vector2(16, 16), Vector2(10, 10), 3), Color.WHITE))
	img("res://content/arenas/block_denim.png", 192, 192, func(p): return denim(p, 192, Color("3f5f8f"), 20.0))
	img("res://content/arenas/ledge_ribbon.png", 96, 28, func(p):
		var col := Color("d98a6a").lightened(0.07 if int(p.x) % 4 < 2 else 0.0)
		if (absf(p.y - 6) < 1.3 or absf(p.y - 22) < 1.3) and int(p.x) % 12 < 7: col = Color("fff0d8")
		return col)
	for k in ["heal", "damage", "rapid", "shield", "chain"]:
		img("res://content/pickups/%s.png" % k, 96, 96, func(p): return pickup(k, p - Vector2(48, 48)))
	img("res://content/arenas/backdrop_far.png", 1024, 512, func(p): return hills(p, 230, 80, 2.0, Color("3a2b4d")))
	img("res://content/arenas/backdrop_near.png", 1024, 512, func(p): return hills(p, 320, 60, 3.0, Color("4a3560")))
	if part == 0: sounds()
	quit()

func img(path: String, w: int, h: int, f: Callable) -> void:
	count_img += 1
	if count_img % parts != part or FileAccess.file_exists(path): return
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w: im.set_pixel(x, y, f.call(Vector2(x + 0.5, y + 0.5)))
	im.save_png(path)

func grey(v: float) -> Color: return Color(v, v, v)

func box(p: Vector2, b: Vector2, r: float) -> float:
	var q := p.abs() - b + Vector2(r, r)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0) - r

func smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0, 1)
	return lerpf(b, a, h) - k * h * (1 - h)

func body_sdf(p: Vector2, id: String) -> float:
	p -= Vector2(128, 124)
	match id:
		"duffel":
			return minf(box(p - Vector2(0, 4), Vector2(74, 64), 34), box(p - Vector2(0, -64), Vector2(24, 12), 8))
		"pincushion":
			var a := p.angle()
			return p.length() - 68.0 - absf(cos(a * 4.0)) * 6.0
		"mitten":
			return smin(box(p - Vector2(-6, -2), Vector2(54, 72), 50), box((p - Vector2(54, 6)).rotated(-0.5), Vector2(17, 34), 16), 14)
		_:
			var dome := maxf((p - Vector2(0, 40)).length() - 0.0 - 104.0, absf(p.x) - 70.0)
			dome = maxf(dome, p.y - 66.0)
			return minf(dome, (p - Vector2(0, -70)).length() - 16.0)

func edge(d: float, col: Color) -> Color:
	col.a *= clampf(0.5 - d, 0, 1)
	return col

func felt(d: float, p: Vector2, sd: Callable) -> Color:
	# Light from the top left, from the slope of the shape.
	var n := Vector2(sd.call(p + Vector2(2, 0)) - sd.call(p - Vector2(2, 0)), sd.call(p + Vector2(0, 2)) - sd.call(p - Vector2(0, 2)))
	var rim := clampf(1.0 + d / 26.0, 0, 1)
	var v := 0.8 - n.normalized().dot(Vector2(0.5, 0.85)) * 0.2 * rim
	v += noise.get_noise_2dv(p * 3.0) * 0.09 + noise.get_noise_2d(p.x * 11, p.y * 4) * 0.05
	var col := grey(clampf(v, 0, 1))
	return edge(d + noise.get_noise_2dv(p * 6.0) * 1.8, col)

func trim(id: String, p: Vector2, sd: Callable) -> float:
	var d: float = sd.call(p)
	# Running stitch just inside the edge.
	if absf(d + 9.0) < 1.8 and fposmod((p - Vector2(128, 124)).angle() * 11.0, 2.0) < 1.2: return 1.0
	var q := p - Vector2(128, 124)
	match id:
		"duffel": return 1.0 if q.y < -50 or absf(q.y - 44) < 6 else 0.0
		"pincushion": return 1.0 if absf(fposmod(q.angle() / TAU * 8.0, 1.0) - 0.5) < 0.03 and q.length() > 44 else 0.0
		"mitten": return 1.0 if q.y > 46 and q.x < 50 and int(q.y) % 8 < 6 else 0.0
		_: return 1.0 if q.y < -56 or (q.y > 44 and q.y < 56) else 0.0

func face(id: String, p: Vector2) -> Color:
	var q := p - Vector2(136, 118)
	var ink := Color("2a1c30")
	var out := Color(ink, 0)
	for sx in [-24, 24]:
		var e := q - Vector2(sx, -6)
		var d := e.length() - (12.0 if id != "duffel" else 10.0)
		if d < 0.5:
			out = edge(d, ink)
			if (e - Vector2(-4, -4)).length() < 3.6: out = Color.WHITE
		if id == "pincushion" and absf(e.y + 17 - signf(sx) * e.x * -0.35) < 2.6 and absf(e.x) < 13: out = ink
	var m := q - Vector2(0, 14)
	var curve := m.y - (6.0 - m.x * m.x * 0.035) * (0.4 if id == "duffel" else 1.0)
	if absf(m.x) < 13 and absf(curve) < 2.2: out = ink
	if id == "cosy" or id == "mitten":
		for sx in [-40, 40]:
			var b := (q - Vector2(sx, 10)).length()
			if b < 9: out = Color("f08a80", 0.6)
	return out

func denim(p: Vector2, s: float, base: Color, hem: float) -> Color:
	var weave := 0.06 if int(p.x + p.y) % 4 < 2 else -0.02
	var col := base.lightened(maxf(0, weave + noise.get_noise_2dv(p * 0.7) * 0.05))
	var e := minf(minf(p.x, p.y), minf(s - p.x, s - p.y))
	if e < hem: col = col.lightened(0.09)
	if e < 3: col = base.darkened(0.35)
	if absf(e - hem) < 1.5: col = base.darkened(0.25)
	var along := p.x if minf(p.y, s - p.y) < minf(p.x, s - p.x) else p.y
	if absf(e - hem * 0.62) < 1.6 and int(along) % 16 < 10: col = Color("f0b95a")
	return col

func pickup(k: String, q: Vector2) -> Color:
	var cols := {"heal": Color("e8788a"), "damage": Color("e0603c"), "rapid": Color("f0c040"), "shield": Color("8fb6d8"), "chain": Color("a58af0")}
	var d := q.length() - 40.0
	var col: Color = cols[k]
	if absf(d + 6) < 1.6 and fposmod(q.angle() * 9, 2.0) < 1.2: col = Color.WHITE
	var on := false
	match k:
		"heal": on = minf(box(q, Vector2(20, 7), 2), box(q, Vector2(7, 20), 2)) < 0
		"damage": on = absf(q.x) < (20 - q.y) * 0.45 and q.y < 18 and q.y > -22
		"rapid": on = q.y > -18 and q.y < 18 and (absf(q.x + 12 - (18 - absf(q.y)) * 0.6) < 5 or absf(q.x - 4 - (18 - absf(q.y)) * 0.6) < 5)
		"shield": on = absf(q.x) < 18 and q.y > -18 and q.y < 20 - q.x * q.x * 0.05
		"chain": on = (absf(q.x - 5 + (q.y + 22) * 0.6) < 5 and q.y < 2 and q.y > -22) or (absf(q.x - 9 + (q.y + 2) * 0.6) < 5 and q.y >= -4 and q.y < 22)
	if on: col = Color("fff6e6")
	return edge(d, col)

func hills(p: Vector2, base: float, amp: float, freq: float, col: Color) -> Color:
	# Tiles sideways.
	var y := base + sin(p.x / 1024.0 * TAU * freq) * amp + sin(p.x / 1024.0 * TAU * (freq + 3)) * amp * 0.35
	var d := y - p.y
	var c := col.lightened(0.05 if posmod(int(p.x - p.y), 6) < 3 else 0.0)
	if absf(d + 12) < 1.8 and int(p.x) % 22 < 13: c = col.lightened(0.3)
	return edge(d, c)


func sounds() -> void:
	var s := {"shoot": [0.12, 520, 180, 0.35, 0.5], "hit": [0.13, 210, 90, 0.6, 0.7], "jump": [0.13, 260, 480, 0.05, 0.3],
		"air_jump": [0.14, 380, 700, 0.1, 0.3], "wall_jump": [0.13, 320, 560, 0.15, 0.3], "land": [0.08, 120, 70, 0.6, 0.35],
		"block": [0.2, 700, 900, 0.05, 0.4], "reflect": [0.22, 1300, 1000, 0.05, 0.5], "burst": [0.5, 180, 40, 0.8, 0.9],
		"chain": [0.18, 1500, 400, 0.6, 0.4], "explode": [0.4, 110, 40, 0.75, 0.8], "bounce": [0.07, 640, 500, 0.1, 0.3],
		"shot_wall": [0.05, 240, 140, 0.7, 0.25], "reload": [0.07, 900, 1200, 0.2, 0.2], "heal": [0.25, 520, 880, 0.0, 0.3],
		"pickup": [0.22, 600, 1200, 0.0, 0.4], "pickup_spawn": [0.2, 400, 600, 0.0, 0.2], "pick_move": [0.04, 700, 700, 0.1, 0.2],
		"pick": [0.2, 500, 1000, 0.05, 0.4], "fight": [0.35, 440, 880, 0.05, 0.5], "round_end": [0.5, 660, 440, 0.0, 0.5],
		"spring": [0.25, 180, 900, 0.05, 0.5], "teleport": [0.3, 1100, 300, 0.15, 0.45],
		"match_end": [0.9, 440, 880, 0.0, 0.5], "fall": [0.35, 700, 120, 0.1, 0.4], "fray_start": [0.6, 200, 160, 0.3, 0.5]}
	for n in s:
		var path := "res://content/sfx/%s.wav" % n
		if FileAccess.file_exists(path): continue
		var a: Array = s[n]
		var count := int(a[0] * 22050)
		var data := PackedByteArray()
		data.resize(count * 2)
		var ph := 0.0
		for i in count:
			var t := i / float(count)
			ph += lerpf(a[1], a[2], t) / 22050.0
			var v: float = lerpf(sin(ph * TAU), randf_range(-1, 1), a[3]) * a[4] * (1.0 - t) * (1.0 - t)
			data.encode_s16(i * 2, int(v * 30000))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = 22050
		w.data = data
		w.save_to_wav(path)
