extends "res://tools/make_neon_pixels.gd"
## Draws every outfit in content/cosmetics/skins.json. Run: godot --headless --path . -s tools/make_outfits.gd [-- <the one to draw>]
## An outfit has up to four layers over the character's own 64 x 64 art: back, paint, front (hats, clothes) and face (moves with the eyes),
## plus its own weapon. Layers are 96 x 96 with a 16 pixel margin all round, so hats and wings have room; coordinates are still the body's.
const GOLD := [Color("8a3f5e"), Color("d9803c"), Color("ffc84a"), Color("fff3b0")]
const RED := [Color("5c1038"), Color("b01e4e"), Color("ff3b5c"), Color("ffa0a8")]
const LEAF := [Color("0f4a52"), Color("1d8a6a"), Color("3fe08a"), Color("c8ffd0")]
const SNOW := [Color("7a8fd8"), Color("b4ccff"), Color("e6f2ff"), Color("ffffff")]
const STRAW := [Color("7a4a5a"), Color("b98a5a"), Color("e8c878"), Color("fff0b8")]
const STEEL := [Color("3a3a6a"), Color("6a6fa8"), Color("a9b0e0"), Color("eef2ff")]
const PLUM := [Color("2c0f5a"), Color("5a2aa0"), Color("8f4fe0"), Color("d0a8ff")]
const EMBER := [Color("8a2a4a"), Color("e0553a"), Color("ff9a3a"), Color("ffe08a")]
const BONE := [Color("8a86b0"), Color("c8c4e0"), Color("f2eefc"), Color("ffffff")]
const LEATHER := [Color("180c16"), Color("25151c"), Color("341f23"), Color("4a2e2b")]
const LAPEL := [Color("3a2225"), Color("523330"), Color("6e4639")]
const GLOSS := Color("d8a680")
var lit: Image                 # which pixels glow in the player's colour
var pad := 0
var glow := false
var glows := false
var bare := false              # no ink outline
var v := 0                     # the dolphin's view: 0 side on, 1 three-quarters, 2 head on
var only := ""               # draw just this one and leave the others alone

func put(x: int, y: int, c: Color) -> void:
	super.put(x + pad, y + pad, c)
	if x + pad >= 0 and y + pad >= 0 and x + pad < lit.get_width() and y + pad < lit.get_height(): lit.set_pixel(x + pad, y + pad, Color.WHITE if glow else Color.BLACK)

func shape(points: Array, ramp: Array, light := 0.75, falloff := 0.7) -> void:
	glow = is_same(ramp, BAND)
	glows = glows or glow
	super.shape(points, ramp, light, falloff)
	glow = false

# --- Short names for drawing -------------------------------------------------

func P(list: Array, ramp: Array, light := 0.85) -> void: shape(pts(list), ramp, light)
## The same shape on both sides of a middle line.
func PP(list: Array, ramp: Array, mid := 32.0) -> void:
	P(list, ramp)
	var other := []
	for i in list.size(): other.append(mid * 2.0 - list[i] if i % 2 == 0 else list[i])
	P(other, ramp)
func O(x: float, y: float, rx: float, ry: float, ramp: Array) -> void: shape(oval(x, y, rx, ry), ramp, 0.85)
func D(x: float, y: float, r: float, ramp: Array) -> void: O(x, y, r, r, ramp)
func B(x: float, y: float, w: float, h: float, ramp: Array) -> void: shape(box(x, y, w, h), ramp, 0.85)
func L(x1: float, y1: float, x2: float, y2: float, c: Color) -> void: line(Vector2(x1, y1), Vector2(x2, y2), c)
## A thick line through some points.
func W(list: Array, r: float, ramp: Array) -> void:
	var p := pts(list)
	for i in p.size() - 1:
		var n := int(p[i].distance_to(p[i + 1])) + 1
		for k in n + 1: D(p[i].lerp(p[i + 1], k / float(n)).x, p[i].lerp(p[i + 1], k / float(n)).y, r, ramp)
func cut(points: Array) -> void:
	var poly := PackedVector2Array(points)
	for y in range(-pad, 64 + pad):
		for x in range(-pad, 64 + pad):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				img.set_pixel(x + pad, y + pad, Color(0, 0, 0, 0))
				lit.set_pixel(x + pad, y + pad, Color.BLACK)
func flower(x: float, y: float, ramp: Array, r := 2.2) -> void:
	for i in 5: D(x + cos(i * TAU / 5.0 - PI / 2) * r, y + sin(i * TAU / 5.0 - PI / 2) * r, r * 0.8, ramp)
	put(int(x), int(y), GOLD[2])
	put(int(x) - 1, int(y), GOLD[3])
func flame(x: float, y: float, k: float, ramp: Array) -> void:
	P([x - 5 * k, y + 2 * k, x - 4 * k, y - 4 * k, x - 2 * k, y - 3 * k, x, y - 11 * k, x + 3 * k, y - 4 * k, x + 5 * k, y - 5 * k, x + 5 * k, y + 2 * k, x + 2 * k, y + 5 * k, x - 2 * k, y + 5 * k], ramp)
	D(x, y + 1 * k, 2.6 * k, BAND)
func bolt(x: float, y: float, k: float, ramp: Array) -> void:
	P([x, y, x + 8 * k, y, x + 5 * k, y + 8 * k, x + 10 * k, y + 8 * k, x, y + 22 * k, x + 3 * k, y + 12 * k, x - 2 * k, y + 12 * k], ramp)
func wings(ramp: Array, mid := 32.0) -> void:
	PP([mid - 8, 38, mid - 20, 20, mid - 34, 10, mid - 41, 15, mid - 36, 21, mid - 41, 25, mid - 33, 29, mid - 37, 34, mid - 28, 36, mid - 30, 42, mid - 20, 42, mid - 8, 45], ramp, mid)
	for s in [-1, 1]:
		for q in [[34, 14, 20, 24], [35, 24, 20, 30], [30, 33, 18, 36]]: L(mid + s * q[0], q[1], mid + s * q[2], q[3], ramp[0])

# --- Weapons -----------------------------------------------------------------

func hand(ramp: Array) -> Callable: return func(): fist(ramp)
func blade(ramp: Array, n := 4, r := 8.0) -> Callable:
	return func():
		var p := []
		for i in n * 2: p.append(Vector2(22, 8) + Vector2.from_angle(i * PI / n) * (r if i % 2 == 0 else r * (0.34 if n < 6 else 0.6)))
		shape(p, ramp, 0.95, 0.5)
		put(22, 8, INK)
func shell(ramp: Array, tip: Array) -> Callable:
	return func():
		shape(oval(14, 8, 9, 6), ramp, 0.95, 0.5)
		for a in [-0.5, 0.0, 0.5]: line(Vector2(8, 8), Vector2(8, 8) + Vector2.from_angle(a) * 14.0, ramp[0])
		shape(box(22, 6, 7, 4), tip)
func fan(ramp: Array, spot: Array) -> Callable:
	return func():
		shape(pts([8, 8, 26, 0, 31, 8, 26, 16]), ramp, 0.95, 0.4)
		for e in [Vector2(27, 1), Vector2(31, 8), Vector2(27, 14)]: line(Vector2(8, 8), e, ramp[0])
		D(23, 8, 2.6, spot)
		shape(box(4, 6, 5, 4), MARBLE)

# --- Saving ------------------------------------------------------------------

func sheet(w: int, h: int, margin: int) -> void:
	start(w, h)
	lit = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	lit.fill(Color.BLACK)
	pad = margin
	glows = false
	bare = false

func layer(cls: String, id: String, part: String, draw: Callable) -> void:
	for view in 3 if cls == "mitten" else 1:
		v = view
		sheet(96, 96, 16)
		draw.call()
		if not bare: outline()
		var path := "classes/%s/gear/%s_%s%s" % [cls, id, part, ["", "_34", "_front"][view]]
		big(path)
		if glows:
			img = lit
			big(path + "_trim")

func outfit(cls: String, id: String, weapon: Callable, parts: Dictionary) -> void:
	if only != "" and id != only: return
	for p in parts: layer(cls, id, p, parts[p])
	sheet(32, 16, 0)
	weapon.call()
	outline()
	big("classes/%s/gear/%s_weapon" % [cls, id])

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): only = OS.get_cmdline_user_args()[0]
	for c in ["duffel", "pincushion", "mitten", "cosy"]: DirAccess.make_dir_recursive_absolute(DIR + "classes/%s/gear" % c)
	david_outfits()
	shinobi_outfits()
	dolphin_outfits()
	kitsune_outfits()
	leather_jackets()
	quit()

# --- David: museums, myths and Rome ------------------------------------------

func david_outfits() -> void:
	var c := "duffel"
	outfit(c, "kintsugi", hand([GOLD[0], GOLD[1], MARBLE[2], GOLD[3]]), {"paint": func():
		bare = true
		for q in [[25, 9, 28, 15], [28, 15, 25, 20], [25, 20, 27, 26], [27, 26, 24, 31], [28, 15, 35, 13], [35, 13, 38, 8], [41, 21, 38, 25], [38, 25, 40, 30], [40, 33, 36, 37], [36, 37, 41, 42], [36, 37, 30, 39], [17, 38, 23, 40], [23, 40, 21, 44], [30, 45, 33, 49]]:
			L(q[0], q[1], q[2], q[3], GOLD[2])
			L(q[0] + 1, q[1], q[2] + 1, q[3], GOLD[1])
		for q in [[28, 15], [25, 20], [38, 25], [36, 37], [23, 40]]: D(q[0], q[1], 1.6, [GOLD[3]])})
	outfit(c, "centurion", hand(GOLD), {"back": func(): PP([32, 34, 14, 36, 8, 54, 32, 56], RED),
		"front": func():
		P([16, 7, 19, -3, 32, -8, 45, -3, 48, 7, 41, 3, 32, 1, 23, 3], RED)
		for x in range(19, 47, 4): L(x, 1, x + (x - 32) * 0.12, -6, RED[0])
		P([18, 20, 18, 11, 23, 4, 32, 1, 41, 4, 46, 11, 46, 20, 41, 19, 40, 15, 24, 15, 23, 19], GOLD)
		PP([18, 18, 23, 18, 25, 28, 21, 31, 18, 26], GOLD)
		B(23, 13, 18, 2, [GOLD[1]])
		P([19, 33, 45, 33, 47, 42, 17, 42], GOLD)
		L(32, 34, 32, 41, GOLD[0])
		for x in [22, 36]: L(x, 38, x + 6, 38, GOLD[0])})
	outfit(c, "senator", hand([PLUM[0], MARBLE[1], MARBLE[2], MARBLE[3]]), {"front": func():
		P([15, 43, 18, 35, 25, 32, 39, 32, 46, 35, 49, 43, 46, 50, 18, 50], SNOW)
		for q in [[22, 35, 19, 48], [27, 40, 25, 49], [41, 40, 42, 49]]: L(q[0], q[1], q[2], q[3], SNOW[0])
		P([37, 31, 45, 34, 28, 50, 17, 50, 16, 45], PLUM)
		L(38, 32, 17, 46, GOLD[2])
		D(41, 35, 2.8, GOLD)})
	outfit(c, "zeus", hand(SNOW), {"back": func():
		bolt(2, 4, 1.1, GOLD)
		bolt(52, 4, 1.1, GOLD),
		"front": func():
		P([19, 15, 18, 8, 23, 11, 27, 4, 32, 9, 37, 4, 41, 11, 46, 8, 45, 15], GOLD)
		for x in [25, 32, 39]: D(x, 13, 1.4, SEA),
		"face": func():
		P([21, 23, 25, 27, 32, 25, 39, 27, 43, 23, 44, 33, 39, 39, 32, 43, 25, 39, 20, 33], SNOW)
		for q in [[25, 31, 28, 38], [32, 33, 32, 41], [39, 31, 36, 38]]: L(q[0], q[1], q[2], q[3], SNOW[0])
		L(29, 29, 35, 29, INK)
		B(25, 16, 6, 2, SNOW)
		B(34, 16, 6, 2, SNOW)})
	outfit(c, "icarus", hand([GOLD[1], MARBLE[1], MARBLE[2], GOLD[3]]), {"back": func():
		wings(SNOW)
		for x in [-8, -3, 2]: PP([x - 1, 16 + (x + 8) * 1.8, x + 3, 16 + (x + 8) * 1.8, x + 1, 23 + (x + 8) * 1.8], GOLD),
		"front": func():
		P([22, 32, 26, 32, 44, 43, 38, 43], GOLD)
		P([42, 32, 38, 32, 20, 43, 26, 43], GOLD)
		D(32, 38, 3, EMBER)})
	outfit(c, "artist", hand([HOT[1], MARBLE[1], MARBLE[2], SEA[2]]), {"front": func():
		P([17, 14, 19, 6, 31, 1, 46, 4, 50, 11, 42, 15, 24, 16], HOT)
		L(33, 2, 35, -2, HOT[0])
		P([18, 36, 46, 36, 44, 50, 20, 50], SNOW)
		D(24, 41, 2.6, SEA)
		D(39, 40, 2.2, HOT)
		D(33, 45, 2.6, GOLD)
		D(28, 47, 1.6, LEAF),
		"face": func(): P([32, 26, 37, 26, 41, 22, 40, 28, 35, 29, 32, 28, 29, 29, 24, 28, 23, 22, 27, 26], [INK])})
	outfit(c, "tourist", hand([RED[1], MARBLE[1], MARBLE[2], MARBLE[3]]), {"front": func():
		P([22, 12, 25, 2, 39, 2, 42, 12], STRAW)
		P([14, 16, 22, 10, 42, 10, 50, 16, 44, 18, 20, 18], STRAW)
		B(23, 8, 18, 3, RED)
		L(22, 32, 28, 39, INK)
		L(42, 32, 36, 39, INK)
		B(25, 38, 14, 9, STEEL)
		B(28, 36, 5, 3, STEEL)
		D(32, 42, 3.6, SEA)
		put(37, 40, RED[2]),
		"face": func():
		B(24, 19, 7, 5, DARK)
		B(34, 19, 7, 5, DARK)
		L(31, 20, 34, 20, INK)
		for x in [25, 35]: L(x, 21, x + 2, 19, SEA[3])})
	outfit(c, "pigeon", hand([STEEL[0], STEEL[1], MARBLE[2], MARBLE[3]]), {"front": func():
		P([16, 7, 24, 1, 34, 0, 38, -7, 44, -8, 47, -4, 45, 2, 41, 8, 32, 11, 25, 10], STEEL)
		P([38, -2, 45, -1, 43, 3, 38, 3], LEAF)
		P([46, -6, 52, -3, 46, -2], EMBER)
		L(22, 5, 33, 7, STEEL[0])
		L(25, 8, 35, 9, STEEL[0])
		put(43, -5, INK)
		put(44, -5, EMBER[2])
		for x in [30, 35]: L(x, 11, x, 14, EMBER[1])
		P([18, 35, 24, 33, 25, 38, 23, 38, 22, 43, 20, 43, 20, 38, 18, 39], SNOW)
		P([38, 13, 42, 13, 41, 19, 39, 19], SNOW)})
	outfit(c, "gorgon", hand(LEAF), {"front": func():
		for q in [[24, 12, 18, 8, 12, 11, 8, 5], [21, 18, 13, 18, 10, 24, 4, 21], [29, 8, 25, 1, 19, 1, 17, -6], [35, 8, 38, 0, 45, 0, 46, -7], [40, 12, 47, 9, 51, 12, 57, 6], [43, 18, 50, 18, 53, 24, 60, 21], [32, 9, 33, 0, 30, -5, 33, -11]]:
			W(q, 2.0, LEAF)
			D(q[6], q[7], 3.2, LEAF)
			put(int(q[6]) - 1, int(q[7]) - 1, HOT[2])
			put(int(q[6]) + 1, int(q[7]) - 1, HOT[2])
		for x in range(21, 44, 4): D(x, 13 - 4 * sin((x - 21) / 22.0 * PI), 2.6, LEAF),
		"face": func(): 
		for x in [27, 36]:
			B(x - 1, 20, 4, 2, HOT)
			put(x, 20, Color.WHITE)
		L(29, 29, 27, 27, INK)
		L(35, 29, 37, 27, INK)})
	outfit(c, "vaporwave", hand(HOT), {"back": sun,
		"front": func():
		W([18, 20, 19, 9, 25, 3, 32, 1, 39, 3, 45, 9, 46, 20], 1.6, DARK)
		B(14, 15, 7, 11, BAND)
		B(43, 15, 7, 11, BAND)
		B(20, 16, 2, 9, DARK)
		B(42, 16, 2, 9, DARK),
		"face": func():
		P([21, 18, 43, 18, 41, 24, 34, 25, 32, 23, 30, 25, 23, 24], DARK)
		L(23, 20, 41, 20, HOT[2])
		L(23, 22, 30, 22, SEA[2])
		L(34, 22, 41, 22, SEA[2])})
	outfit(c, "ruin", hand([LEAF[0], MARBLE[1], MARBLE[2], LEAF[2]]), {"front": func():
		P([19, 14, 23, 7, 32, 5, 40, 8, 36, 12, 32, 10, 29, 15, 25, 12, 22, 18], LEAF)
		W([17, 49, 21, 42, 19, 37, 26, 34, 31, 37, 38, 34, 45, 38], 1.0, [LEAF[1]])
		for q in [[20, 45], [17, 39], [24, 33], [29, 38], [35, 34], [42, 38], [47, 42], [24, 48]]: O(q[0], q[1], 2.8, 1.9, LEAF)
		flower(41, 9, HOT)
		flower(33, 39, SNOW, 1.8)
		flower(20, 34, HOT, 1.8)
		L(40, 24, 37, 28, INK)
		L(37, 28, 40, 32, INK)
		L(36, 43, 33, 49, INK)})
	outfit(c, "monarch", hand(GOLD), {"back": func(): PP([32, 33, 17, 34, 7, 56, 32, 56], RED),
		"front": func():
		P([19, 13, 17, 1, 24, 6, 32, -4, 40, 6, 47, 1, 45, 13], GOLD)
		for q in [[17, 1], [32, -4], [47, 1]]: D(q[0], q[1], 2.0, HOT)
		for x in [25, 32, 39]: D(x, 9, 1.8, BAND)
		P([13, 42, 18, 33, 26, 31, 32, 35, 38, 31, 46, 33, 51, 42, 44, 43, 32, 41, 20, 43], SNOW)
		for q in [[18, 39], [23, 36], [28, 39], [35, 38], [41, 36], [46, 40]]: L(q[0], q[1], q[0], q[1] + 1, INK)})

func sun() -> void:
	O(32, 20, 27, 27, HOT)
	for y in range(20, 48, 5): cut(box(0, y, 64, 1 + (y - 20) / 9))

# --- Shinobi: clans, masks and spirits ---------------------------------------

func shinobi_outfits() -> void:
	var c := "pincushion"
	outfit(c, "ronin", blade(STEEL, 4, 9.0), {"back": func():
		P([44, 11, 48, 15, 12, 52, 8, 48], DARK)
		P([47, 8, 51, 12, 58, 5, 54, 1], RED)
		P([42, 10, 45, 7, 53, 15, 50, 18], GOLD),
		"front": func():
		P([8, 18, 26, 4, 32, 0, 38, 4, 56, 18, 45, 20, 19, 20], STRAW)
		for x in [16, 24, 40, 48]: L(32, 2, x, 18, STRAW[1])
		L(9, 18, 55, 18, STRAW[0])})
	outfit(c, "oni", blade(RED, 3), {"front": func(): PP([24, 14, 19, 8, 18, -2, 23, 3, 29, 11], BONE),
		"face": func():
		P([22, 18, 46, 18, 47, 26, 42, 34, 36, 37, 32, 37, 26, 34, 21, 26], RED)
		PP([24, 19, 32, 22, 31, 24, 24, 22], [INK], 34.0)
		for x in [28, 39]: B(x, 23, 2, 2, GOLD)
		P([26, 29, 42, 29, 39, 33, 29, 33], [INK])
		PP([27, 28, 30, 28, 28, 33], [Color.WHITE], 34.0)
		for x in range(31, 38, 2): put(x, 29, Color.WHITE)
		L(34, 25, 34, 27, RED[0])})
	outfit(c, "shogun", blade(GOLD, 4), {"front": func():
		PP([17, 14, 10, 29, 18, 31, 23, 20], PLUM)
		for y in [21, 25]: PP([14, y, 20, y, 20, y + 1, 13, y + 1], [GOLD[2]])
		P([17, 19, 19, 9, 26, 4, 38, 4, 45, 9, 47, 19], PLUM)
		B(17, 16, 30, 3, GOLD)
		PP([31, 14, 22, 9, 15, -7, 24, 3, 32, 7], GOLD)
		D(32, 11, 2.6, BAND)
		PP([10, 33, 20, 31, 20, 43, 9, 42], RED)
		for y in [35, 39]: PP([10, y, 20, y, 20, y + 1, 10, y + 1], [GOLD[2]])})
	outfit(c, "sakura", blade(HOT, 5), {"back": func():
		PP([32, 36, 10, 25, 4, 34, 10, 45], HOT)
		PP([30, 38, 14, 54, 21, 56, 32, 42], HOT),
		"front": func():
		flower(23, 15, HOT, 3.0)
		flower(43, 13, HOT, 2.4)
		flower(31, 12, [HOT[3]], 2.0)
		flower(40, 36, [HOT[3]], 1.8)
		for q in [[25, 35], [36, 45], [22, 44], [30, 33]]: O(q[0], q[1], 1.6, 1.0, [HOT[3]])})
	outfit(c, "netrunner", blade(SEA, 6), {"front": func():
		B(42, 14, 7, 12, STEEL)
		D(45, 20, 2.2, BAND)
		W([46, 13, 48, 6, 53, 0], 0.8, STEEL)
		D(54, -2, 2.4, BAND)
		W([44, 26, 48, 33, 43, 38], 1.0, [SEA[2]])
		W([42, 27, 45, 34, 39, 37], 1.0, [HOT[2]])
		B(28, 33, 9, 5, STEEL)
		B(30, 34, 5, 2, BAND),
		"face": func():
		P([21, 20, 45, 20, 46, 27, 36, 28, 34, 26, 32, 28, 22, 27], DARK)
		B(23, 22, 21, 3, BAND)})
	outfit(c, "bones", blade(BONE, 4), {"front": func():
		B(31, 31, 3, 9, BONE)
		for y in [32, 35]:
			PP([23, y, 31, y, 31, y + 2, 24, y + 2], BONE, 32.5)
		PP([20, 43, 27, 43, 30, 46, 22, 47], BONE, 32.5),
		"face": func():
		P([22, 20, 46, 20, 46, 27, 42, 30, 41, 36, 27, 36, 26, 30, 22, 27], BONE)
		for x in [29, 39]:
			D(x, 24, 3.0, [INK])
			put(x, 24, HOT[2])
		P([33, 27, 35, 27, 34, 30], [INK])
		L(28, 32, 40, 32, INK)
		for x in range(29, 41, 3): L(x, 31, x, 34, INK)})
	outfit(c, "toad", blade(LEAF, 4), {"front": func():
		P([17, 19, 18, 12, 24, 8, 40, 8, 46, 12, 47, 19], LEAF)
		for x in [22, 42]:
			D(x, 6, 6.2, LEAF)
			D(x, 5, 4.0, SNOW)
			B(x - 2, 4, 4, 2, [INK])
		L(20, 16, 26, 18, LEAF[0])
		L(26, 18, 38, 18, LEAF[0])
		L(38, 18, 44, 16, LEAF[0])
		for x in [30, 34]: put(x, 12, LEAF[0])
		for q in [[23, 37], [41, 35], [38, 45]]: D(q[0], q[1], 1.6, [LEAF[2]])})
	outfit(c, "scarf", blade(RED, 4), {"back": func():
		P([24, 32, 10, 26, 0, 30, -13, 22, -10, 31, 0, 38, 12, 35, 24, 39], RED)
		P([24, 36, 12, 38, 2, 46, -8, 44, 0, 53, 12, 46, 24, 42], RED)
		L(-9, 27, 10, 31, RED[1]),
		"front": func():
		P([18, 30, 23, 27, 31, 31, 45, 28, 47, 33, 44, 38, 30, 39, 19, 37], RED)
		L(20, 33, 30, 35, RED[0])
		L(30, 35, 45, 32, RED[0])
		D(24, 36, 2.4, GOLD)})
	outfit(c, "dragon", blade(GOLD, 3), {"back": func():
		W([20, 48, 4, 52, -3, 42, 6, 33, 0, 23, 6, 14], 4.2, SEA)
		for q in [[-1, 52, -7, 56], [-7, 42, -13, 40], [-3, 26, -10, 24], [2, 14, -5, 9]]: P([q[0] - 1, q[1] - 3, q[0] + 2, q[1] + 3, q[2], q[3]], GOLD)
		P([0, 13, 3, 5, 10, 3, 19, 8, 19, 13, 12, 15, 6, 18], SEA)
		W([5, 5, 2, -2, 5, -7], 1.0, GOLD)
		put(10, 8, HOT[2])
		put(11, 8, HOT[2])
		L(13, 13, 18, 12, INK),
		"front": func():
		for s in [-1, 1]:
			W([32 + s * 8, 13, 32 + s * 12, 5, 32 + s * 11, -5], 1.4, GOLD)
			W([32 + s * 12, 4, 32 + s * 18, 0], 1.1, GOLD)
		D(32, 17, 2.8, SEA)
		for y in [33, 36]:
			for x in range(24, 43, 4): P([x, y, x + 4, y, x + 2, y + 3], SEA)})
	outfit(c, "scrolls", blade(STRAW, 4), {"back": func():
		P([2, 34, 52, 8, 58, 18, 8, 45], STRAW)
		P([-1, 36, 4, 33, 10, 44, 5, 47], RED)
		P([50, 9, 55, 6, 61, 17, 56, 20], RED)
		L(5, 40, 55, 13, STRAW[0]),
		"front": func():
		W([22, 32, 32, 38, 44, 45], 1.2, STRAW)
		B(27, 6, 9, 13, BONE)
		L(31, 8, 31, 16, RED[1])
		L(29, 10, 33, 10, RED[1])
		L(29, 13, 33, 13, RED[1])
		L(29, 16, 33, 15, RED[1])})
	outfit(c, "crow", blade(PLUM, 3, 9.0), {"back": func(): wings(PLUM),
		"front": func():
		for i in 7: P([16 + i * 5, 30, 21 + i * 5, 30, 19 + i * 5, 38 + (i % 2) * 2], PLUM)
		PP([25, 12, 20, 3, 27, 8, 28, -1, 32, 9], PLUM),
		"face": func():
		P([24, 25, 38, 24, 53, 31, 39, 33, 28, 33], GOLD)
		L(30, 29, 50, 31, GOLD[0])
		put(33, 27, INK)})
	outfit(c, "pumpkin", blade(EMBER, 5), {"front": func():
		O(32, 20, 18, 15, EMBER)
		for x in [21, 27, 37, 43]: L(x, 8 if x in [27, 37] else 11, x + (x - 32) * 0.12, 32, EMBER[1])
		cut(pts([23, 20, 45, 20, 45, 28, 41, 30, 38, 28, 35, 31, 32, 28, 29, 31, 26, 28, 23, 29]))
		P([29, 7, 30, 0, 36, -3, 37, 0, 34, 2, 35, 7], LEAF)
		W([36, 5, 42, 2, 45, 5], 0.8, LEAF)
		P([23, 13, 29, 17, 23, 18], [GOLD[3]])
		P([45, 13, 39, 17, 45, 18], [GOLD[3]])})

# --- Dolphin: everything at sea, in three views ------------------------------

func dolphin_outfits() -> void:
	var c := "mitten"
	var mid := func() -> float: return [33.0, 34.0, 32.0][v]
	var look := func() -> Array: return [[37], [30, 42], [23, 39]][v]
	outfit(c, "captain", shell(SNOW, GOLD), {"front": func():
		var m: float = mid.call()
		P([m - 15, 8, m - 11, 0, m, -3, m + 11, 0, m + 15, 8], SNOW)
		B(m - 12, 8, 24, 5, DARK)
		L(m - 11, 11, m + 11, 11, GOLD[2])
		if v == 2: P([m - 10, 13, m + 10, 13, m + 7, 17, m - 7, 17], DARK)
		else: P([m, 12, m + 13, 12, m + 18, 16, m + 4, 16], DARK)
		var b: float = m + [7, 4, 0][v]
		D(b, 6, 3.4, GOLD)
		D(b, 6, 1.4, BAND)
		B(m - 14, 40, 5, 2, GOLD)
		B(m - 14, 43, 5, 2, GOLD)})
	outfit(c, "buccaneer", shell(DARK, GOLD), {"front": func():
		var m: float = mid.call()
		P([m - 20, 8, m - 10, 2, m - 6, -4, m + 6, -4, m + 10, 2, m + 20, 8, m + 10, 15, m, 12, m - 10, 15], DARK)
		for q in [[-20, 8, -10, 14], [-10, 14, 0, 11], [0, 11, 10, 14], [10, 14, 20, 8]]: L(m + q[0], q[1], m + q[2], q[3], GOLD[2])
		D(m, 3, 3.6, BONE)
		B(m - 2, 6, 4, 3, BONE)
		put(int(m) - 2, 3, INK)
		put(int(m) + 1, 3, INK)
		P([19, 33, 45, 33, 43, 38, 20, 38], RED)
		B(m - 3, 33, 6, 5, GOLD),
		"face": func():
		if v == 0: return
		var x: int = look.call()[0]
		L(x - 9, 15, x + 14, 22, INK)
		B(x - 2, 17, 6, 7, [INK])})
	outfit(c, "snorkel", shell(EMBER, SEA), {"front": func():
		var m: float = mid.call()
		W([m - 9, 27, m - 15, 20, m - 16, 8, m - 15, -4], 1.7, EMBER)
		B(m - 18, -6, 6, 4, HOT),
		"face": func():
		var e: Array = look.call()
		var a: float = e[0] - 5
		var b: float = e[-1] + 7
		B(a, 15, b - a, 11, HOT)
		cut(box(a + 2, 17, b - a - 4, 7))
		L(a + 3, 21, a + 6, 18, Color.WHITE)
		B(18, 19, a - 18, 3, HOT)})
	outfit(c, "surfer", shell(HOT, GOLD), {"back": func():
		O(9, 22, 8, 31, GOLD)
		B(8, -6, 2, 57, HOT)
		B(3, 14, 12, 3, SEA)
		B(3, 19, 12, 2, SEA),
		"front": func():
		for i in 6: flower(20 + i * 5, 34 + sin(i / 5.0 * PI) * 4, [HOT, GOLD, SNOW][i % 3], 2.0),
		"face": func():
		for x in look.call(): B(x - 3, 17, 8, 6, EMBER)
		var e: Array = look.call()
		L(20, 18, e[-1] + 4, 18, INK)
		for x in e: L(x - 1, 21, x + 1, 19, EMBER[3])})
	outfit(c, "shark", shell(STEEL, BONE), {"front": func():
		var m: float = mid.call()
		P([m - 6, 7, m - 5, -8, m + 7, 6], STEEL)
		P([m - 15, 27, m - 14, 13, m - 6, 6, m + 6, 6, m + 13, 12, m + 14, 18, m, 15, m - 10, 18, m - 11, 28], STEEL)
		for i in 7: P([m - 10 + i * 3.4, 15, m - 6.6 + i * 3.4, 15, m - 8.3 + i * 3.4, 19], BONE)
		var eyes_at: Array = [[8], [-6, 7], [-7, 7]][v]
		for x in eyes_at: B(m + x - 1, 10, 2, 2, [INK])
		for i in 3: L(m - 13 + i * 2, 29 + i, m - 13 + i * 2, 32 + i, STEEL[0])})
	outfit(c, "narwhal", shell(BONE, SEA), {"front": func():
		var h: Array = [[40, 12, 46, 17, 63, -7], [37, 10, 44, 13, 54, -12], [28, 10, 36, 10, 32, -15]][v]
		P(h, BONE)
		var base := Vector2(h[0] + h[2], h[1] + h[3]) * 0.5
		var side := Vector2(h[2] - h[0], h[3] - h[1]) * 0.5
		var tip := Vector2(h[4], h[5])
		for i in 5:
			var at := base.lerp(tip, 0.12 + i * 0.16)
			var w := side * (0.9 - i * 0.16)
			line(at - w, at + w + (tip - base).normalized() * 2.0, GOLD[1])
		for q in [[24, 20], [21, 27], [27, 15], [24, 43], [38, 41]]: D(q[0], q[1], 1.4, [SEA[0]])})
	outfit(c, "merfolk", shell(PLUM, GOLD), {"front": func():
		var m: float = mid.call()
		P([m - 12, 13, m - 14, 4, m - 6, 8, m, -2, m + 6, 8, m + 14, 4, m + 12, 13, m, 11], GOLD)
		P([m - 5, 9, m - 4, 3, m, 1, m + 4, 3, m + 5, 9], HOT)
		for x in [-2, 0, 2]: L(m, 8, m + x, 3, HOT[1])
		for x in [-14, 14]: D(m + x, 3, 1.8, BONE)
		for i in 8: D(19.5 + i * 3.6, 32 + sin(i / 7.0 * PI) * 4, 1.8, BONE)
		D(32, 39, 2.6, BAND)
		for q in [[24, 43], [29, 45], [34, 43], [39, 42]]: P([q[0] - 2, q[1], q[0] + 2, q[1], q[0], q[1] + 3], PLUM)})
	outfit(c, "diver", shell(GOLD, STEEL), {"front": func():
		var x: float = [36.0, 36.0, 32.0][v]
		O(x, 20, 21 if v < 2 else 19, 19, GOLD)
		cut(oval(x + [5, 4, 0][v], 21, 15, 12))
		for i in 10: put(int(x + cos(i * TAU / 10.0) * (18.5 if v < 2 else 16.5)), int(20 + sin(i * TAU / 10.0) * 16), GOLD[0])
		B(x - 4, 0, 8, 4, GOLD)
		B(18, 35, 29, 5, GOLD)
		for y in 3: put(int(x) - 6 + y * 5, 37, GOLD[0])
		L(x - 7, 15, x - 3, 11, Color.WHITE)
		L(x - 7, 17, x - 2, 12, SEA[3])})
	outfit(c, "duck_ring", shell(GOLD, EMBER), {"back": func(): O(32, 39, 21, 6, [GOLD[1]]),
		"front": func():
		P([10, 37, 15, 41, 25, 43, 39, 43, 49, 41, 54, 37, 55, 43, 49, 49, 38, 52, 26, 52, 15, 49, 9, 43], GOLD)
		L(14, 43, 26, 46, GOLD[3])
		var x: float = [55.0, 53.0, 50.0][v]
		D(x, 33, 6.4, GOLD)
		P([x + 5, 31, x + 12, 34, x + 5, 37], EMBER)
		B(x + 1, 30, 2, 3, [INK])})
	outfit(c, "lifeguard", shell(RED, BONE), {"back": func():
		O(8, 28, 6, 17, RED)
		B(2, 22, 12, 3, BONE)
		B(2, 32, 12, 3, BONE),
		"front": func():
		var m: float = mid.call()
		P([m - 13, 13, m - 12, 5, m - 5, 0, m + 5, 0, m + 12, 5, m + 13, 13], RED)
		if v == 2: P([m - 13, 12, m + 13, 12, m + 10, 17, m - 10, 17], BONE)
		else: P([m - 2, 11, m + 13, 11, m + 21, 15, m + 2, 16], BONE)
		var b: float = m + [5, 3, 0][v]
		B(b - 1, 3, 3, 8, BONE)
		B(b - 3.5, 5.5, 8, 3, BONE)
		L(21, 31, 31, 40, INK)
		L(43, 31, 33, 40, INK)
		D(32, 42, 3, GOLD)
		B(33, 39, 6, 3, GOLD)})
	outfit(c, "octopus", shell(HOT, PLUM), {"front": func():
		var m: float = mid.call()
		for q in [[-9, 8, -15, 12, -14, 20, -18, 23], [-5, 9, -9, 14, -7, 17], [5, 9, 9, 14, 7, 16], [9, 8, 15, 11, 14, 17, 18, 19]]:
			var w := []
			for i in q.size(): w.append(q[i] + (m if i % 2 == 0 else 0.0))
			W(w, 2.0, HOT)
		O(m, 1, 12, 11, HOT)
		for s in [-4.5, 4.5]:
			D(m + s, 2, 3.2, SNOW)
			B(m + s, 2, 2, 2, [INK])
		L(m - 2, 7, m + 2, 7, HOT[0])
		for q in [[-6, -6], [2, -7], [6, -4]]: put(int(m) + q[0], q[1], HOT[3])})
	outfit(c, "angler", shell(DARK, BONE), {"front": func():
		var m: float = mid.call()
		W([m, 12, m + 1, 2, m + 8, -6, m + 18, -6, m + 23, 0], 1.1, STEEL)
		D(m + 23, 4, 4.6, BAND)
		put(int(m) + 21, 2, Color.WHITE)
		for q in [[-12, 14, -19, 8], [-14, 20, -22, 18], [-7, 10, -11, 2]]: P([m + q[0], q[1] - 2, m + q[0] + 2, q[1] + 3, m + q[2], q[3]], STEEL),
		"face": func():
		var t: Array = [[41, 55, 28], [38, 53, 30], [24, 40, 30]][v]
		for x in range(t[0], t[1], 3): P([x, t[2] - 1, x + 3, t[2] - 1, x + 1.5, t[2] + 4], BONE)
		for x in look.call():
			D(x + 1, 20, 3.2, GOLD)
			B(x, 19, 2, 3, [INK])})

# --- Kitsune: shrines, festivals and spirits ---------------------------------

func kitsune_outfits() -> void:
	var c := "cosy"
	outfit(c, "shrine", fan(RED, GOLD), {"back": func(): PP([33, 14, 12, -4, 6, 8, 12, 18], RED, 33.0),
		"front": func():
		P([20, 39, 46, 39, 48, 48, 18, 48], RED)
		for x in [26, 33, 40]: L(x, 41, x, 47, RED[0])
		P([23, 32, 30, 32, 33, 38, 36, 32, 43, 32, 46, 39, 20, 39], SNOW)
		P([28, 32, 30, 32, 33, 37, 36, 32, 38, 32, 33, 40], RED)
		for x in [20, 46]:
			P([x - 3, 15, x + 3, 15, x + 2, 26, x - 2, 26], RED)
			D(x, 27, 2.8, GOLD)})
	outfit(c, "festival", fan(BONE, RED), {"front": func():
		P([39, 13, 38, 0, 45, 6, 51, 6, 58, 0, 58, 13, 54, 21, 48, 25, 43, 21], BONE)
		P([40, 4, 44, 8, 41, 11], RED)
		P([56, 4, 53, 8, 56, 11], RED)
		L(42, 13, 46, 15, INK)
		L(55, 13, 51, 15, INK)
		D(48.5, 19, 1.4, [INK])
		L(41, 18, 45, 19, RED[2])
		L(56, 18, 52, 19, RED[2])
		D(48.5, 9, 1.6, RED)
		B(21, 36, 25, 5, SEA)
		D(33, 38, 3, RED),
		"face": func():
		bare = true
		for q in [[21, 26, 26, 25], [22, 29, 26, 27], [45, 26, 40, 25], [44, 29, 40, 27], [33, 13, 33, 17]]: L(q[0], q[1], q[2], q[3], RED[2])})
	outfit(c, "ninetails", fan(PLUM, FUR), {"back": func():
		for i in 8:
			var a := deg_to_rad(-206.0 + i * 33.5)
			var d := Vector2.from_angle(a)
			var n := d.orthogonal()
			var o := Vector2(32, 38)
			shape([o, o + d * 18 + n * 6.5, o + d * 30 + n * 6, o + d * 40, o + d * 30 - n * 6, o + d * 18 - n * 6.5], FUR)
			shape([o + d * 29 + n * 6, o + d * 40, o + d * 29 - n * 6, o + d * 32], BAND)
			line(o + d * 14, o + d * 27, FUR[0]),
		"front": func():
		P([33, 12, 36, 15, 33, 19, 30, 15], HOT)})
	outfit(c, "moon", fan(DARK, GOLD), {"back": func():
		O(33, 17, 28, 28, GOLD)
		cut(oval(38, 11, 23, 23)),
		"front": func():
		D(33, 14, 3.6, GOLD)
		D(34.5, 13, 2.4, [FUR[2]])
		P([20, 38, 26, 33, 33, 38, 40, 33, 46, 38, 48, 48, 18, 48], PLUM)
		for q in [[23, 41], [30, 45], [38, 42], [43, 46], [27, 38]]: put(q[0], q[1], GOLD[3])
		D(33, 40, 2.4, BAND)})
	outfit(c, "witch", fan(PLUM, LEAF), {"front": func():
		P([22, 12, 28, -2, 34, -13, 45, -12, 40, -6, 39, 0, 44, 12], PLUM)
		P([11, 13, 22, 8, 44, 8, 55, 13, 46, 17, 20, 17], PLUM)
		P([24, 7, 42, 7, 44, 11, 23, 11], HOT)
		B(30, 6, 6, 6, GOLD)
		B(32, 8, 2, 2, [HOT[0]])
		D(46, -11, 2.4, BAND)
		P([21, 33, 45, 33, 47, 38, 19, 38], PLUM)})
	outfit(c, "tea_house", fan(LEAF, BONE), {"front": func():
		P([22, 9, 44, 9, 41, 12, 25, 12], SNOW)
		P([25, -1, 41, -1, 39, 7, 36, 10, 30, 10, 27, 7], SNOW)
		B(26, -1, 14, 2, LEAF)
		W([41, 1, 45, 2, 43, 6, 40, 6], 0.8, SNOW)
		L(29, -4, 31, -8, SNOW[1])
		L(35, -4, 33, -9, SNOW[1])
		P([20, 34, 28, 31, 33, 37, 38, 31, 46, 34, 47, 48, 19, 48], LEAF)
		B(20, 39, 26, 5, GOLD)
		B(30, 38, 6, 7, HOT)
		for q in [[23, 46], [42, 46], [24, 36], [42, 36]]: put(q[0], q[1], LEAF[3])})
	outfit(c, "snow", fan(SNOW, SEA), {"front": func():
		W([18, 20, 21, 10, 27, 4, 33, 2, 39, 4, 45, 10, 48, 20], 1.4, SEA)
		D(18, 21, 5.6, HOT)
		D(48, 21, 5.6, HOT)
		D(18, 21, 2.4, SNOW)
		D(48, 21, 2.4, SNOW)
		P([20, 32, 46, 32, 47, 38, 19, 38], SEA)
		P([37, 36, 44, 36, 45, 50, 38, 50], SEA)
		for x in [24, 30, 36, 42]: L(x, 33, x - 2, 37, SNOW[2])
		for y in [41, 45]: L(38, y, 44, y, SNOW[2])})
	outfit(c, "foxfire", fan(SEA, SNOW), {"back": func():
		flame(-4, 20, 1.2, SEA)
		flame(64, 16, 1.2, SEA)
		flame(6, 2, 0.9, SEA)
		flame(57, -2, 0.9, SEA)
		flame(62, 40, 0.9, SEA),
		"front": func():
		flame(33, 11, 0.7, SEA)
		W([21, 33, 27, 36, 33, 37, 39, 36, 45, 33], 1.4, SEA),
		"face": func():
		bare = true
		for q in [[21, 24, 25, 26], [22, 28, 25, 28], [45, 24, 41, 26], [44, 28, 41, 28]]: L(q[0], q[1], q[2], q[3], SEA[2])})
	outfit(c, "blossom", fan(LEAF, HOT), {"front": func():
		W([20, 16, 26, 11, 33, 9, 40, 11, 46, 16], 1.6, LEAF)
		for q in [[17, 14], [29, 6], [38, 6], [49, 14]]: O(q[0], q[1], 3.0, 1.8, LEAF)
		flower(21, 14, HOT, 2.8)
		flower(27, 10, GOLD, 2.4)
		flower(33.5, 8, SNOW, 3.0)
		flower(40, 10, PLUM, 2.4)
		flower(46, 14, HOT, 2.8)
		for i in 5: O(23 + i * 5, 34 + (i % 2), 2.8, 1.8, LEAF)
		flower(33, 38, HOT, 2.8)
		flower(8, 36, SNOW, 2.2)
		flower(13, 41, HOT, 1.8)})
	outfit(c, "lucky", fan(GOLD, RED), {"front": func():
		P([20, 17, 20, 5, 28, 11, 27, 18, 23, 21], EMBER)
		P([39, 11, 46, 6, 46, 14, 42, 16], DARK)
		B(22, 32, 23, 5, RED)
		D(33, 38, 4.2, GOLD)
		L(31, 39, 35, 39, GOLD[0])
		put(33, 41, GOLD[0])
		O(42, 45, 5, 7, GOLD)
		L(42, 41, 42, 49, GOLD[0])
		L(40, 43, 44, 43, GOLD[0]),
		"face": func():
		bare = true
		for q in [[17, 25, 23, 26], [17, 29, 23, 28], [49, 25, 43, 26], [49, 29, 43, 28]]: L(q[0], q[1], q[2], q[3], INK)})
	outfit(c, "empress", fan(GOLD, PLUM), {"back": func():
		PP([33, 34, 18, 22, 4, 20, 0, 38, 10, 52, 33, 52], RED, 33.0)
		PP([18, 24, 7, 23, 4, 37, 10, 45, 8, 36, 10, 27], [GOLD[2]], 33.0),
		"front": func():
		for s in [-1, 1]:
			W([33 + s * 6, 9, 33 + s * 15, 0, 33 + s * 22, -3], 0.9, GOLD)
			D(33 + s * 22, -3, 2.6, HOT)
			W([33 + s * 14, 14, 33 + s * 17, 22], 0.7, GOLD)
			D(33 + s * 17, 24, 2.0, HOT)
		P([22, 13, 21, 4, 27, 7, 33, -4, 39, 7, 45, 4, 44, 13, 33, 10], GOLD)
		D(33, 6, 2.6, BAND)
		P([20, 34, 28, 31, 33, 38, 38, 31, 46, 34, 48, 48, 18, 48], PLUM)
		B(20, 40, 26, 4, GOLD)})
	outfit(c, "raijin", fan(SEA, GOLD), {"back": func():
		W([5, 38, 1, 22, 6, 6, 18, -5, 33, -9, 48, -5, 60, 6, 65, 22, 61, 38], 1.4, GOLD)
		for q in [[4, 34], [1, 17], [11, 0], [33, -9], [55, 0], [65, 17], [62, 34]]:
			D(q[0], q[1], 5.6, RED)
			D(q[0], q[1], 3.6, BAND),
		"front": func():
		PP([28, 12, 27, 2, 24, -2, 33, 6], GOLD, 33.0)
		B(20, 14, 26, 3, DARK)
		P([20, 39, 46, 39, 48, 48, 18, 48], EMBER)
		for x in [23, 32, 41]: L(x, 41, x + 2, 47, INK)
		bolt(30, 31, 0.5, GOLD)})

# --- The leather jacket: one garment, cut to fit everyone --------------------

## c is the middle and w half the width; m and n are the same for the neck, which moves over when the wearer turns. top is the neckline.
func jacket(c: float, w: float, m: float, n: float, top: float, hem: float) -> void:
	P([c - w, hem - 3, c - w + 1, top + 6, c - w + 4, top + 2, m - n - 2, top, m - n + 1, top, m, top + 8, m + n - 1, top, m + n + 2, top, c + w - 4, top + 2, c + w - 1, top + 6, c + w, hem - 3, c + w - 1, hem, c - w + 1, hem], LEATHER)
	# Sleeves: a seam, a shine along the near arm, and cuffs in the player's colour.
	for s in [-1, 1]: L(c + s * (w - 5), top + 6, c + s * (w - 5), hem - 1, INK)
	L(c - w + 2, top + 6, c - w + 5, top + 3, GLOSS)
	L(c - w + 2, top + 7, c - w + 2, top + 9, LAPEL[2])
	PP([c - w, hem - 4, c - w + 5, hem - 4, c - w + 5, hem - 1, c - w, hem - 1], BAND, c)
	# The collar stands up either side of the chin, lined in the player's colour.
	PP([m - n + 1, top + 2, m - n - 1, top - 4, m - n - 5, top - 6, m - n - 6, top - 1, m - n - 4, top + 3], LEATHER, m)
	PP([m - n + 1, top + 2, m - n, top - 3, m - n - 2, top - 5, m - n - 2, top + 1], BAND, m)
	L(m - n - 5, top - 5, m - n - 5, top - 1, GLOSS)
	# Pointed lapels folded back flat, with a stud on each.
	for s in [-1, 1]:
		P([m + s * (n - 1), top + 1, m + s * (n + 4), top + 3, m + s * (n + 2), top + 5, m + s * (n + 3), top + 7, m + s * 1, top + 12, m, top + 7], LAPEL)
		L(m + s * (n + 4), top + 4, m + s * (n + 2), top + 5, INK)
		L(m + s * (n + 3), top + 7, m + s * 1, top + 12, INK)
		put(int(m + s * (n + 1)), int(top + 3), STEEL[3])
	L(m - n + 1, top + 1, m - 1, top + 7, GLOSS)
	# The zip runs down off centre, past a slanted pocket, to a belt with a buckle.
	for y in range(int(top) + 10, int(hem) - 2):
		put(int(m) + 2, y, STEEL[3] if y % 2 else STEEL[1])
		put(int(m) + 3, y, INK)
	L(c - w + 7, hem - 5, c - w + 10, hem - 7, STEEL[2])
	B(c - w + 6, hem - 2, w * 2 - 12, 2, [INK])
	B(m, hem - 3, 5, 3, STEEL)
	put(int(m) + 2, int(hem) - 2, INK)

func leather_jackets() -> void:
	# A lighter glove, and steel for the rest: dark leather is lost against a dark map once it leaves the body.
	var glove := [LEATHER[2], LAPEL[1], LAPEL[2], GLOSS]
	outfit("duffel", "rebel", hand(glove), {"front": func(): jacket(32, 19, 32, 6, 33, 51)})
	outfit("pincushion", "biker", blade(STEEL, 6), {"front": func(): jacket(32, 15, 32, 6, 33, 48)})
	outfit("mitten", "rocker", shell(STEEL, glove), {"front": func(): jacket([31, 32, 32][v], 16, [35, 34, 32][v], [6, 6, 7][v], 33, 49)})
	outfit("cosy", "greaser", fan(STEEL, glove), {"front": func(): jacket(33, 15, 33, 6, 33, 48)})
