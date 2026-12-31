class_name Angel extends Node2D
## The marble angel at the Mirror Pool: head bowed, one wing folded behind her, pouring from the vase in her arms.
## She faces right. The origin is the ground under her rock, and she never moves, so she is drawn once.
const MOUTH := Vector2(71, -183)      # where the water leaves the vase, before scaling

func _init() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST

## A smooth line through the points; closed joins the ends.
func _smooth(p: Array, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	for i in (n if closed else n - 1):
		var a: Vector2 = p[posmod(i - 1, n)] if closed or i > 0 else p[0]
		var d: Vector2 = p[(i + 2) % n] if closed or i < n - 2 else p[n - 1]
		for k in 6: out.append(p[i].cubic_interpolate(p[(i + 1) % n], a, d, k / 6.0))
	if not closed: out.append(p[n - 1])
	return out

func _shape(p: Array, c: Color) -> void: draw_colored_polygon(_smooth(p, true), c)

func _fold(p: Array, c: Color, w := 3.0) -> void: draw_polyline(_smooth(p), c, w)

func _draw() -> void:
	var stone := Style.MARBLE
	var lit := Style.LIGHT
	var dim := Style.MARBLE.darkened(0.16)
	var deep := Style.MARBLE.darkened(0.34)
	_rock()
	_wing(stone, lit, dim, deep)
	# Hair falling down her back, behind the shoulder.
	_shape([Vector2(4, -276), Vector2(-14, -266), Vector2(-24, -246), Vector2(-36, -226), Vector2(-34, -204), Vector2(-42, -184), Vector2(-28, -172), Vector2(-14, -190), Vector2(-2, -220), Vector2(8, -240)], dim)
	# The robe: narrow at the waist, spilling over the rock at the hem.
	_shape([Vector2(4, -238), Vector2(-22, -226), Vector2(-30, -196), Vector2(-27, -160), Vector2(-36, -110), Vector2(-42, -66), Vector2(-48, -42), Vector2(-24, -36), Vector2(4, -41),
		Vector2(28, -37), Vector2(46, -44), Vector2(40, -76), Vector2(32, -118), Vector2(23, -156), Vector2(26, -196), Vector2(20, -228)], stone)
	# Shade down her front, light down her back.
	_shape([Vector2(16, -160), Vector2(23, -156), Vector2(32, -118), Vector2(40, -76), Vector2(46, -44), Vector2(30, -38), Vector2(27, -80), Vector2(20, -120)], dim)
	_fold([Vector2(-28, -188), Vector2(-25, -160), Vector2(-34, -110), Vector2(-40, -66), Vector2(-45, -45)], lit, 5.0)
	# Folds hang from the hip and fan out to the hem.
	for f in [[-14.0, -28.0, deep, 3.5], [-7.0, -13.0, dim, 5.0], [0.0, 0.0, deep, 3.0], [6.0, 14.0, dim, 5.0], [11.0, 25.0, deep, 3.5]]:
		_fold([Vector2(f[0], -152), Vector2(lerpf(f[0], f[1], 0.25), -120), Vector2(lerpf(f[0], f[1], 0.65), -80), Vector2(f[1], -42)], f[2], f[3])
	for f in [[-10.5, -21.0], [3.0, 7.0]]: _fold([Vector2(f[0], -148), Vector2(lerpf(f[0], f[1], 0.65), -80), Vector2(f[1], -43)], lit, 2.5)
	# A sash of cloth round the hips.
	_fold([Vector2(-27, -164), Vector2(-8, -152), Vector2(12, -152), Vector2(24, -160)], lit, 5.0)
	_fold([Vector2(-27, -158), Vector2(-8, -146), Vector2(12, -146), Vector2(24, -154)], deep, 2.5)
	# Toes at the hem.
	for i in 4: draw_circle(Vector2(37 + i * 4.5, -40 + i * 0.6), 3.4 - i * 0.35, lit)
	draw_line(Vector2(28, -45), Vector2(46, -44), stone, 5.0)
	_vase()
	# The near arm: a full sleeve, then the forearm wrapped under the vase.
	_shape([Vector2(-8, -232), Vector2(-26, -218), Vector2(-29, -192), Vector2(-18, -170), Vector2(4, -164), Vector2(18, -170), Vector2(14, -186), Vector2(8, -206), Vector2(6, -226)], stone)
	_fold([Vector2(-10, -230), Vector2(-25, -216), Vector2(-27, -192), Vector2(-17, -173)], lit, 4.0)
	for f in [[-12.0, -218.0, -14.0, -178.0], [-3.0, -216.0, -2.0, -172.0], [4.0, -204.0, 9.0, -172.0]]:
		_fold([Vector2(f[0], f[1]), Vector2(f[0] - 4.0, (f[1] + f[3]) * 0.5), Vector2(f[2], f[3])], deep if f[0] > -5.0 else dim, 3.0)
	_shape([Vector2(8, -181), Vector2(24, -175), Vector2(40, -174), Vector2(47, -178), Vector2(46, -169), Vector2(36, -164), Vector2(18, -164), Vector2(4, -168)], stone)
	_fold([Vector2(10, -180), Vector2(24, -174), Vector2(40, -173)], lit, 3.0)
	for i in 3: draw_line(Vector2(41 + i * 3.0, -174 - i * 0.6), Vector2(44 + i * 3.0, -181 - i * 0.6), lit, 3.0)
	_head(stone, lit, dim, deep)

func _rock() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-74, 0), Vector2(-70, -22), Vector2(-54, -38), Vector2(-20, -44), Vector2(20, -41), Vector2(46, -45), Vector2(60, -34), Vector2(58, -16), Vector2(66, 0)]), Style.ROCK_LIT.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(-74, 0), Vector2(-70, -22), Vector2(-54, -38), Vector2(-40, -20), Vector2(-46, 0)]), Style.ROCK_LIT.lerp(Style.MARBLE, 0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(20, -41), Vector2(46, -45), Vector2(60, -34), Vector2(58, -16), Vector2(66, 0), Vector2(30, 0), Vector2(36, -20)]), Style.ROCK)
	draw_polyline(PackedVector2Array([Vector2(-70, -22), Vector2(-54, -38), Vector2(-20, -44), Vector2(20, -41), Vector2(46, -45), Vector2(60, -34)]), Style.MARBLE, 3.0)
	Moss.creep(self, [Vector2(-70, -20), Vector2(-54, -37), Vector2(-20, -43), Vector2(20, -40), Vector2(46, -44), Vector2(60, -33), Vector2(59, -18)], 17.0, 0.6, 3.0)
	Moss.flower(self, Vector2(-60, -12), 6.0, Style.PINK)
	Moss.flower(self, Vector2(-48, -5), 4.5, Style.LIGHT)

## One wing, folded: a strong leading edge down to the tip, and three rows of feathers.
func _wing(stone: Color, lit: Color, dim: Color, deep: Color) -> void:
	var root := Vector2(-16, -222)
	_shape([root, Vector2(-26, -246), Vector2(-42, -250), Vector2(-62, -226), Vector2(-84, -184), Vector2(-104, -136), Vector2(-112, -104), Vector2(-84, -92), Vector2(-54, -80), Vector2(-32, -78), Vector2(-24, -130)], dim)
	for row in 3:
		var n: int = [8, 7, 5][row]
		for i in n:
			var k := i / float(n - 1)
			# Quills start along the leading edge and hang towards the ragged lower one.
			var from := Vector2(-30, -226).lerp(Vector2(-86, -168 + row * -8.0), k) + Vector2(6 - row * 2.0, 26 - row * 16.0)
			var to: Vector2 = [Vector2(-27, -68).lerp(Vector2(-113, -98), k), Vector2(-28, -118).lerp(Vector2(-100, -128), k), Vector2(-28, -160).lerp(Vector2(-88, -160), k)][row]
			var side := (to - from).orthogonal().normalized() * 6.5
			var c := stone.lerp(dim, 0.75 if i % 2 else 0.1).darkened(0.1 if row == 0 else 0.0)
			draw_colored_polygon(PackedVector2Array([from - side * 0.7, from.lerp(to, 0.8) - side, to, from.lerp(to, 0.8) + side, from + side * 0.7]), c)
			draw_line(from, to, deep, 1.6)
	_fold([root, Vector2(-26, -246), Vector2(-42, -250), Vector2(-62, -226), Vector2(-84, -184), Vector2(-104, -136), Vector2(-112, -102)], lit, 7.0)

## Tipped forward in the crook of her arm.
func _vase() -> void:
	var clay := Color("6f8fe6")
	draw_set_transform(MOUTH, 0.2)
	draw_arc(Vector2(-19, -12), 7.0, PI * 0.9, TAU * 1.02, 10, Style.GOLD, 3.0)
	draw_colored_polygon(_smooth([Vector2(0, -11), Vector2(-5, -10), Vector2(-13, -6), Vector2(-24, -14), Vector2(-40, -20), Vector2(-56, -14), Vector2(-66, -5), Vector2(-66, 5),
		Vector2(-56, 14), Vector2(-40, 20), Vector2(-24, 14), Vector2(-13, 6), Vector2(-5, 10), Vector2(0, 11)], true), clay)
	draw_polyline(_smooth([Vector2(-14, -7), Vector2(-24, -14), Vector2(-40, -20), Vector2(-56, -14)]), clay.lightened(0.45), 3.5)
	draw_line(Vector2(-28, -15), Vector2(-28, 15), Style.GOLD, 3.0)
	draw_line(Vector2(-34, -18), Vector2(-34, 18), Style.GOLD.darkened(0.25), 2.0)
	draw_line(Vector2(-1, -11), Vector2(-1, 11), Style.GOLD, 4.0)
	draw_set_transform(Vector2.ZERO)

## Bowed over the vase, in profile, with waves of hair gathered at the nape.
func _head(stone: Color, lit: Color, dim: Color, deep: Color) -> void:
	_shape([Vector2(-6, -240), Vector2(6, -250), Vector2(18, -240), Vector2(16, -226), Vector2(2, -224)], dim)
	draw_set_transform(Vector2(16, -256), 0.42)
	# The face: brow, nose, lips and chin.
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -20), Vector2(6, -21), Vector2(14, -15), Vector2(16, -7), Vector2(22, 2), Vector2(17, 4), Vector2(18, 8), Vector2(16, 10), Vector2(17, 13), Vector2(12, 19), Vector2(2, 18), Vector2(-8, 10), Vector2(-14, -4)]), lit)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 10), Vector2(2, 18), Vector2(12, 19), Vector2(6, 12), Vector2(-4, 2)]), dim)
	draw_line(Vector2(8, -5), Vector2(15, -5), deep, 2.0)          # brow
	draw_line(Vector2(8, 0), Vector2(14, 1), Style.ROCK_LIT, 2.2)  # a lowered eyelid
	draw_line(Vector2(13, 9), Vector2(17, 9), deep, 1.6)
	draw_set_transform(Vector2.ZERO)
	# Hair, swept back from the brow.
	_shape([Vector2(33, -266), Vector2(28, -279), Vector2(12, -285), Vector2(-6, -280), Vector2(-17, -266), Vector2(-20, -250), Vector2(-28, -238), Vector2(-20, -228), Vector2(-8, -234), Vector2(2, -240), Vector2(6, -252), Vector2(14, -266), Vector2(24, -268)], stone)
	for f in [[Vector2(28, -272), Vector2(12, -276), Vector2(-4, -266), Vector2(-12, -246), Vector2(-22, -234)], [Vector2(22, -270), Vector2(8, -266), Vector2(0, -252), Vector2(-8, -240)]]: _fold(f, deep, 2.5)
	_fold([Vector2(30, -276), Vector2(12, -283), Vector2(-6, -278), Vector2(-16, -264), Vector2(-20, -248)], lit, 3.0)
	for f in [[Vector2(-20, -230), Vector2(-28, -210), Vector2(-26, -194), Vector2(-34, -180)], [Vector2(-28, -228), Vector2(-33, -208), Vector2(-32, -192)]]: _fold(f, lit, 3.0)
	# A laurel band.
	for i in 6:
		var p := Vector2(30, -272).bezier_interpolate(Vector2(18, -272), Vector2(2, -266), Vector2(-14, -252), i / 5.0)
		draw_circle(p, 2.6, Style.GOLD)
