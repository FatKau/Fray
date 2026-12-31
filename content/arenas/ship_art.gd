class_name ShipArt
## Draws the pirate ship: the bow, the stern with its decks cut open to look inside, and the crates, barrels and powder on board.
## All of it is timber lit by lanterns, with gold along the edges since everything here moves.
const HULL := Color("5a3048")
const DARK := Color("3d1f38")
const BEAM := Color("8a4f55")
const ROOM := Color("2b1a38")          # the far wall of a room
const SAIL := Color("221a3c")
const LAMP := Color("ffb35c")
const MOON := Color("5a6aa8")
# The stern, measured from its broken end at the gun deck. Its decks are placed by broken_ship() in make_sketch_maps.gd.
const MAIN := -320.0
const HIGH := -525.0
const CABIN := 1970.0
const MAST := 1170.0

static func poly(on: CanvasItem, points: Array, c: Color) -> void: on.draw_colored_polygon(PackedVector2Array(points), c)

static func part(b: ArenaBlock) -> void:
	var s := b.size
	match b.look:
		"ship": stern(b)
		"ship deck":
			b.draw_rect(Rect2(Vector2.ZERO, s), HULL)
			b.draw_line(Vector2(0, s.y * 0.55), Vector2(s.x, s.y * 0.55), DARK, 4.0)
			var x := 60.0
			while x < s.x - 20.0:
				b.draw_line(Vector2(x, 10), Vector2(x, s.y * 0.55), DARK, 3.0)
				x += 90.0
			b.draw_line(Vector2(0, s.y - 2), Vector2(s.x, s.y - 2), Style.GOLD, 4.0)
			b.draw_rect(Rect2(0, 0, s.x, 9), Style.LIGHT)
		"ship hatch":
			# A grating: you can see through it, and go through it.
			var x := 8.0
			while x < s.x - 6.0:
				b.draw_line(Vector2(x, 4), Vector2(x, s.y - 8), Color(BEAM, 0.75), 6.0)
				x += 18.0
			b.draw_line(Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), Color(BEAM, 0.75), 5.0)
			b.draw_rect(Rect2(0, 0, s.x, 7), Style.CYAN)
		"ship step":
			for x in [22.0, s.x - 22.0]: b.draw_line(Vector2(x, 8), Vector2(x, 160), Color(BEAM, 0.5), 7.0)
			for y in [50.0, 90.0, 130.0]: b.draw_line(Vector2(22, y), Vector2(s.x - 22, y), Color(BEAM, 0.5), 6.0)
			b.draw_rect(Rect2(Vector2.ZERO, s), BEAM)
			b.draw_rect(Rect2(0, 0, s.x, 6), Style.CYAN)
		"ship yard":
			poly(b, [Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - 14, s.y * 0.7), Vector2(s.x * 0.6, s.y), Vector2(s.x * 0.4, s.y), Vector2(14, s.y * 0.7)], BEAM)
			b.draw_rect(Rect2(0, 0, s.x, 6), Style.CYAN)
			b.draw_rect(Rect2(s.x * 0.5 - 24, -2, 48, s.y + 6), DARK)
		"ship nest":
			# A basket round the mast, open at the front.
			for i in 6: b.draw_line(Vector2(6 + i * (s.x - 12) / 5.0, 0), Vector2(-4 + i * (s.x + 8) / 5.0, -46), Color(BEAM, 0.8), 6.0)
			b.draw_line(Vector2(-8, -46), Vector2(s.x + 8, -46), BEAM, 9.0)
			poly(b, [Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - 40, s.y + 16), Vector2(40, s.y + 16)], HULL)
			b.draw_line(Vector2(36, s.y + 16), Vector2(s.x - 36, s.y + 16), Style.GOLD, 4.0)
			b.draw_rect(Rect2(0, 0, s.x, 8), Style.CYAN)
		"ship wall":
			b.draw_rect(Rect2(Vector2.ZERO, s), HULL)
			var y := 40.0
			while y < s.y:
				b.draw_line(Vector2(0, y), Vector2(s.x, y), DARK, 4.0)
				y += 40.0
			b.draw_rect(Rect2(Vector2.ZERO, s).grow(-2.0), Style.GOLD, false, 4.0)
			b.draw_rect(Rect2(0, 0, s.x, 8), Style.LIGHT)
		"ship box":
			# It sits on a sloping deck, so its foot is cut to match.
			var low := Vector2(s.x, s.y - 4.0)
			var foot := Vector2(0, low.y - s.x * 600.0 / 930.0)
			poly(b, [Vector2.ZERO, Vector2(s.x, 0), low, foot], Color("7a4650"))
			b.draw_line(Vector2(0, 34), Vector2(s.x, 34), DARK, 5.0)
			for x in [22.0, s.x - 22.0]: b.draw_line(Vector2(x, 4), Vector2(x, foot.y + x * 600.0 / 930.0 - 4), Style.GOLD, 7.0)
			b.draw_rect(Rect2(s.x * 0.5 - 12, 24, 24, 26), Style.GOLD)
			b.draw_circle(Vector2(s.x * 0.5, 36), 5.0, Style.INK)
			b.draw_polyline(PackedVector2Array([Vector2(2, foot.y), Vector2(2, 2), Vector2(s.x - 2, 2), low]), Style.GOLD, 4.0)
			b.draw_rect(Rect2(0, 0, s.x, 8), Style.LIGHT)
		"ship raft":
			for x in [22.0, s.x - 22.0]: barrel(b, Vector2(x, s.y + 8), Vector2(20, 24), HULL)
			for i in 3: b.draw_rect(Rect2(-10.0 + i * 7.0, i * 8.0, s.x + 14.0 - i * 9.0, 8), BEAM if i % 2 == 0 else HULL)
			b.draw_rect(Rect2(0, 0, s.x, 6), Style.CYAN)

## The stern half, all but the decks themselves.
static func stern(b: ArenaBlock) -> void:
	var s := b.size
	_rigging(b)
	# Inside: the gun deck, then the captain's cabin.
	poly(b, [Vector2(-24, 0), Vector2(8, -52), Vector2(-16, -104), Vector2(48, -150), Vector2(30, -205), Vector2(120, -240), Vector2(150, MAIN + 20), Vector2(s.x - 20, MAIN + 20), Vector2(s.x - 20, 0)], ROOM)
	for y in [-235.0, -180.0, -120.0, -60.0]: b.draw_line(Vector2(130 if y < -200.0 else 60 if y < -100.0 else 14, y), Vector2(s.x - 30, y), Color("21132c"), 5.0)
	var x := 250.0
	while x < s.x - 60.0:
		b.draw_rect(Rect2(x - 9, MAIN + 30, 18, -MAIN - 30), Color("3a2142"))
		x += 220.0
	for i in 10:
		var at := Vector2(360 + i * 220.0, -170)
		if absf(at.x - 700.0) < 60.0: continue
		# Moonlight comes in at the ports and falls across the room.
		poly(b, [at + Vector2(-24, -20), at + Vector2(24, 20), at + Vector2(-50, 168), at + Vector2(-140, 168)], Hdr.wash(Color(0.6, 0.7, 1.0, 0.07)))
		_porthole(b, at, 30.0, MOON)
	for at in [430.0, 1040.0, 1560.0, 2130.0]: _lantern(b, Vector2(at, MAIN + 36), 40.0)
	b.draw_rect(Rect2(CABIN + 6, HIGH + 30, s.x - CABIN - 30, MAIN - HIGH - 30), Color("3d2140"))
	for i in 3:
		var pane := Rect2(CABIN + 210 + i * 78, HIGH + 60, 62, 86)
		b.draw_rect(pane, MOON)
		b.draw_line(pane.position, pane.end, Color(DARK, 0.8), 3.0)
		b.draw_line(pane.position + Vector2(62, 0), pane.end - Vector2(62, 0), Color(DARK, 0.8), 3.0)
		b.draw_rect(pane, BEAM, false, 6.0)
	_lantern(b, Vector2(CABIN + 130, HIGH + 36), 26.0)
	# A rail along the far side of the open deck and of the quarterdeck.
	_rail(b, 200.0, CABIN, MAIN)
	_rail(b, CABIN, s.x - 30.0, HIGH)
	_lantern(b, Vector2(s.x - 14, HIGH - 118), 0.0)
	b.draw_line(Vector2(s.x - 14, HIGH - 60), Vector2(s.x - 14, HIGH - 92), BEAM, 6.0)
	# The hull, snapped at one end.
	var side := [Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - 46, s.y), Vector2(26, s.y), Vector2(-24, s.y * 0.78), Vector2(30, s.y * 0.6), Vector2(-34, s.y * 0.42), Vector2(18, s.y * 0.25), Vector2(-46, 26)]
	poly(b, side, HULL)
	# The torn hold: dark inside, broken planks across it.
	poly(b, [Vector2(-10, 60), Vector2(120, 80), Vector2(70, 160), Vector2(170, 230), Vector2(90, 330), Vector2(150, 430), Vector2(40, 520), Vector2(6, 480), Vector2(-30, s.y * 0.42), Vector2(16, s.y * 0.25)], ROOM)
	for y in [110.0, 250.0, 385.0]: b.draw_line(Vector2(-60, y + 14), Vector2(130, y), BEAM, 14.0)
	for k in [0.12, 0.3, 0.5, 0.7, 0.88]: b.draw_line(Vector2(190, s.y * k), Vector2(s.x - 46 * k, s.y * k), DARK, 6.0)
	b.draw_rect(Rect2(170, s.y * 0.36, s.x - 192, 20), BEAM)
	for i in 9: _porthole(b, Vector2(360 + i * 240.0, s.y * 0.22), 38.0, Color("d98a45") if i % 3 == 1 else Style.INK)
	b.draw_polyline(PackedVector2Array(side + [side[0]]), Style.GOLD, 4.0)
	b.draw_rect(Rect2(-6, 0, s.x + 6, 20), BEAM)
	b.draw_rect(Rect2(-6, 0, s.x + 6, 9), Style.LIGHT)

## Mast, rigging, flag and the great black sail.
static func _rigging(b: ArenaBlock) -> void:
	for way in [-1.0, 1.0]:
		# Shrouds from the crow's nest down to the rail.
		for k in 3: b.draw_line(Vector2(MAST + way * 40, -910), Vector2(MAST + way * (330 + k * 60), MAIN), Color(BEAM, 0.55), 4.0)
		for i in 9:
			var t := 0.2 + i * 0.09
			var y := lerpf(-910.0, MAIN, t)
			b.draw_line(Vector2(MAST + way * lerpf(40, 330, t), y), Vector2(MAST + way * lerpf(40, 450, t), y), Color(BEAM, 0.4), 3.0)
	b.draw_rect(Rect2(MAST - 17, -1135, 34, 1135), BEAM)
	b.draw_rect(Rect2(MAST - 17, -1135, 9, 1135), Color("a8687a"))
	var sail := []
	for i in 13:
		var k := i / 12.0
		sail.append(Vector2(MAST - 300 + 90 * k - 34.0 * sin(k * PI), -400.0 - 460.0 * k))
	for i in 13:
		var k := i / 12.0
		sail.append(Vector2(MAST + 210 + 100 * k - 60.0 * sin(k * PI), -860.0 + 460.0 * k))
	# The foot of it hangs in tatters.
	for i in 7: sail.append(Vector2(MAST + 230 - i * 76.0, -400.0 - (44.0 if i % 2 == 0 else 6.0)))
	poly(b, sail, SAIL)
	b.draw_polyline(PackedVector2Array(sail + [sail[0]]), Style.PINK, 5.0)
	var skull := Vector2(MAST, -655)
	var bone := Style.MARBLE.darkened(0.25)
	for way in [-1.0, 1.0]:
		b.draw_line(skull + Vector2(-120 * way, 70), skull + Vector2(120 * way, 175), bone, 20.0)
		for end in [Vector2(-120 * way, 70), Vector2(120 * way, 175)]:
			for up in [-11, 11]: b.draw_circle(skull + end + Vector2(0, up), 14.0, bone)
	b.draw_circle(skull, 84.0, bone)
	b.draw_rect(Rect2(skull + Vector2(-46, 45), Vector2(92, 62)), bone)
	for x in [-33, 33]: b.draw_circle(skull + Vector2(x, 4), 22.0, SAIL)
	for x in [-23, 0, 23]: b.draw_line(skull + Vector2(x, 74), skull + Vector2(x, 107), SAIL, 5.0)
	poly(b, [Vector2(MAST + 17, -1130), Vector2(MAST + 150, -1115), Vector2(MAST + 105, -1085), Vector2(MAST + 145, -1050), Vector2(MAST + 17, -1055)], Style.PINK)

static func _rail(b: CanvasItem, from: float, to: float, deck: float) -> void:
	var n := int((to - from) / 46.0)
	for i in n + 1: b.draw_line(Vector2(lerpf(from, to, i / float(n)), deck), Vector2(lerpf(from, to, i / float(n)), deck - 40), Color(HULL, 0.9), 8.0)
	b.draw_line(Vector2(from, deck - 42), Vector2(to, deck - 42), BEAM, 9.0)

static func _porthole(b: CanvasItem, at: Vector2, r: float, glass: Color) -> void:
	b.draw_circle(at, r * 1.3, Color("b5814f"))
	b.draw_circle(at, r, glass)
	b.draw_line(at - Vector2(0, r), at + Vector2(0, r), Color("b5814f"), 5.0)

## Hangs this far below a beam, in a pool of warm light.
static func _lantern(b: CanvasItem, from: Vector2, down: float) -> void:
	var at := from + Vector2(0, down + 14)
	for i in 4: b.draw_circle(at, 150.0 - i * 34.0, Hdr.wash(Color(LAMP, 0.05)))
	b.draw_line(from, at - Vector2(0, 14), Style.INK, 4.0)
	b.draw_rect(Rect2(at - Vector2(13, 15), Vector2(26, 32)), Style.INK)
	b.draw_rect(Rect2(at - Vector2(8, 10), Vector2(16, 22)), LAMP)
	b.draw_rect(Rect2(at - Vector2(3, 4), Vector2(6, 13)), Style.LIGHT)

## The front half, broken off, its nose in the air.
static func bow(b: ArenaSlope) -> void:
	var reach := b.reach
	var depth := b.depth
	# Bowsprit, with what is left of a sail and a figurehead under it.
	b.draw_line(Vector2(40, -10), Vector2(-300, -200), BEAM, 24.0)
	b.draw_line(Vector2(40, -20), Vector2(-300, -208), Color("a8687a"), 7.0)
	poly(b, [Vector2(-280, -200), Vector2(-20, -56), Vector2(-120, -30), Vector2(-150, -86), Vector2(-215, -90)], SAIL)
	b.draw_polyline(PackedVector2Array([Vector2(-20, -56), Vector2(-120, -30), Vector2(-150, -86), Vector2(-215, -90), Vector2(-280, -200)]), Style.PINK, 4.0)
	var deck := func(x: float) -> float: return x * reach.y / reach.x
	# A rail along the far side.
	for i in 19: b.draw_line(Vector2(i * 50.0, deck.call(i * 50.0)), Vector2(i * 50.0, deck.call(i * 50.0) - 42), Color(HULL, 0.9), 8.0)
	b.draw_line(Vector2(0, -44), Vector2(900, deck.call(900.0) - 44), BEAM, 9.0)
	var side := [Vector2(-14, -34), reach, reach + Vector2(26, 44), reach + Vector2(-16, 86), reach + Vector2(22, 140), reach + Vector2(-20, 220), reach + Vector2(18, 330), reach + Vector2(4, depth - reach.y),
		Vector2(reach.x * 0.62, depth), Vector2(reach.x * 0.3, depth * 0.72), Vector2(reach.x * 0.05, depth * 0.45), Vector2(-14, depth * 0.3)]
	poly(b, side, HULL)
	for k in [0.2, 0.32, 0.44, 0.56, 0.68]:
		var from := Vector2(reach.x * maxf(0.0, k - 0.28) * 0.6 - 10.0, depth * k)
		b.draw_line(from, Vector2(reach.x, minf(reach.y + depth * k * 0.95, depth)), DARK, 6.0)
	b.draw_line(Vector2(0, 96), Vector2(reach.x, reach.y + 96), BEAM, 18.0)
	# The torn end, with planks sticking out of it.
	poly(b, [reach + Vector2(10, 60), reach + Vector2(-130, 40), reach + Vector2(-90, 130), reach + Vector2(-170, 210), reach + Vector2(-70, 330), reach + Vector2(8, 380), reach + Vector2(18, 330), reach + Vector2(-20, 220), reach + Vector2(18, 140), reach + Vector2(-16, 86)], ROOM)
	for y in [110.0, 260.0]: b.draw_line(reach + Vector2(-150, y - 20), reach + Vector2(46, y + 6), BEAM, 14.0)
	for k in [0.2, 0.45, 0.68]: _porthole(b, Vector2(reach.x * k, deck.call(reach.x * k) + 210), 38.0, Color("d98a45") if k == 0.45 else Style.INK)
	b.draw_circle(Vector2(20, 150), 26.0, Style.INK)
	b.draw_arc(Vector2(20, 150), 28.0, 0, TAU, 20, Color("b5814f"), 8.0)
	b.draw_line(Vector2(20, 160), Vector2(6, 420), Color("7d749e"), 9.0)      # the anchor chain
	b.draw_polyline(PackedVector2Array(side + [side[0]]), Style.GOLD, 4.0)
	b.draw_line(Vector2.ZERO, reach, BEAM, 20.0)
	b.draw_line(Vector2(0, -4), reach + Vector2(0, -4), Style.LIGHT, 8.0)

## Staves and hoops, fattest in the middle.
static func barrel(on: CanvasItem, at: Vector2, h: Vector2, c: Color) -> void:
	poly(on, [at + Vector2(-h.x * 0.8, -h.y), at + Vector2(h.x * 0.8, -h.y), at + Vector2(h.x, -h.y * 0.3), at + Vector2(h.x, h.y * 0.3), at + Vector2(h.x * 0.8, h.y), at + Vector2(-h.x * 0.8, h.y), at + Vector2(-h.x, h.y * 0.3), at + Vector2(-h.x, -h.y * 0.3)], c)
	for x in [-0.45, 0.0, 0.45]: on.draw_line(at + Vector2(h.x * x, -h.y), at + Vector2(h.x * x, h.y), c.darkened(0.35), 3.0)
	for y in [-0.62, 0.62]: on.draw_line(at + Vector2(-h.x * 0.92, h.y * y), at + Vector2(h.x * 0.92, h.y * y), Style.GOLD, 5.0)

## Loose things on board: see SimCrate.stuff.
static func cargo(on: CrateView, c: SimCrate) -> void:
	var h := c.half
	if c.stuff == "crate":
		on.draw_rect(Rect2(-h, h * 2.0), Color("7a4650"))
		for i in range(1, 4): on.draw_line(Vector2(-h.x, -h.y + h.y * 0.5 * i), Vector2(h.x, -h.y + h.y * 0.5 * i), Color("4a2547"), 3.0)
		on.draw_line(Vector2(-h.x + 10, h.y - 10), Vector2(h.x - 10, -h.y + 10), Color("a8687a"), 12.0)
		on.draw_rect(Rect2(-h, h * 2.0).grow(-6.0), Color("a8687a"), false, 12.0)
		on.draw_rect(Rect2(-h, h * 2.0).grow(-1.5), Style.GOLD, false, 3.0)
		return
	var hot := c.stuff == "powder"
	barrel(on, Vector2.ZERO, h, Color("a03048") if hot else BEAM)
	if not hot: return
	# A flame on the front says which ones to keep away from.
	poly(on, [Vector2(0, -20), Vector2(12, 0), Vector2(8, 15), Vector2(-8, 15), Vector2(-12, 2), Vector2(-4, -4)], LAMP)
	on.draw_circle(Vector2(0, 9), 5.0, Style.LIGHT)
	if c.fuse > 0:
		var k := 1.0 - c.fuse / float(Powder.FUSE)
		on.draw_circle(Vector2.ZERO, h.y, Hdr.beam(Color(Style.LIGHT, 0.5 * k) if c.fuse / 4 % 2 else Color(Style.PINK, 0.4)))
		on.draw_circle(Vector2(0, -h.y - 10 + 12 * k), 8.0 + 5.0 * float(c.fuse % 3), Hdr.beam(Style.GOLD))
		on.draw_arc(Vector2.ZERO, lerpf(Powder.BLAST, 60.0, k), 0, TAU, 40, Hdr.beam(Color(Style.PINK, 0.5), 0.8), 4.0)
