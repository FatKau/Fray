extends SceneTree
## Draws the neon theme's pixel art. Run: godot --headless --path . -s tools/make_neon_pixels.gd
const DIR := "res://themes/neon/"
const INK := Color("12062b")
# Darkest to lightest.
const MARBLE := [Color("4b3a8c"), Color("8a74d6"), Color("c6b6ff"), Color("f4ecff")]
const HOT := [Color("6a1b7a"), Color("b92d9c"), Color("ff4fd8"), Color("ffc4f0")]
const SEA := [Color("1d2a7a"), Color("2f5fd0"), Color("2ee6ff"), Color("d6fbff")]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
var img: Image
var flat := false               # one tone only, for bodies the shader lights

func _init() -> void: run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "decor")
	bust()
	pillar()
	torii()
	palm()
	yacht()
	jetski()
	wakeboard()
	windsurf()
	whale()
	petal()
	characters()
	dolphin_turn()
	grins()
	shots()
	await cities()
	hills_layer()
	quit()

func start(w: int, h: int) -> void: img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)

func put(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)

## Fills a polygon with a ramp, lit from the left, dithered between tones.
func shape(points: Array, ramp: Array, light := 0.75, falloff := 0.7) -> void:
	if flat:
		light = 0.64
		falloff = 0.0
	var poly := PackedVector2Array(points)
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly: box = box.expand(p)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly): continue
			var v := light - (x - box.position.x) / maxf(1.0, box.size.x) * falloff
			v += (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5) * 0.28
			put(x, y, ramp[clampi(int(v * ramp.size()), 0, ramp.size() - 1)])

func disc(cx: float, cy: float, r: float, ramp: Array, light := 0.85) -> void:
	var pts := []
	for i in 12: pts.append(Vector2(cx, cy) + Vector2.from_angle(i * TAU / 12.0) * r)
	shape(pts, ramp, light)

func line(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in n + 1:
		var p := a.lerp(b, i / float(n))
		put(int(p.x), int(p.y), c)

func outline(c := INK) -> void:
	var src: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0: continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, c)
					break

func save(name: String) -> void: img.save_png(DIR + name + ".png")

## A marble head in profile, looking left, on a plinth.
func bust() -> void:
	start(48, 66)
	shape([Vector2(12, 58), Vector2(38, 58), Vector2(40, 65), Vector2(10, 65)], MARBLE, 0.6)
	shape([Vector2(16, 53), Vector2(34, 53), Vector2(36, 58), Vector2(14, 58)], MARBLE, 0.9)
	shape([Vector2(8, 52), Vector2(14, 44), Vector2(20, 41), Vector2(32, 40), Vector2(42, 46), Vector2(43, 52), Vector2(30, 55)], MARBLE)
	shape([Vector2(20, 30), Vector2(31, 30), Vector2(33, 42), Vector2(27, 47), Vector2(20, 42)], MARBLE, 0.7)
	shape([Vector2(16, 10), Vector2(24, 6), Vector2(34, 9), Vector2(37, 18), Vector2(34, 30), Vector2(27, 36), Vector2(19, 38), Vector2(15, 36), Vector2(16, 33),
		Vector2(14, 31), Vector2(15, 29), Vector2(13, 27), Vector2(10, 26), Vector2(14, 20), Vector2(14, 14)], MARBLE, 0.95, 0.55)
	for c in [[18, 9, 4], [23, 6, 4], [29, 7, 4.5], [34, 11, 4], [36, 17, 4], [36, 23, 3.5], [33, 28, 3.5], [25, 10, 3.5], [30, 14, 3.5], [32, 21, 3]]:
		disc(c[0], c[1], c[2], MARBLE, 0.75)
	line(Vector2(15, 18), Vector2(21, 17), MARBLE[1])
	line(Vector2(16, 21), Vector2(20, 20), MARBLE[0])
	put(17, 20, MARBLE[3])
	line(Vector2(14, 31), Vector2(18, 31), MARBLE[0])
	disc(28, 24, 2.4, MARBLE, 0.5)
	line(Vector2(21, 44), Vector2(27, 51), MARBLE[1])
	line(Vector2(34, 42), Vector2(27, 51), MARBLE[1])
	outline()
	save("decor/bust")

func pillar() -> void:
	start(30, 100)
	shape([Vector2(5, 12), Vector2(25, 12), Vector2(24, 90), Vector2(6, 90)], MARBLE, 0.95, 0.75)
	for x in [9, 13, 17, 21]: line(Vector2(x, 14), Vector2(x, 88), MARBLE[1] if x < 16 else MARBLE[0])
	shape([Vector2(2, 3), Vector2(28, 3), Vector2(28, 7), Vector2(2, 7)], MARBLE, 0.95)
	disc(5, 10, 4, MARBLE)
	disc(25, 10, 4, MARBLE, 0.6)
	shape([Vector2(5, 7), Vector2(25, 7), Vector2(25, 12), Vector2(5, 12)], MARBLE, 0.8)
	for p in [Vector2(5, 10), Vector2(25, 10)]: put(int(p.x), int(p.y), INK)
	shape([Vector2(3, 90), Vector2(27, 90), Vector2(27, 94), Vector2(3, 94)], MARBLE, 0.9)
	shape([Vector2(1, 94), Vector2(29, 94), Vector2(29, 99), Vector2(1, 99)], MARBLE, 0.7)
	# A broken chip and a crack.
	line(Vector2(19, 30), Vector2(15, 38), MARBLE[0])
	line(Vector2(15, 38), Vector2(18, 47), MARBLE[0])
	outline()
	save("decor/pillar")

func torii() -> void:
	start(80, 60)
	shape([Vector2(2, 2), Vector2(12, 7), Vector2(68, 7), Vector2(78, 2), Vector2(76, 11), Vector2(4, 11)], HOT, 0.8, 0.4)
	shape([Vector2(8, 11), Vector2(72, 11), Vector2(72, 14), Vector2(8, 14)], HOT, 0.45)
	shape([Vector2(11, 22), Vector2(69, 22), Vector2(69, 27), Vector2(11, 27)], HOT, 0.75, 0.4)
	for x in [18, 56]: shape([Vector2(x + 1, 14), Vector2(x + 6, 14), Vector2(x + 7, 59), Vector2(x, 59)], HOT, 0.9)
	shape([Vector2(37, 14), Vector2(43, 14), Vector2(43, 22), Vector2(37, 22)], HOT, 0.6)
	outline()
	save("decor/torii")

func palm() -> void:
	start(56, 80)
	for i in 30:
		var y := 79 - i * 2
		var x := 24 + int(sin(i / 30.0 * 1.5) * 8)
		shape([Vector2(x, y - 2), Vector2(x + 5, y - 2), Vector2(x + 6, y), Vector2(x, y)], HOT, 0.45 if i % 2 == 0 else 0.3)
	var top := Vector2(34, 20)
	for a in [-2.9, -2.3, -1.7, -1.1, -0.4, 0.2, 3.5]:
		var mid: Vector2 = top + Vector2.from_angle(a) * 14 + Vector2(0, -4)
		var end: Vector2 = top + Vector2.from_angle(a) * 24 + Vector2(0, 8)
		shape([top, mid + Vector2(0, -3), end, mid + Vector2(0, 4)], SEA, 0.8, 0.5)
		line(top, mid, SEA[0])
		line(mid, end, SEA[0])
	disc(34, 22, 3, HOT, 0.6)
	outline()
	save("decor/palm")

## A sleek white motor yacht with lit windows, facing right.
func yacht() -> void:
	start(112, 48)
	var white := [Color("8a86b8"), Color("c4c2e6"), Color("eceaff"), Color("ffffff")]
	shape([Vector2(4, 30), Vector2(108, 27), Vector2(96, 40), Vector2(14, 42), Vector2(6, 38)], white, 0.9, 0.5)
	shape([Vector2(20, 30), Vector2(26, 20), Vector2(78, 19), Vector2(90, 28)], white, 0.9, 0.5)
	shape([Vector2(34, 20), Vector2(40, 11), Vector2(62, 11), Vector2(72, 19)], white, 0.95, 0.5)
	for x in range(30, 80, 7):
		for y in range(23, 26):
			for o in 4: put(x + o, y, Color("ffd97a"))
	for x in range(42, 63):
		for y in range(14, 17): put(x, y, Color("1c1448"))
	for x in range(16, 94, 9):
		put(x, 34, Color("2ee6ff"))
		put(x + 1, 34, Color("2ee6ff"))
	line(Vector2(7, 37), Vector2(100, 33), Color("e0b040"))
	line(Vector2(51, 11), Vector2(51, 2), Color("c6b6ff"))
	line(Vector2(51, 3), Vector2(58, 5), Color("ff4fd8"))
	line(Vector2(90, 27), Vector2(105, 26), Color("c6b6ff"))
	outline()
	save("decor/yacht")

## A wakeboarder mid-air behind a little tow boat, heading right.
func wakeboard() -> void:
	start(120, 48)
	var skin := [Color("7a4632"), Color("a86a48"), Color("d08e66"), Color("eab48c")]
	# Tow boat in front.
	shape([Vector2(80, 34), Vector2(104, 32), Vector2(118, 36), Vector2(110, 44), Vector2(84, 44)], SEA, 0.9, 0.5)
	shape([Vector2(88, 28), Vector2(100, 28), Vector2(104, 34), Vector2(86, 35)], MARBLE, 0.9)
	shape(oval(93, 24, 3, 4), skin)
	line(Vector2(44, 20), Vector2(86, 30), Color("f4ecff"))
	# Rider, knees bent, board tipped up.
	shape([Vector2(8, 34), Vector2(14, 31), Vector2(46, 38), Vector2(48, 42), Vector2(40, 42)], HOT, 0.9, 0.5)
	shape([Vector2(20, 33), Vector2(22, 24), Vector2(30, 24), Vector2(36, 36), Vector2(31, 37), Vector2(27, 29), Vector2(25, 34)], [Color("0a0614"), Color("241c36")])
	shape([Vector2(19, 25), Vector2(24, 12), Vector2(33, 13), Vector2(31, 25)], HOT, 0.9)
	shape([Vector2(30, 15), Vector2(45, 18), Vector2(45, 22), Vector2(30, 20)], skin)
	shape(oval(28, 8, 5, 5), skin)
	shape([Vector2(22, 7), Vector2(25, 2), Vector2(32, 2), Vector2(34, 6), Vector2(27, 6)], [Color("e0b040"), Color("ffd97a")])
	outline()
	save("decor/wakeboard")

## A windsurfer leaning back under a striped sail, heading right.
func windsurf() -> void:
	start(56, 64)
	var skin := [Color("7a4632"), Color("a86a48"), Color("d08e66"), Color("eab48c")]
	shape([Vector2(4, 56), Vector2(48, 55), Vector2(55, 57), Vector2(46, 61), Vector2(10, 61)], MARBLE, 0.9, 0.5)
	line(Vector2(32, 56), Vector2(36, 3), Color("f4ecff"))
	shape([Vector2(36, 3), Vector2(52, 22), Vector2(50, 40), Vector2(34, 46)], HOT, 0.95, 0.5)
	shape([Vector2(36, 14), Vector2(49, 25), Vector2(48, 32), Vector2(35, 26)], SEA, 0.95, 0.4)
	shape([Vector2(14, 56), Vector2(16, 45), Vector2(22, 41), Vector2(26, 44), Vector2(21, 47), Vector2(20, 56)], [Color("0a0614"), Color("241c36")])
	shape([Vector2(16, 44), Vector2(14, 30), Vector2(22, 29), Vector2(25, 43)], SEA, 0.9)
	shape([Vector2(20, 31), Vector2(34, 34), Vector2(34, 38), Vector2(20, 36)], skin)
	shape(oval(16, 24, 5, 5), skin)
	shape([Vector2(10, 23), Vector2(13, 18), Vector2(20, 18), Vector2(22, 22), Vector2(14, 22)], [Color("0a0614"), Color("241c36")])
	outline()
	save("decor/windsurf")

## A big bearded fella in shades and a gold chain, riding a jetski to the right.
func jetski() -> void:
	start(56, 48)
	var skin := [Color("5a3020"), Color("8a4f32"), Color("a9673f"), Color("c98a5c")]
	var black := [Color("0a0614"), Color("151022"), Color("241c36"), Color("3a3052")]
	var white := [Color("9a98c8"), Color("d0cef0"), Color("f2f0ff"), Color("ffffff")]
	var gold := Color("ffd23f")
	# Hull and saddle.
	shape([Vector2(3, 34), Vector2(30, 32), Vector2(40, 26), Vector2(54, 35), Vector2(46, 43), Vector2(9, 43)], HOT, 0.9, 0.5)
	shape([Vector2(10, 32), Vector2(30, 31), Vector2(28, 35), Vector2(12, 36)], black)
	line(Vector2(6, 39), Vector2(50, 37), Color("2ee6ff"))
	# Legs, belly and tracksuit top.
	shape([Vector2(16, 31), Vector2(32, 29), Vector2(36, 37), Vector2(30, 38), Vector2(27, 33), Vector2(17, 34)], black)
	shape([Vector2(14, 31), Vector2(15, 20), Vector2(20, 16), Vector2(29, 17), Vector2(33, 23), Vector2(32, 31)], white, 0.9, 0.6)
	shape([Vector2(27, 19), Vector2(33, 21), Vector2(42, 26), Vector2(40, 29), Vector2(30, 25)], white, 0.9, 0.6)
	shape([Vector2(39, 25), Vector2(43, 25), Vector2(43, 29), Vector2(39, 29)], skin)
	line(Vector2(42, 27), Vector2(40, 22), Color("c6b6ff"))
	# Head: cropped hair, full beard, big shades.
	shape(oval(25, 10, 7, 8), skin, 0.8, 0.5)
	shape([Vector2(18, 8), Vector2(20, 2), Vector2(29, 1), Vector2(32, 6), Vector2(26, 4), Vector2(20, 9)], black)
	shape([Vector2(19, 11), Vector2(23, 13), Vector2(33, 12), Vector2(32, 18), Vector2(26, 20), Vector2(21, 17)], black)
	for x in range(26, 34):
		put(x, 8, INK)
		put(x, 9, INK)
	put(27, 8, Color("2ee6ff"))
	put(31, 8, Color("2ee6ff"))
	line(Vector2(19, 8), Vector2(25, 8), INK)
	for x in range(28, 32): put(x, 14, Color("ffc4f0"))
	# The chain.
	line(Vector2(20, 18), Vector2(25, 25), gold)
	line(Vector2(25, 25), Vector2(30, 19), gold)
	for x in range(24, 27):
		for y in range(25, 28): put(x, y, gold)
	outline()
	save("decor/jetski")

func petal() -> void:
	start(7, 7)
	shape([Vector2(1, 3), Vector2(3, 0), Vector2(6, 1), Vector2(5, 5), Vector2(2, 6)], HOT, 0.95, 0.3)
	save("decor/petal")

func box(x: float, y: float, w: float, h: float) -> Array:
	return [Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]

func oval(cx: float, cy: float, rx: float, ry: float) -> Array:
	var pts := []
	for i in 16: pts.append(Vector2(cx, cy) + Vector2.from_angle(i * TAU / 16.0) * Vector2(rx, ry))
	return pts

func pts(list: Array) -> Array:
	var out := []
	for i in range(0, list.size(), 2): out.append(Vector2(list[i], list[i + 1]))
	return out

func big(path: String) -> void:
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(DIR + path + ".png")

const WHITE := [Color.WHITE]
const STONE := [Color("4a4560"), Color("7d7896"), Color("aba6c2"), Color("dedaf0")]
const COIN := [Color("d9931f"), Color("ffc53a"), Color("ffe27a"), Color("fff6c4")]
const FIST_CUFF := [Vector2(11, 3), Vector2(14, 3), Vector2(14, 14), Vector2(11, 14)]
const DARK := [Color("0d0826"), Color("1c1448"), Color("2e2470"), Color("43379a")]
const FUR := [Color("8f6fc4"), Color("c3a3ee"), Color("f1dcff"), Color("ffffff")]
const SKIN := [Color("b8668a"), Color("e39bb0"), Color("ffc8d0"), Color("ffe6ea")]
# Areas that light up in the player's colour: drawn grey on the body and white on the trim map.
const BAND := [Color("8d8aa8"), Color("b9b6d0"), Color("dcdaf0"), Color("ffffff")]

## body: [points, ramp] pairs. A ramp of BAND is a glowing part. face: draws the eyes.
func character(id: String, parts: Array, face: Callable, weapon: Callable, feet: bool) -> void:
	var dir := "classes/" + id
	DirAccess.make_dir_recursive_absolute(DIR + dir)
	start(64, 64)
	flat = true                  # one tone; the shader does the lighting
	for p in parts: shape(p[0], p[1])
	flat = false
	outline()
	big(dir + "/body")
	start(64, 64)
	img.fill(Color.BLACK)
	for p in parts: shape(p[0], WHITE if is_same(p[1], BAND) else [Color.BLACK])
	big(dir + "/trim")
	start(64, 64)
	face.call()
	big(dir + "/face")
	start(32, 16)
	weapon.call()
	outline()
	big(dir + "/weapon")
	scene(id, feet)

func scene(id: String, feet: bool) -> void:
	var d := "res://themes/neon/classes/" + id
	var s := "[gd_scene format=3]\n\n"
	s += "[ext_resource type=\"Script\" path=\"res://content/classes/skin.gd\" id=\"1\"]\n[ext_resource type=\"Shader\" path=\"res://themes/neon/shaders/felt.gdshader\" id=\"2\"]\n"
	var tex := {"3": "res://themes/neon/classes/foot.png", "4": d + "/trim.png", "5": d + "/body.png", "6": d + "/face.png", "7": d + "/weapon.png"}
	# The ninja's headband ends: loose sprites with their own lights.
	var tails := ["a", "b"] if id == "pincushion" else []
	for t in tails:
		tex["art_" + t] = d + "/tail_%s.png" % t
		tex["lit_" + t] = d + "/tail_%s_trim.png" % t
	var lit := FileAccess.file_exists(d + "/weapon_trim.png")      # a weapon with lights of its own
	if lit: tex["8"] = d + "/weapon_trim.png"
	for k in tex: s += "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"%s\"]\n" % [tex[k], k]
	for m in ["a", "b", "c"]:
		s += "\n[sub_resource type=\"ShaderMaterial\" id=\"%s\"]\nshader = ExtResource(\"2\")\n" % m
		if m == "c": s += "shader_parameter/trim_map = ExtResource(\"4\")\n"
	for t in tails: s += "\n[sub_resource type=\"ShaderMaterial\" id=\"tail_%s\"]\nshader = ExtResource(\"2\")\nshader_parameter/trim_map = ExtResource(\"lit_%s\")\n" % [t, t]
	if lit: s += "\n[sub_resource type=\"ShaderMaterial\" id=\"d\"]\nshader = ExtResource(\"2\")\nshader_parameter/trim_map = ExtResource(\"8\")\n"
	s += "\n[node name=\"Skin\" type=\"Node2D\"]\ntexture_filter = 1\nscript = ExtResource(\"1\")\n"
	if feet:
		for f in [["FootL", "a", -15], ["FootR", "b", 15]]:
			s += "\n[node name=\"%s\" type=\"Sprite2D\" parent=\".\"]\nmaterial = SubResource(\"%s\")\nposition = Vector2(%d, 29)\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource(\"3\")\n" % f
	s += "\n[node name=\"Body\" type=\"Sprite2D\" parent=\".\"]\nmaterial = SubResource(\"c\")\nposition = Vector2(0, -3)\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource(\"5\")\n"
	s += "\n[node name=\"Face\" type=\"Sprite2D\" parent=\"Body\"]\ntexture = ExtResource(\"6\")\n"
	for t in tails: s += "\n[node name=\"Tail%s\" type=\"Sprite2D\" parent=\"Body\"]\nshow_behind_parent = true\nmaterial = SubResource(\"tail_%s\")\ntexture = ExtResource(\"art_%s\")\n" % [t.to_upper(), t, t]
	s += "\n[node name=\"Weapon\" type=\"Sprite2D\" parent=\".\"]\n%sposition = Vector2(0, 10)\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource(\"7\")\noffset = Vector2(34, 0)\n" % ("material = SubResource(\"d\")\n" if lit else "")
	FileAccess.open(d + "/skin.tscn", FileAccess.WRITE).store_string(s)

## A loose end that swings from its knot, at (28, 16) on a 32 x 32 sheet.
func tail(id: String, name: String, shape_: PackedVector2Array) -> void:
	var dir := "classes/" + id + "/"
	start(32, 32)
	shape(shape_, BAND)
	outline()
	big(dir + name)
	start(32, 32)
	img.fill(Color.BLACK)
	shape(shape_, WHITE)
	big(dir + name + "_trim")

func star(c: Vector2, r: float, ramp: Array) -> void:
	var p := []
	for i in 8: p.append(c + Vector2.from_angle(i * TAU / 8.0) * (r if i % 2 == 0 else r * 0.34))
	shape(p, ramp, 0.95, 0.5)
	put(int(c.x), int(c.y), INK)

func eyes(x1: int, x2: int, y: int, c: Color, h := 3) -> void:
	for x in [x1, x2]:
		for j in h:
			put(x, y + j, c)
			put(x + 1, y + j, c)

## Shinobi: hooded, with a long headband and shuriken.
func ninja() -> void:
	character("pincushion", [[pts([19, 46, 20, 34, 22, 31, 42, 31, 45, 35, 45, 46]), DARK], [oval(32, 24, 13, 12), [DARK[0]]], [oval(32, 22, 13, 12), DARK],
		[box(24, 20, 20, 8), SKIN], [box(19, 16, 27, 4), BAND], [box(20, 39, 25, 4), BAND], [pts([30, 32, 34, 32, 32, 38]), HOT]],
		func():
			for x in range(28, 33): put(x, 21, INK)
			for x in range(36, 41): put(x, 21, INK)
			eyes(29, 37, 23, INK, 3)
			put(29, 23, Color.WHITE)
			put(37, 23, Color.WHITE),
		func(): star(Vector2(22, 8), 8.0, MARBLE), true)
	# The headband's loose ends are their own sprites, so they can move.
	tail("pincushion", "tail_a", pts([9, 12, 28, 14, 28, 18, 17, 20]))
	tail("pincushion", "tail_b", pts([13, 14, 28, 14, 28, 17, 17, 23]))

## David's fist from behind: wrist, back of the hand, four knuckles, fingers folding away. The thumb just shows on top.
func fist(m := MARBLE) -> void:
	shape(pts([5, 6, 8, 4, 12, 4, 12, 13, 8, 13, 5, 12, 7, 9, 5, 8]), [m[2]])
	shape(pts([14, 5, 17, 3, 24, 3, 24, 15, 17, 15, 14, 13]), [m[2]])
	shape(pts([16, 3, 18, 1, 24, 1, 26, 2, 26, 3]), [m[2]])
	for x in range(18, 25): put(x, 1, m[3])
	line(Vector2(18, 3), Vector2(26, 3), m[1])
	shape(FIST_CUFF, BAND)
	for i in 4:
		var y := 4 + i * 3
		var tip := 28 if i in [1, 2] else 27
		# The finger past the knuckle falls into shade.
		for x in range(24, tip):
			put(x, y, m[2])
			put(x, y + 1, m[1])
		# The knuckle itself catches the light.
		for x in range(21, 24):
			put(x, y, m[3])
			put(x, y + 1, m[3] if x < 23 else m[2])
		put(24, y, m[1])
		# A crease between fingers, and a faint tendon running back to the wrist.
		if i < 3:
			for x in range(22, tip): put(x, y + 2, m[0])
			put(21, y + 2, m[1])
			for x in range(17, 20): put(x, y + 2, m[1])

## David's fist and his shot, a blade of wind, plus the cuff's light map.
func david() -> void:
	var dir := "classes/duffel"
	start(32, 16)
	fist()
	outline()
	big(dir + "/weapon")
	start(32, 16)
	img.fill(Color.BLACK)
	shape(FIST_CUFF, WHITE)
	big(dir + "/weapon_trim")
	scene("duffel", false)
	rock()

func rock() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "fx")
	start(16, 16)
	# A chipped lump of rock: flat faces, each catching the light differently.
	shape(pts([2, 8, 4, 4, 8, 5, 10, 2, 14, 5, 13, 9, 14, 11, 10, 14, 7, 12, 4, 13]), [STONE[1]], 1.0, 0.0)
	shape(pts([2, 8, 4, 4, 8, 5, 7, 9]), [STONE[3]], 1.0, 0.0)
	shape(pts([8, 5, 10, 2, 12, 6, 7, 9]), [STONE[2]], 1.0, 0.0)
	shape(pts([10, 14, 7, 12, 11, 9, 14, 11]), [STONE[0]], 1.0, 0.0)
	big("fx/shot_duffel")

func characters() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "classes")
	start(16, 12)
	flat = true
	shape(pts([2, 3, 10, 3, 14, 7, 14, 10, 2, 10]), DARK, 0.9)
	flat = false
	outline()
	big("classes/foot")
	# Marble: a bust on a plinth, crowned with laurel.
	var marble := [[box(17, 45, 30, 5), MARBLE], [box(19, 43, 26, 3), BAND], [pts([14, 43, 17, 36, 25, 32, 39, 32, 47, 36, 50, 43]), MARBLE],
		[box(27, 27, 11, 8), MARBLE], [oval(32, 23, 11, 12), [MARBLE[1]]], [oval(32, 21, 11, 12), MARBLE]]
	for c in [[23, 14], [27, 11], [32, 10], [37, 11], [41, 14], [43, 19], [21, 19]]: marble.append_array([[oval(c[0], c[1] + 1, 3.6, 3.6), [MARBLE[1]]], [oval(c[0], c[1], 3.4, 3.4), MARBLE]])
	for c in [[20, 17], [22, 13], [26, 9], [38, 9], [42, 13], [44, 17]]: marble.append([oval(c[0], c[1], 2.6, 1.8), BAND])
	character("duffel", marble, func():
		eyes(27, 36, 20, MARBLE[0], 2)
		for x in range(26, 31): put(x, 18, MARBLE[1])
		for x in range(35, 40): put(x, 18, MARBLE[1])
		for y in range(21, 26): put(33, y, MARBLE[1])
		for x in range(30, 36): put(x, 28, MARBLE[0]),
		fist, false)
	david()
	ninja()
	dolphin()
	# Kitsune: a fox spirit with a big tail.
	character("cosy", [[pts([23, 44, 10, 44, 5, 34, 7, 24, 12, 20, 13, 30, 18, 36, 25, 38]), [FUR[1]]], [pts([7, 24, 12, 20, 13, 29, 9, 30]), BAND],
		[pts([21, 46, 21, 36, 26, 31, 40, 31, 45, 36, 45, 46]), FUR],
		[pts([20, 18, 20, 5, 29, 12]), FUR], [pts([46, 18, 46, 5, 37, 12]), FUR], [pts([22, 15, 22, 9, 26, 13]), BAND], [pts([44, 15, 44, 9, 40, 13]), BAND],
		[pts([19, 18, 27, 13, 39, 13, 47, 18, 46, 28, 36, 35, 30, 35, 20, 28]), [FUR[1]]], [pts([19, 16, 27, 11, 39, 11, 47, 16, 46, 26, 36, 33, 30, 33, 20, 26]), FUR], [box(24, 34, 18, 4), BAND], [oval(33, 40, 2.6, 2.6), HOT]],
		func():
			for i in 5:
				put(25 + i, 20 + i / 2, INK)
				put(25 + i, 21 + i / 2, INK)
				put(41 - i, 20 + i / 2, INK)
				put(41 - i, 21 + i / 2, INK)
			for x in [23, 24, 42, 43]: put(x, 25, HOT[2])
			eyes(32, 32, 28, INK, 2),
		func():
			shape(pts([8, 8, 26, 0, 31, 8, 26, 16]), HOT, 0.95, 0.4)
			for e in [Vector2(27, 1), Vector2(31, 8), Vector2(27, 14)]: line(Vector2(8, 8), e, HOT[0])
			shape(box(4, 6, 5, 4), MARBLE), true)

## Taunt faces, one per character: heavy lids, a cocked brow and a toothy smirk. Saved as grin.png beside face.png.
func grins() -> void:
	var save_as := func(id: String, name: String, draw: Callable) -> void:
		start(64, 64)
		draw.call()
		big("classes/%s/%s" % [id, name])
	# David: one eyebrow up, very pleased with himself.
	save_as.call("duffel", "grin", func():
		lid(27, 20, MARBLE[0])
		lid(36, 20, MARBLE[0])
		line(Vector2(25, 18), Vector2(30, 19), MARBLE[1])
		line(Vector2(35, 17), Vector2(37, 15), MARBLE[0])
		line(Vector2(37, 15), Vector2(40, 16), MARBLE[0])
		for y in range(22, 25): put(33, y, MARBLE[1])
		smirk(25, 39, 29, 2, MARBLE[0]))
	# Shinobi: eyes squeezed shut with glee.
	save_as.call("pincushion", "grin", func():
		for x in [28, 36]:
			for p in [[0, 22], [1, 21], [2, 21], [3, 21], [4, 22]]: put(x + p[0], p[1], INK)
		smirk(27, 41, 26, 1, INK))
	# Kitsune: a wink and a tongue out.
	save_as.call("cosy", "grin", func():
		line(Vector2(24, 20), Vector2(28, 22), INK)
		line(Vector2(28, 22), Vector2(24, 24), INK)
		lid(38, 20, INK)
		line(Vector2(37, 18), Vector2(41, 16), INK)
		for x in [22, 23, 43, 44]: put(x, 25, HOT[2])
		eyes(32, 32, 24, INK, 1)
		smirk(25, 41, 28, 1, INK)
		for y in range(30, 33):
			for x in range(34, 37): put(x, y, HOT[2] if x < 36 else HOT[1]))
	# Dolphin: the smirk runs right along the snout, in all three views.
	save_as.call("mitten", "grin", func():
		lid(37, 20, INK)
		line(Vector2(36, 17), Vector2(40, 16), INK)
		smirk(40, 53, 28, 1, INK))
	save_as.call("mitten", "grin_34", func():
		lid(29, 20, INK)
		lid(41, 20, INK)
		line(Vector2(40, 17), Vector2(44, 16), INK)
		smirk(35, 51, 30, 1, INK))
	save_as.call("mitten", "grin_front", func():
		lid(23, 20, INK)
		lid(39, 20, INK)
		line(Vector2(38, 17), Vector2(42, 16), INK)
		smirk(24, 40, 30, 1, INK))

## A half-closed eye.
func lid(x: int, y: int, c: Color) -> void:
	for i in 4: put(x - 1 + i, y, c)
	for i in 2:
		put(x + i, y + 1, c)
		put(x + i, y + 2, c)

## A curved mouth full of teeth. y is the top of the teeth in the middle; the corners curl up.
func smirk(x1: int, x2: int, y: int, teeth: int, ink: Color) -> void:
	for x in range(x1, x2 + 1):
		var u := (x - x1) / float(x2 - x1) * 2.0 - 1.0
		var top := y - roundi(u * u * 3.0)
		put(x, top - 1, ink)
		for j in teeth: put(x, top + j, ink if x in [x1, x2] else Color.WHITE)
		if teeth > 1 and (x - x1) % 3 == 0: put(x, top + teeth - 1, ink)
		put(x, top + teeth, ink)

func shots() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "fx")
	start(16, 16)
	star(Vector2(8, 8), 7.5, MARBLE)
	big("fx/shot_pincushion")
	start(16, 16)
	# A bubble: a bright skin round a clear middle, two glints.
	shape(oval(8, 8, 6, 6), [Color("9df4ff")], 1.0, 0.0)
	shape(oval(8, 8, 5, 5), [Color(0.18, 0.55, 0.85, 0.55)], 1.0, 0.0)
	for p in [[5, 5], [6, 5], [5, 6], [6, 4], [10, 10]]: put(p[0], p[1], Color.WHITE)
	for p in [[10, 11], [11, 10], [9, 11]]: put(p[0], p[1], Color("ff9be8"))
	big("fx/shot_mitten")
	start(16, 16)
	# An old gold coin with a square hole.
	shape(oval(8, 8, 6, 6), [Color("b8741a")], 1.0, 0.0)
	shape(oval(8, 8, 5, 5), COIN, 1.0, 0.6)
	shape(pts([6, 6, 10, 6, 10, 10, 6, 10]), [Color("b8741a")], 1.0, 0.0)
	shape(pts([7, 7, 9, 7, 9, 9, 7, 9]), [INK], 1.0, 0.0)
	for p in [[5, 4], [4, 5], [4, 6]]: put(p[0], p[1], Color.WHITE)
	big("fx/shot_cosy")

func hills_layer() -> void:
	start(256, 128)
	var wall := Color("17083d")
	for x in 256:
		var top := 108 + int(sin(x / 256.0 * TAU * 2.0) * 6.0 + sin(x / 256.0 * TAU * 5.0) * 2.0)
		for y in range(top, 128): put(x, y, wall)
		put(x, top, Color("3d1f86"))
	img.resize(1024, 512, Image.INTERPOLATE_NEAREST)
	save("arenas/backdrop_near")

## Renders text with a system font and stamps it in as hard pixels. Needs a window, not --headless.
func stamp(text: String, x: int, y: int, size_: int, c: Color) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(size_ + 4, (size_ + 1) * text.length() + 4)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft JhengHei", "Microsoft YaHei", "SimSun", "sans-serif"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.font_weight = 700
	for i in text.length():
		var l := Label.new()
		l.text = text[i]
		l.position = Vector2(2, i * (size_ + 1))
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", size_)
		view.add_child(l)
	root.add_child(view)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var got := view.get_texture().get_image()
	var lit := 0
	for j in got.get_height():
		for i in got.get_width():
			if got.get_pixel(i, j).a > 0.4:
				put(x + i, y + j, c)
				lit += 1
	if lit == 0: push_error("Sign text did not render: " + text)
	view.queue_free()

func windows(x: int, y: int, w: int, h: int, dx: int, dy: int, share: float) -> void:
	for i in range(x, x + w - 1, dx):
		for j in range(y, y + h - 1, dy):
			if randf() > share: continue
			var c: Color = [Color("ff71ce"), Color("2ee6ff"), Color("b967ff"), Color("ffc4f0")][randi() % 4]
			put(i, j, c)
			put(i + 1, j, c.darkened(0.25))

func block(x: int, top: int, w: int, wall: Color, rim: Color) -> void:
	for i in w:
		for j in range(top, 128): put(x + i, j, wall)
		put(x + i, top, rim)

# --- Skylines ----------------------------------------------------------------
# One 256 x 128 strip a city, all in the same inks, so each map's colouring suits any of them.
const WALL := Color("24104f")
const RIM := Color("7a4fd0")
const DEEP := Color("12063a")
const PALE := Color("d6fbff")
const CYAN := Color("2ee6ff")
const PINK := Color("ff4fd8")
const ROSE := Color("ff9be8")
const VIOLET := Color("b967ff")

func hills(base: int, a: float, b: float, c := Color("3a1d6e")) -> void:
	for x in 256:
		var top := base + int(sin(x / 256.0 * TAU * 2.0 + a) * b + sin(x / 256.0 * TAU * 5.0 + a * 3.0) * b * 0.4)
		for y in range(top, 128): put(x, y, c)
		put(x, top, c.lightened(0.18))

## Ordinary buildings filling the gaps along the bottom.
func low_rise(least: int, most: int, lit := 0.18) -> void:
	var x := 0
	while x < 256:
		var w := mini(randi_range(7, 14), 256 - x)
		var top := 108 - randi_range(least, most)
		block(x, top, w, Color("1d0c45"), Color("4b2a86"))
		windows(x + 2, top + 3, w - 2, 104 - top, 4, 4, lit)
		x += w

func poly(list: Array, c: Color) -> void: shape(pts(list), [c])

func path(list: Array, c: Color) -> void:
	for i in range(0, list.size() - 2, 2): line(Vector2(list[i], list[i + 1]), Vector2(list[i + 2], list[i + 3]), c)

## A filled shape with a lit edge along its top.
func form(list: Array, wall: Color, rim: Color) -> void:
	poly(list, wall)
	path(list, rim)

func ring(c: Vector2, r: float, col: Color) -> void:
	for i in 64: line(c + Vector2.from_angle(i * TAU / 64.0) * r, c + Vector2.from_angle((i + 1) * TAU / 64.0) * r, col)

func dot(x: int, y: int, c: Color) -> void:
	for i in 2:
		for j in 2: put(x + i, y + j, c)

## A block that stops, for decks and chimneys that sit on top of something.
func slab(x: int, y: int, w: int, h: int, wall: Color, rim: Color) -> void:
	for i in w:
		for j in h: put(x + i, y + j, wall)
		put(x + i, y, rim)

## The waterfront: lamps along the front, then solid ground for the rest of the strip.
func shore(name: String) -> void:
	for i in 256:
		for y in range(108, 128): put(i, y, WALL)
	for i in range(3, 256, 11): put(i, 106, Color("ffd97a"))
	img.resize(1024, 512, Image.INTERPOLATE_NEAREST)
	save("arenas/" + name)

func cities() -> void:
	await hongkong()
	london()
	paris()
	shanghai()
	new_york()
	await tokyo()

## Tsim Sha Tsui from the Island: west is on the left, Lion Rock behind.
func hongkong() -> void:
	seed(1961)
	start(256, 128)
	hills(80, 0.6, 5.0)
	form([118, 100, 140, 76, 156, 64, 163, 48, 169, 47, 172, 56, 178, 53, 184, 62, 196, 72, 222, 100], Color("3a1d6e"), Color("8a5fc8"))
	low_rise(8, 22)
	# ICC, and the slabs of Union Square beside it.
	block(12, 30, 16, WALL, RIM)
	form([12, 31, 15, 23, 25, 23, 28, 31], WALL, CYAN)
	for y in range(34, 106, 5): path([14, y, 25, y], Color("3f2a86"))
	for t in [[30, 52, 8], [40, 56, 8], [50, 50, 7]]:
		block(t[0], t[1], t[2], DEEP, VIOLET)
		windows(t[0] + 2, t[1] + 3, t[2] - 2, 100 - t[1], 3, 4, 0.3)
	# Chungking Mansions, crammed in behind the front row.
	for k in 4:
		var bx := 58 + k * 9
		var top: int = [62, 57, 60, 55][k]
		block(bx, top, 8, DEEP, ROSE)
		for i in [bx + 1, bx + 5]:
			for j in range(top + 3, 98, 4): dot(i, j, [Color("2b1a66"), Color("2b1a66"), PINK, CYAN, Color("ffc4f0")][randi() % 5])
	# The old railway Clock Tower: red brick, white stone, a green cap.
	block(96, 68, 8, Color("7a2a62"), PALE)
	form([96, 68, 97, 63, 100, 59, 103, 63, 104, 68], Color("2f7a86"), CYAN)
	path([100, 59, 100, 52], PALE)
	for o in [[0, 0], [1, 0], [0, 1], [1, 1], [-1, 0], [2, 0], [-1, 1], [2, 1], [0, -1], [1, -1], [0, 2], [1, 2]]: put(99 + o[0], 74 + o[1], Color("fff2c0"))
	put(100, 74, DEEP)
	for y in [82, 90, 98]: path([96, y, 103, y], PALE)
	# The Cultural Centre's two sweeping roofs.
	form([106, 108, 106, 80, 110, 88, 117, 95, 126, 98, 134, 95, 141, 88, 146, 76, 146, 108], Color("5a2f8c"), Color("ffc4f0"))
	for x in range(110, 144, 4): path([x, 100, x, 106], Color("ffd97a"))
	# The Space Museum's egg.
	var egg := []
	for i in 13: egg.append_array([161 + cos(PI + i * PI / 12.0) * 13.0, 108 + sin(PI + i * PI / 12.0) * 15.0])
	form(egg, Color("8a74d6"), PALE)
	for x in [155, 161, 167]: path([x, 96, x, 106], Color("4b3a8c"))
	# The Peninsula: the low old wings and the tower behind.
	block(184, 60, 14, WALL, ROSE)
	windows(186, 63, 12, 20, 3, 4, 0.55)
	block(176, 82, 9, DEEP, ROSE)
	block(197, 82, 9, DEEP, ROSE)
	block(183, 86, 16, Color("2a0f5c"), ROSE)
	for i in range(178, 205, 4):
		for j in [87, 93, 99]: dot(i, j, Color("ffd97a"))
	# Victoria Dockside, then Hung Hom trailing off east.
	block(211, 42, 11, DEEP, CYAN)
	form([211, 43, 214, 37, 219, 37, 222, 43], DEEP, CYAN)
	for y in range(46, 104, 4): path([213, y, 219, y], Color("2f5fd0"))
	block(224, 60, 9, WALL, RIM)
	windows(226, 63, 8, 40, 3, 5, 0.3)
	for t in [[236, 74, 7], [245, 70, 7]]:
		block(t[0], t[1], t[2], DEEP, VIOLET)
		windows(t[0] + 2, t[1] + 3, t[2] - 2, 100 - t[1], 3, 4, 0.3)
	slab(70, 59, 13, 26, Color("0a0420"), PINK)
	await stamp("重慶", 70, 60, 10, Color("fff2ff"))
	shore("backdrop_far")

func london() -> void:
	seed(1666)
	start(256, 128)
	hills(90, 2.0, 4.0)
	low_rise(8, 20)
	# St Paul's: colonnade, drum, dome and lantern.
	block(22, 86, 42, WALL, ROSE)
	block(31, 70, 24, DEEP, ROSE)
	for x in range(34, 54, 4): path([x, 73, x, 84], RIM)
	form([31, 70, 33, 60, 38, 53, 43, 51, 48, 53, 53, 60, 55, 70], Color("5a2f8c"), PALE)
	slab(40, 44, 6, 7, WALL, PALE)
	path([43, 44, 43, 34], PALE)
	path([40, 37, 46, 37], PALE)
	# The Gherkin.
	form([74, 108, 72, 84, 75, 68, 81, 56, 87, 68, 90, 84, 88, 108], DEEP, CYAN)
	for y in [68, 78, 88, 98]:
		path([74, y, 88, y + 10], Color("2f5fd0"))
		path([88, y, 74, y + 10], Color("2f5fd0"))
	# The Shard.
	form([100, 108, 112, 18, 124, 108], WALL, PALE)
	path([112, 18, 110, 108], RIM)
	path([112, 18, 117, 108], RIM)
	path([114, 24, 116, 14], PALE)
	# Tower Bridge.
	for x in [138, 172]:
		block(x, 60, 12, Color("3a1d6e"), PALE)
		form([x, 60, x + 6, 46, x + 11, 60], WALL, CYAN)
		for px_ in [x, x + 11]: path([px_, 60, px_, 50], PALE)
		for y in [66, 76, 86]:
			dot(x + 3, y, Color("ffd97a"))
			dot(x + 7, y, Color("ffd97a"))
	path([150, 66, 172, 66], CYAN)
	path([150, 70, 172, 70], CYAN)
	path([126, 96, 196, 96], PINK)
	path([126, 97, 196, 97], PINK)
	path([126, 95, 132, 86, 138, 62], ROSE)
	path([183, 62, 190, 86, 196, 95], ROSE)
	# The Eye.
	var hub_ := Vector2(206, 72)
	for i in 12: line(hub_, hub_ + Vector2.from_angle(i * TAU / 12.0) * 29.0, RIM)
	ring(hub_, 29.0, PALE)
	for i in 16:
		var at := hub_ + Vector2.from_angle(i * TAU / 16.0) * 31.0
		dot(int(at.x) - 1, int(at.y) - 1, CYAN)
	path([196, 108, 206, 72, 216, 108], PALE)
	# Parliament and the Elizabeth Tower.
	block(222, 88, 34, WALL, ROSE)
	for x in range(224, 256, 4): path([x, 82, x, 88], ROSE)
	for x in range(225, 254, 5): dot(x, 93, Color("ffd97a"))
	block(236, 50, 10, DEEP, ROSE)
	block(235, 56, 12, WALL, ROSE)
	for o in range(-3, 4):
		for p in range(-3, 4):
			if o * o + p * p <= 10: put(241 + o, 63 + p, Color("fff2c0"))
	path([241, 63, 241, 61], DEEP)
	path([241, 63, 243, 63], DEEP)
	form([236, 50, 241, 36, 245, 50], WALL, CYAN)
	path([241, 36, 241, 30], PALE)
	shore("city_london")

func paris() -> void:
	seed(1889)
	start(256, 128)
	hills(92, 4.0, 3.0)
	# Montmartre and the white domes of Sacré-Cœur.
	form([178, 108, 196, 80, 210, 72, 236, 72, 256, 86, 256, 108], Color("3a1d6e"), Color("8a5fc8"))
	block(208, 62, 30, Color("8a74d6"), PALE)
	for d in [[212, 58, 5.0], [234, 58, 5.0], [223, 48, 9.0]]:
		var dome := [d[0] - d[2], 62]
		for i in 9: dome.append_array([d[0] - cos(i * PI / 8.0) * d[2], d[1] - sin(i * PI / 8.0) * d[2] * 1.25])
		dome.append_array([d[0] + d[2], 62])
		form(dome, Color("c6b6ff"), PALE)
		path([d[0], d[1] - d[2] * 1.3, d[0], d[1] - d[2] * 2.0], PALE)
	for x in range(211, 236, 5): dot(x, 66, Color("4b3a8c"))
	# Zinc mansard roofs and chimneys.
	var x := 0
	while x < 190:
		var w := randi_range(14, 22)
		var top := 108 - randi_range(10, 18)
		block(x, top, w, Color("1d0c45"), ROSE.darkened(0.45))
		form([x, top, x + 3, top - 6, x + w - 3, top - 6, x + w - 1, top], Color("2f2a6e"), RIM)
		for c in [x + 4, x + w - 6]: slab(c, top - 10, 2, 4, DEEP, ROSE)
		windows(x + 2, top + 3, w - 2, 104 - top, 4, 5, 0.3)
		x += w
	# Montparnasse.
	block(8, 46, 13, DEEP, VIOLET)
	windows(10, 50, 11, 50, 3, 4, 0.3)
	# Arc de Triomphe.
	block(42, 68, 34, Color("5a2f8c"), Color("ffc4f0"))
	for y in [73, 80]: path([42, y, 75, y], Color("ffc4f0"))
	var arch := [51, 108, 51, 93]
	for i in 9: arch.append_array([59 - cos(i * PI / 8.0) * 8.0, 93 - sin(i * PI / 8.0) * 9.0])
	arch.append_array([67, 108])
	form(arch, Color("12063a"), Color("ffd97a"))
	# The Eiffel Tower: a solid tapering body with curved legs, three decks and the great arch.
	var side := [[96, 108], [106, 98], [113, 88], [118, 76], [122, 62], [125, 46], [126, 32], [127, 16]]
	var body := []
	for p in side: body.append_array(p)
	for i in range(side.size() - 1, -1, -1): body.append_array([256 - side[i][0], side[i][1]])
	poly(body, Color("3a1d6e"))
	# Cross bracing, then both edges lit.
	for y in range(34, 74, 8):
		var half := 2 + (y - 16) / 7
		path([128 - half, y, 128 + half, y + 8], Color("7a4fd0"))
		path([128 + half, y, 128 - half, y + 8], Color("7a4fd0"))
	for flip in [false, true]:
		var edge := []
		for p in side: edge.append_array([256 - p[0] if flip else p[0], p[1]])
		path(edge, ROSE)
	# Under the first deck the legs stand apart: clear the arch right through to the sky.
	for i in range(108, 149):
		var rise := int(sqrt(maxf(0.0, 1.0 - pow((i - 128) / 20.0, 2.0))) * 17.0)
		for y in range(108 - rise, 108): put(i, y, Color(0, 0, 0, 0))
		if rise > 0: put(i, 107 - rise, ROSE)
	slab(110, 86, 37, 4, Color("5a2f8c"), PALE)
	slab(117, 68, 23, 3, Color("5a2f8c"), PALE)
	slab(124, 30, 9, 3, Color("5a2f8c"), PALE)
	for i in range(113, 145, 5): put(i, 88, Color("ffd97a"))
	for i in range(120, 138, 4): put(i, 69, Color("ffd97a"))
	# The lantern and mast.
	slab(125, 13, 7, 3, Color("5a2f8c"), PALE)
	path([128, 13, 128, 3], PALE)
	dot(127, 10, Color("ffd97a"))
	# Notre-Dame: two square towers and the rose window.
	block(166, 84, 30, WALL, PALE)
	for t in [166, 186]:
		block(t, 66, 10, WALL, PALE)
		for o in [2, 6]: path([t + o, 70, t + o, 80], DEEP)
	ring(Vector2(181, 94), 5.0, Color("ffd97a"))
	path([181, 89, 181, 99], PINK)
	path([176, 94, 186, 94], PINK)
	shore("city_paris")

func shanghai() -> void:
	seed(2015)
	start(256, 128)
	hills(98, 1.0, 2.0)
	low_rise(8, 24, 0.25)
	# The Bund's stone fronts and the Customs House clock.
	for b in [[0, 90, 22], [22, 86, 18], [204, 88, 20], [236, 90, 20]]:
		block(b[0], b[1], b[2], Color("3a1d6e"), Color("ffc4f0"))
		for i in range(b[0] + 2, b[0] + b[2] - 1, 4): path([i, b[1] + 4, i, 105], Color("ffd97a"))
	block(224, 72, 12, Color("5a2f8c"), PALE)
	form([224, 72, 230, 62, 235, 72], WALL, CYAN)
	ring(Vector2(230, 79), 3.0, Color("fff2c0"))
	path([230, 62, 230, 54], PALE)
	# The Oriental Pearl.
	path([48, 108, 62, 84], PALE)
	path([76, 108, 62, 84], PALE)
	block(60, 44, 2, ROSE, ROSE)
	block(64, 44, 2, ROSE, ROSE)
	block(62, 24, 2, PALE, PALE)
	for o in [[63, 76, 12.0], [63, 45, 8.0], [63, 24, 3.5]]:
		var c := Vector2(o[0], o[1])
		shape(oval(c.x, c.y, o[2], o[2]), HOT, 0.95, 0.6)
		ring(c, o[2], ROSE)
		path([c.x - o[2], c.y, c.x + o[2], c.y], PALE)
	path([63, 20, 63, 8], PALE)
	# Jin Mao: tiers tightening into a spire.
	var y := 108
	var w := 18
	for h in [16, 14, 12, 10, 8, 7, 6, 5]:
		y -= h
		block(118 - w / 2, y, w, DEEP, Color("ffd97a"))
		for i in range(118 - w / 2 + 2, 118 + w / 2 - 1, 3): path([i, y + 2, i, y + h - 1], Color("3f2a86"))
		w -= 2
	path([118, y, 118, y - 12], Color("ffd97a"))
	# The Financial Centre, with its bottle-opener window.
	form([138, 108, 141, 40, 144, 24, 156, 24, 158, 40, 160, 108], WALL, CYAN)
	poly([145, 29, 155, 29, 153, 39, 147, 39], Color("6a3fb0"))
	path([145, 29, 155, 29, 153, 39, 147, 39, 145, 29], CYAN)
	for i in range(46, 104, 5): path([142, i, 156, i], Color("3f2a86"))
	# Shanghai Tower, twisting as it rises.
	form([170, 108, 172, 62, 175, 30, 180, 12, 186, 14, 188, 40, 190, 74, 192, 108], DEEP, PALE)
	path([186, 14, 178, 34, 175, 58, 178, 84, 186, 108], PINK)
	for i in range(34, 104, 6): path([176, i, 186, i], Color("2f5fd0"))
	shore("city_shanghai")

func new_york() -> void:
	seed(1931)
	start(256, 128)
	hills(100, 3.0, 2.0)
	low_rise(10, 30)
	# Water tanks on the roofs.
	for x in [88, 126, 160, 204]:
		block(x, 78, 7, Color("5a2f8c"), ROSE)
		form([x, 78, x + 3, 74, x + 6, 78], Color("5a2f8c"), ROSE)
		path([x + 1, 86, x + 1, 108], RIM)
		path([x + 5, 86, x + 5, 108], RIM)
	# Brooklyn Bridge: stone towers with pointed arches.
	for x in [14, 66]:
		block(x, 56, 16, Color("5a2f8c"), Color("ffc4f0"))
		for a in [x + 3, x + 9]: form([a, 96, a, 68, a + 2, 63, a + 4, 68, a + 4, 96], Color("1d0c45"), Color("ffc4f0"))
	path([0, 82, 14, 56, 30, 58, 40, 80, 48, 86, 56, 80, 66, 58, 82, 56, 98, 90], PALE)
	for x in range(34, 66, 5): path([x, 82, x, 96], RIM)
	path([0, 96, 100, 96], PINK)
	path([0, 97, 100, 97], PINK)
	# Empire State.
	for t in [[94, 76, 24], [98, 46, 16], [101, 36, 10], [103, 28, 6]]:
		block(t[0], t[1], t[2], WALL, PALE)
		for i in range(t[0] + 2, t[0] + t[2] - 1, 3): path([i, t[1] + 2, i, 104], Color("4b3a8c"))
	path([106, 28, 106, 10], PALE)
	windows(96, 80, 22, 24, 4, 5, 0.35)
	# Chrysler, with its sunburst crown.
	block(134, 56, 14, DEEP, ROSE)
	for i in 4:
		var w := 7.0 - i * 1.6
		var at := 56.0 - i * 7.0
		form([141 - w, at, 141 - w * 0.7, at - 6, 141, at - 9, 141 + w * 0.7, at - 6, 141 + w, at], DEEP, PALE)
		dot(140, int(at) - 5, Color("ffd97a"))
	path([141, 28, 141, 12], PALE)
	windows(136, 60, 12, 44, 3, 4, 0.3)
	# One World Trade.
	form([172, 108, 176, 26, 190, 26, 194, 108], WALL, CYAN)
	path([176, 26, 183, 108, 190, 26], Color("2f5fd0"))
	path([183, 26, 172, 108], Color("4b3a8c"))
	path([183, 26, 194, 108], Color("4b3a8c"))
	path([183, 26, 183, 8], PALE)
	# Liberty.
	block(222, 92, 24, Color("3a1d6e"), PALE)
	block(227, 80, 14, Color("5a2f8c"), PALE)
	form([229, 80, 231, 62, 234, 56, 238, 62, 240, 80], Color("2f7a86"), CYAN)
	shape(oval(234, 53, 3, 3), [Color("2f7a86")])
	for a in [-2.5, -2.0, -1.57, -1.14, -0.64]: line(Vector2(234, 52) + Vector2.from_angle(a) * 4.0, Vector2(234, 52) + Vector2.from_angle(a) * 7.0, CYAN)
	path([237, 61, 243, 50, 243, 42], CYAN)
	shape(oval(243, 39, 2.5, 3.5), [Color("ffd97a")])
	shore("city_new_york")

func tokyo() -> void:
	seed(1958)
	start(256, 128)
	# Fuji, snow-capped, far off.
	form([120, 108, 170, 54, 182, 44, 196, 44, 208, 54, 256, 100, 256, 108], Color("3a1d6e"), Color("8a5fc8"))
	form([170, 54, 182, 44, 196, 44, 208, 54, 202, 52, 197, 60, 190, 53, 184, 61, 178, 52], Color("c6b6ff"), PALE)
	low_rise(8, 24, 0.3)
	# A five-storey pagoda.
	for i in 5:
		var y := 96 - i * 11
		var w := 14 - i * 2
		slab(30 - w / 2, y, w, 11, Color("5a2f8c"), ROSE)
		form([30 - w, y + 1, 30 - w / 2, y - 4, 30 + w / 2, y - 4, 30 + w, y + 1], DEEP, PINK)
	path([30, 48, 30, 32], Color("ffd97a"))
	# Tokyo Tower.
	var warm := Color("ff7a5c")
	path([50, 108, 62, 80, 67, 52, 69, 24], warm)
	path([90, 108, 78, 80, 73, 52, 71, 24], warm)
	for y in range(30, 106, 6):
		var half := 2.0 + maxf(0.0, y - 52.0) * 0.18 + maxf(0.0, y - 80.0) * 0.22 + (y - 30.0) * 0.05
		path([70 - half, y, 70 + half, y], PALE if (y / 6) % 2 == 0 else warm)
	slab(61, 76, 19, 5, warm, PALE)
	slab(66, 50, 9, 4, warm, PALE)
	path([70, 24, 70, 10], PALE)
	# Skytree.
	path([102, 108, 111, 40, 112, 6], PALE)
	path([124, 108, 115, 40, 114, 6], PALE)
	for y in range(46, 106, 8): path([106, y, 120, y + 8], Color("4b3a8c"))
	slab(106, 40, 15, 7, DEEP, CYAN)
	slab(108, 24, 11, 5, DEEP, CYAN)
	for x in range(108, 119, 3): put(x, 43, CYAN)
	path([113, 108, 113, 6], RIM)
	# The cocoon tower in Shinjuku.
	form([140, 108, 137, 80, 140, 58, 148, 46, 156, 58, 159, 80, 156, 108], DEEP, PALE)
	for y in [56, 70, 84]:
		path([140, y, 156, y + 24], RIM)
		path([156, y, 140, y + 24], RIM)
	# Crowded signs.
	for s in [[198, 58, "東京", PINK], [214, 70, "酒場", CYAN], [232, 52, "電気", VIOLET]]:
		block(s[0] - 2, s[1] - 3, 15, DEEP, s[3])
		block(s[0], s[1], 11, Color("0a0420"), s[3])
		path([s[0], s[1] + 25, s[0] + 10, s[1] + 25], s[3])
		await stamp(s[2], s[0], s[1] + 1, 10, s[3])
	shore("city_tokyo")

## Upright and bouncy, facing right.
func dolphin() -> void:
	character("mitten", [[pts([20, 40, 10, 44, 8, 52, 17, 48, 22, 53, 26, 45]), SEA],
		[pts([22, 47, 17, 38, 17, 26, 21, 16, 29, 11, 39, 12, 45, 18, 46, 22, 56, 25, 55, 29, 45, 30, 44, 38, 38, 46, 30, 49]), SEA],
		[pts([19, 24, 9, 18, 17, 33]), SEA], [pts([30, 47, 38, 42, 43, 31, 48, 29, 54, 28, 44, 26, 35, 30, 30, 38]), FUR],
		[pts([19, 33, 44, 34, 42, 38, 20, 37]), BAND], [pts([30, 40, 35, 40, 31, 50]), SEA]],
		func():
			eyes(37, 37, 19, INK, 4)
			put(37, 19, Color.WHITE)
			for x in range(46, 54): put(x, 28, SEA[0])
			eyes(42, 42, 25, Color("ff9be8"), 1),
		func():
			shape(oval(14, 8, 9, 6), HOT, 0.95, 0.5)
			for a in [-0.5, 0.0, 0.5]: line(Vector2(8, 8), Vector2(8, 8) + Vector2.from_angle(a) * 14.0, HOT[0])
			shape(box(22, 6, 7, 4), SEA), false)

## The dolphin turning to face you: a three-quarter view and a head-on view.
## The side view above is the third; FighterSkin picks between them by where you aim.
func dolphin_turn() -> void:
	# Three-quarters, facing right: the nose comes forward and the tail tucks behind.
	pose("mitten", "34", [[pts([22, 40, 12, 45, 11, 53, 19, 49, 25, 53, 28, 45]), SEA],
		[pts([23, 47, 18, 38, 18, 24, 23, 15, 30, 11, 40, 12, 46, 19, 47, 28, 45, 38, 39, 46, 31, 49]), SEA],
		[pts([21, 23, 13, 17, 18, 31]), SEA], [pts([27, 47, 24, 38, 29, 31, 38, 29, 45, 31, 43, 39, 38, 46, 32, 48]), FUR],
		[pts([39, 24, 45, 24, 54, 29, 53, 33, 45, 32, 39, 29]), SEA],
		[pts([19, 34, 45, 34, 43, 38, 20, 38]), BAND], [pts([41, 39, 46, 39, 49, 47]), SEA]],
		func():
			eyes(30, 42, 19, INK, 4)
			put(30, 19, Color.WHITE)
			put(42, 19, Color.WHITE)
			line(Vector2(41, 28), Vector2(52, 31), SEA[0])
			eyes(27, 27, 26, Color("ff9be8"), 1))
	# Head-on: round, a flipper each side and the snout pointing at you.
	pose("mitten", "front", [[pts([25, 45, 14, 53, 27, 52, 32, 49, 37, 52, 50, 53, 39, 45]), SEA],
		[pts([30, 12, 32, 4, 35, 12]), SEA],
		[pts([22, 47, 18, 38, 18, 23, 23, 15, 29, 11, 35, 11, 41, 15, 46, 23, 46, 38, 42, 47, 35, 50, 29, 50]), SEA],
		[pts([19, 33, 9, 43, 20, 42]), SEA], [pts([45, 33, 55, 43, 44, 42]), SEA],
		[pts([25, 47, 23, 38, 26, 30, 38, 30, 41, 38, 39, 47, 32, 49]), FUR],
		[oval(32, 28, 6.5, 5), SEA],
		[pts([19, 35, 45, 35, 44, 39, 20, 39]), BAND]],
		func():
			eyes(23, 39, 19, INK, 4)
			put(23, 19, Color.WHITE)
			put(39, 19, Color.WHITE)
			line(Vector2(27, 30), Vector2(37, 30), SEA[0])
			eyes(21, 41, 25, Color("ff9be8"), 1))

## An extra view of a character: body, lights and face only.
func pose(id: String, suffix: String, parts: Array, face: Callable) -> void:
	var dir := "classes/" + id + "/"
	start(64, 64)
	flat = id == "mitten"
	for p in parts: shape(p[0], p[1])
	flat = false
	outline()
	big(dir + "body_" + suffix)
	start(64, 64)
	img.fill(Color.BLACK)
	for p in parts: shape(p[0], WHITE if is_same(p[1], BAND) else [Color.BLACK])
	big(dir + "trim_" + suffix)
	start(64, 64)
	face.call()
	big(dir + "face_" + suffix)

## A whale's back and head breaking the surface, facing right, tail fluke up behind.
func whale() -> void:
	start(72, 28)
	shape([Vector2(14, 27), Vector2(20, 17), Vector2(30, 11), Vector2(46, 9), Vector2(60, 12), Vector2(68, 18), Vector2(70, 27)], SEA, 0.75, 0.5)
	shape([Vector2(48, 27), Vector2(52, 22), Vector2(69, 20), Vector2(70, 27)], MARBLE, 0.95, 0.4)
	shape([Vector2(9, 27), Vector2(10, 16), Vector2(2, 9), Vector2(4, 6), Vector2(12, 11), Vector2(18, 5), Vector2(21, 7), Vector2(15, 15), Vector2(15, 27)], SEA, 0.6, 0.4)
	put(61, 18, INK)
	put(62, 18, INK)
	put(61, 17, Color.WHITE)
	line(Vector2(52, 23), Vector2(68, 22), SEA[0])
	line(Vector2(36, 11), Vector2(44, 10), SEA[3])
	outline()
	save("decor/whale")
