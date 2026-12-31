extends "res://tools/make_neon_pixels.gd"
## Draws the lobby's locals with the same tools as the fighters: body, lights and face on a 64 x 64 grid, hats and
## anything else that sticks out as a layer on a 96 x 96 one. Run: godot --headless --path . -s tools/make_folk.gd
const FROG := [Color("14594f"), Color("1f9a68"), Color("46e08c"), Color("c4ffdc")]
const NAVY := [Color("141a55"), Color("2136a0"), Color("3557e0"), Color("8fb0ff")]
const ROBE := [Color("2f1870"), Color("5230b4"), Color("7a55ec"), Color("c4acff")]
const HAIR := [Color("2b1260"), Color("44218c"), Color("6536c0"), Color("a57cf5")]
const MOUSE := [Color("5d5688"), Color("8d86b8"), Color("b7b0e0"), Color("ece8ff")]
const LIME := [Color("1c7a4a"), Color("35b84a"), Color("86ee4e"), Color("e2ffb0")]
const FLECK := [Color("1d4fd8"), Color("2f7bff"), Color("3f8cff"), Color("9fd0ff")]
const CORD := [Color("8a2f4a"), Color("d9532f"), Color("ff8f3c"), Color("ffd08a")]
const BOOT := [Color("2a0f45"), Color("4a1f68"), Color("7a3a8c"), Color("b96fc0")]

func run() -> void:
	frog()
	wizard()
	lady()
	mouse()
	sage()
	antics()
	lovers()
	quit()

func local(id: String, parts: Array, face: Callable, talk: Callable, feet: Array) -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "folk/%s/gear" % id)
	character("../folk/" + id, parts, face, func(): pass, not feet.is_empty())
	# Lit parts are told apart by which ramp they use, and that has to be checked in this script.
	start(64, 64)
	img.fill(Color.BLACK)
	for p in parts: shape(p[0], WHITE if is_same(p[1], BAND) else [Color.BLACK])
	big("folk/%s/trim" % id)
	start(64, 64)
	talk.call()
	big("folk/%s/talk" % id)
	if not feet.is_empty():
		start(16, 12)
		flat = true
		shape(pts([2, 3, 10, 3, 14, 7, 14, 10, 2, 10]), feet)
		flat = false
		outline()
		big("folk/%s/foot" % id)
	# The scene was written as a fighter's: point it here, and leave out the weapon.
	var file := DIR + "folk/%s/skin.tscn" % id
	var s := FileAccess.get_file_as_string(file).replace("classes/../folk", "folk").replace("classes/foot.png", "folk/%s/foot.png" % id)
	s = s.left(s.find("\n[node name=\"Weapon\""))
	s = RegEx.create_from_string("\\[ext_resource[^\\n]*(weapon%s)\\.png[^\\n]*\\n" % ("" if not feet.is_empty() else "|foot")).sub(s, "", true)
	FileAccess.open(file, FileAccess.WRITE).store_string(s)
	DirAccess.remove_absolute(DIR + "folk/%s/weapon.png" % id)

## part is "front" or "back". Points are given on the body's grid, and may run 16 past it on every side.
func layer(id: String, part: String, parts: Array) -> void:
	var moved := parts.map(func(p): return [p[0].map(func(v): return v + Vector2(16, 16)), p[1]])
	start(96, 96)
	flat = true
	for p in moved: shape(p[0], p[1])
	flat = false
	outline()
	big("folk/%s/gear/own_%s" % [id, part])
	start(96, 96)
	img.fill(Color.BLACK)
	for p in moved: shape(p[0], WHITE if is_same(p[1], BAND) else [Color.BLACK])
	big("folk/%s/gear/own_%s_trim" % [id, part])

func spark(x: float, y: float, r: float) -> Array:
	var p := []
	for i in 10: p.append(Vector2(x, y) + Vector2.from_angle(i * TAU / 10.0 - PI / 2.0) * (r if i % 2 == 0 else r * 0.5))
	return [p, BAND]

## A shine-eyed pupil.
func pupil(x: int, y: int, c := INK) -> void:
	for i in 3:
		for j in 4: put(x + i, y + j, c)
	put(x, y, Color.WHITE)

func frog() -> void:
	var look := func():
		pupil(21, 12)
		pupil(44, 12)
		for x in [24, 25, 43, 44]: put(x, 26, HOT[2])
	local("frog", [[pts([20, 47, 21, 35, 25, 31, 41, 31, 45, 35, 46, 47]), NAVY], [pts([28, 31, 38, 31, 33, 38]), FROG], [pts([32, 43, 34, 43, 33, 48]), [NAVY[0]]],
		[box(20, 39, 26, 4), BAND], [pts([34, 42, 38, 42, 40, 47, 37, 47]), BAND],
		[oval(33, 23, 14.5, 11.5), [FROG[1]]], [oval(33, 21, 14.5, 11.5), FROG],
		[oval(21, 13, 7, 7), FROG], [oval(45, 13, 7, 7), FROG], [oval(21, 13, 5, 5), [Color("f4f8ff")]], [oval(45, 13, 5, 5), [Color("f4f8ff")]]],
		func():
			look.call()
			line(Vector2(28, 26), Vector2(30, 27), INK)
			line(Vector2(30, 28), Vector2(37, 28), INK)
			line(Vector2(37, 27), Vector2(40, 25), INK),
		func():
			look.call()
			shape(pts([28, 24, 40, 24, 38, 30, 30, 30]), [INK])
			shape(pts([31, 28, 37, 28, 36, 30, 32, 30]), [HOT[2]]), FROG)
	# A mitt with its thumb up.
	start(16, 16)
	flat = true
	shape(pts([4, 7, 12, 7, 13, 12, 5, 13]), FROG)
	shape(pts([5, 8, 5, 2, 8, 2, 8, 8]), FROG)
	flat = false
	for y in [9, 11]: line(Vector2(9, y), Vector2(12, y), FROG[1])
	outline()
	big("folk/frog/hand")

func wizard() -> void:
	local("wizard", [[pts([16, 47, 15, 38, 18, 30, 26, 27, 40, 29, 46, 35, 48, 47]), ROBE], [box(16, 44, 32, 2), BAND],
		spark(22, 37, 4.0), spark(40, 40, 3.4), spark(30, 41, 2.6), spark(26, 30, 2.6),
		[oval(35, 23, 11, 10.5), [SKIN[1]]], [oval(35, 21, 11, 10.5), SKIN],
		[pts([25, 22, 28, 22, 31, 28, 47, 28, 45, 35, 40, 42, 35, 38, 29, 32]), FUR], [pts([31, 27, 39, 25, 50, 28, 50, 31, 41, 29, 33, 31]), [FUR[3]]],
		[pts([40, 19, 47, 19, 55, 23, 56, 27, 52, 28, 46, 26, 40, 25]), [SKIN[1]]], [pts([40, 19, 47, 19, 54, 22, 54, 25, 46, 24, 40, 23]), SKIN]],
		func():
			eyes(34, 41, 18, INK, 3)
			put(34, 18, Color.WHITE)
			put(41, 18, Color.WHITE)
			for x in 5: put(32 + x, 15 + x / 3, FUR[1])
			for x in 4: put(41 + x, 16 - x / 3, FUR[1]),
		func():
			eyes(34, 41, 18, INK, 3)
			put(34, 18, Color.WHITE)
			put(41, 18, Color.WHITE)
			for x in 5: put(32 + x, 14 + x / 3, FUR[1])
			for x in 4: put(41 + x, 15 - x / 3, FUR[1])
			shape(oval(41, 32, 3.4, 2.6), [INK]), BOOT)
	layer("wizard", "front", [[pts([22, 15, 27, 2, 24, -7, 17, -11, 27, -12, 34, -5, 41, 5, 47, 14]), ROBE], [pts([18, 16, 34, 11, 50, 13, 51, 17, 34, 16, 19, 20]), BAND], spark(33, 5, 3.6)])

func lady() -> void:
	var look := func():
		for x in [31, 40]:
			for i in 5:
				for j in 6: put(x + i, 19 + j, Color.WHITE)
			for i in 3:
				for j in 5: put(x + 1 + i, 20 + j, ROBE[1])
			for j in 3: put(x + 2, 21 + j, INK)
			put(x + 1, 20, Color("d6fbff"))
			line(Vector2(x - 1, 18), Vector2(x + 5, 18), INK)
			put(x - 1, 17, INK)
		for x in [29, 30, 45]: put(x, 27, HOT[2])
	local("lady", [[pts([18, 45, 18, 22, 22, 14, 44, 14, 48, 22, 46, 34, 40, 37, 25, 40]), HAIR],
		[pts([16, 51, 21, 41, 26, 34, 27, 31, 40, 31, 41, 34, 45, 41, 50, 51]), HOT], [box(17, 48, 32, 2), BAND], [pts([29, 31, 38, 31, 33, 36]), SKIN], [box(24, 37, 19, 3), BAND],
		[pts([27, 17, 45, 17, 47, 26, 42, 32, 31, 32, 26, 27]), SKIN], [pts([45, 23, 52, 25, 51, 28, 45, 28]), [SKIN[1]]], [pts([45, 23, 52, 25, 45, 26]), SKIN],
		[pts([20, 23, 23, 13, 44, 12, 46, 18, 34, 17, 28, 20, 26, 29, 21, 31]), HAIR]],
		func():
			look.call()
			for x in 4: put(36 + x, 29, HOT[1]),
		func():
			look.call()
			shape(oval(38, 29, 2.6, 2.4), [HOT[0]]), [])
	layer("lady", "back", [[pts([12, -12, 4, -2, 2, 10, -4, 24, -8, 34, 2, 31, 9, 33, 12, 20, 17, 6]), FUR], [pts([-7, 31, -8, 34, 2, 31, 9, 33, 10, 30, 2, 28]), BAND]])
	layer("lady", "front", [[pts([20, 17, 12, -14, 16, -14, 45, 11]), ROBE], [pts([18, 17, 32, 11, 45, 9, 46, 13, 33, 15, 20, 21]), BAND], spark(27, 5, 3.0)])

func mouse() -> void:
	var look := func():
		pupil(37, 19)
		for x in [32, 33]: put(x, 26, HOT[2])
		for w in [[50, 28, 47, 33], [46, 29, 42, 34]]: line(Vector2(w[0], w[1]), Vector2(w[2], w[3]), MOUSE[0])
	local("mouse", [[oval(21, 11, 8, 8), MOUSE], [oval(21, 11, 5, 5), [Color("ff9be8")]],
		[pts([20, 47, 23, 35, 27, 31, 40, 31, 43, 35, 46, 47]), SEA], [box(21, 39, 24, 3), BAND], [pts([29, 31, 38, 31, 33, 36]), [FUR[2]]],
		[pts([20, 23, 24, 16, 32, 13, 40, 15, 47, 21, 62, 27, 60, 31, 46, 32, 36, 35, 26, 33, 21, 29]), [MOUSE[1]]],
		[pts([20, 21, 24, 15, 32, 12, 40, 14, 47, 20, 62, 26, 60, 29, 46, 30, 36, 33, 26, 31, 21, 27]), MOUSE],
		[oval(37, 9, 8, 8), MOUSE], [oval(37, 9, 5, 5), [Color("ff9be8")]], [oval(60.5, 27, 2.4, 2.4), HOT]],
		func():
			look.call()
			line(Vector2(42, 30), Vector2(53, 29), MOUSE[0]),
		func():
			look.call()
			shape(pts([40, 29, 55, 28, 50, 32, 42, 33]), [INK]), BOOT)
	# A dagger tucked through his belt.
	layer("mouse", "front", [[pts([35, 40, 39, 39, 41, 48, 40, 49]), MARBLE], [pts([32, 39, 41, 36, 42, 38, 33, 41]), COIN], [pts([34, 33, 37, 32, 39, 37, 36, 38]), [BOOT[1]]], [oval(35, 32, 1.8, 1.8), HOT]])

## Green hair, round glasses, a nose ring and loud dungarees with badges on.
func sage() -> void:
	var look := func():
		for x in [28, 38]:
			for i in 7:
				for j in 7:
					var edge: bool = i in [0, 6] or j in [0, 6]
					if edge and i in [0, 6] and j in [0, 6]: continue
					put(x + i, 18 + j, INK if edge else Color.WHITE)
			for i in 2:
				for j in 3: put(x + 3 + i, 20 + j, INK)
		for x in [35, 36, 37]: put(x, 20, INK)
		for p in [[36, 26], [38, 26], [37, 27]]: put(p[0], p[1], COIN[1])
		for x in [27, 28, 45, 46]: put(x, 27, HOT[2])
	local("sage", [[pts([17, 36, 16, 20, 21, 11, 45, 11, 50, 20, 49, 35, 44, 31, 22, 31]), LIME],
		[pts([19, 47, 20, 36, 25, 31, 41, 31, 46, 36, 47, 47]), MARBLE], [box(20, 35, 6, 2), SEA], [box(41, 35, 6, 2), SEA], [box(20, 39, 6, 2), SEA], [box(41, 39, 6, 2), SEA],
		[box(23, 30, 4, 8), CORD], [box(39, 30, 4, 8), CORD], [pts([24, 35, 42, 35, 42, 41, 46, 42, 47, 49, 35, 49, 34, 46, 32, 46, 31, 49, 19, 49, 20, 42, 24, 41]), CORD],
		[box(29, 37, 8, 5), [CORD[1]]], [box(20, 47, 11, 2), [CORD[3]]], [box(35, 47, 12, 2), [CORD[3]]],
		[oval(25, 36, 1.7, 1.7), BAND], [oval(41, 36, 1.7, 1.7), BAND], [oval(39, 40, 1.6, 1.6), HOT],
		[oval(34, 23, 13, 10.5), [SKIN[1]]], [oval(34, 21.5, 13, 10.5), SKIN],
		[pts([19, 25, 18, 14, 24, 8, 46, 8, 50, 14, 49, 24, 46, 17, 40, 15, 35, 18, 31, 15, 26, 18, 23, 19, 22, 27]), LIME],
		[oval(24, 11, 5, 5), LIME], [oval(31, 8, 5.5, 5), LIME], [oval(39, 8, 5.5, 5), LIME], [oval(46, 12, 4.5, 5), LIME],
		# Blue flecks.
		[pts([23, 8, 25, 8, 22, 16, 20, 16]), FLECK], [pts([33, 5, 35, 5, 34, 12, 32, 12]), FLECK], [pts([42, 7, 44, 8, 46, 14, 44, 14]), FLECK],
		[pts([17, 25, 19, 25, 19, 33, 17, 33]), FLECK], [pts([47, 22, 49, 22, 48, 30, 46, 30]), FLECK], [pts([28, 11, 30, 11, 28, 16, 27, 16]), FLECK]],
		func():
			look.call()
			line(Vector2(34, 29), Vector2(39, 29), INK)
			put(40, 28, INK),
		func():
			look.call()
			shape(oval(37, 29.5, 3.6, 2.4), [INK]), HOT)
	# The cane, held by its middle so it can be twirled.
	start(20, 40)
	flat = true
	shape(box(9, 7, 3, 28), HOT)
	shape(pts([9, 10, 9, 6, 11, 3, 15, 3, 17, 6, 17, 10, 14, 10, 14, 7, 12, 7, 12, 10]), HOT)
	for y in [13, 27]: shape(box(9, y, 3, 3), [MARBLE[3]])
	shape(box(8, 34, 5, 3), COIN)
	shape(oval(10, 20, 4, 3.6), SKIN)
	flat = false
	outline()
	big("folk/sage/cane")

## The two in the lair, each kissing, strolling and caught. Both look right; the game turns her round.
const TAN := [Color("a8604e"), Color("d99572"), Color("f2bd94"), Color("ffe0bd")]
const GREY := [Color("5a5f7d"), Color("8b91ad"), Color("b9bfd4"), Color("eef1fb")]
const LEATHER := [Color("0a0814"), Color("191527"), Color("2d2843"), Color("6f6a94")]
const JET := [Color("0f0b1f"), Color("1d1738"), Color("33295c"), Color("6a5aa8")]
const DRESS := [Color("0f5a6e"), Color("1792a0"), Color("2fd0cf"), Color("b4fff4")]
func lovers() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "folk/lovers")
	var him := [[pts([17, 49, 18, 38, 25, 31, 42, 31, 48, 38, 49, 49]), LEATHER], [pts([29, 31, 39, 31, 37, 49, 32, 49]), GREY],
		[pts([25, 31, 30, 30, 34, 40, 30, 43, 24, 36]), LEATHER], [pts([42, 31, 38, 30, 36, 40, 39, 43, 45, 36]), LEATHER],
		[box(23, 42, 5, 1), [LEATHER[3]]], [box(41, 42, 5, 1), [LEATHER[3]]], [box(35, 41, 1, 8), [COIN[2]]],
		[oval(34, 23, 12.5, 10.5), [TAN[1]]], [oval(34, 21.5, 12.5, 10.5), TAN],
		[pts([20, 24, 19, 15, 24, 8, 33, 5, 43, 6, 48, 11, 48, 18, 45, 14, 38, 13, 31, 15, 25, 15, 23, 24]), GREY], [pts([27, 9, 36, 7, 44, 9, 36, 10]), [GREY[3]]]]
	var her := [[pts([18, 42, 17, 18, 22, 8, 44, 8, 49, 18, 47, 26, 27, 34, 26, 44]), JET],
		[pts([21, 49, 22, 38, 27, 32, 41, 32, 46, 38, 47, 49]), DRESS], [pts([29, 31, 39, 31, 34, 37]), TAN],
		[oval(34, 23, 12, 10.5), [TAN[1]]], [oval(34, 21.5, 12, 10.5), TAN],
		[pts([19, 38, 18, 16, 24, 7, 43, 7, 48, 14, 48, 20, 43, 14, 34, 14, 26, 18, 25, 38]), JET], [pts([26, 9, 38, 8, 30, 11]), [JET[3]]], [oval(23, 14, 2.4, 2.4), HOT]]
	for who in [["him", him], ["her", her]]:
		for mood in ["kiss", "stroll", "caught"]:
			start(64, 64)
			for p in who[1]: shape(p[0], p[1])
			outline()
			var lash: Color = GREY[0] if who[0] == "him" else JET[0]
			for x in [30, 40]:
				if mood == "kiss":
					line(Vector2(x, 21), Vector2(x + 4, 21), INK)
					put(x, 20, INK)
					put(x + 4, 20, INK)
				else:
					for i in 4:
						for j in 5: put(x + i, 18 + j, Color.WHITE)
					for i in 2:
						for j in 3: put(x + 1 + i, 19 + j, INK)
				line(Vector2(x, 17 if mood == "kiss" else 14), Vector2(x + 4, 17 if mood == "kiss" else 14), lash)
			for x in [27, 28, 45]: put(x, 25, HOT[2])
			if mood == "kiss": shape(oval(45.5, 27.5, 1.8, 1.6), [HOT[1]])
			elif mood == "stroll":
				line(Vector2(34, 27), Vector2(39, 27), INK)
				put(33, 26, INK)
				put(40, 26, INK)
			else: shape(oval(37.5, 28, 2.2, 2.6), [INK])
			big("folk/lovers/%s_%s" % [who[0], mood])

## The frog's other hands.
func antics() -> void:
	start(16, 16)
	flat = true
	shape(pts([3, 8, 13, 8, 13, 14, 4, 14]), FROG)
	shape(box(7, 0, 3, 9), FROG)
	shape(box(4, 6, 3, 3), FROG)
	shape(box(10, 6, 3, 3), FROG)
	flat = false
	for x in [6, 10]: line(Vector2(x, 9), Vector2(x, 11), FROG[1])
	outline()
	big("folk/frog/rude")
