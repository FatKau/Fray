class_name Garden extends Node2D
## Scenery for the hub: the Mirror Pool and its stream, the floating shrine above the bridge,
## and a landmark for each venue.
var venues: Array = []         # the Hub's venue list
var sim: Sim                   # so the braziers can notice who is standing by them
var _heat := {}                # venue id -> 0 to 1, eased
var _t := 0.0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_quad("halo", Rect2(-330, -850, 660, 660), -3)
	for v in venues:
		if v.id == "skin": _pool_falls(Vector2(v.x, v.y))

## A thin stream spills over the top of the grotto into the Mirror Pool, and rocks close the water in.
func _pool_falls(at: Vector2) -> void:
	var x := at.x - 104.0
	_quad("waterfall", Rect2(x - 17.0, at.y - 362.0, 34.0, 374.0), 0).material.set_shader_parameter("cells", Vector2(6, 62))
	var spray: ColorRect = _quad("mist", Rect2(x - 80.0, at.y - 84.0, 160.0, 88.0), 3)
	spray.material.set_shader_parameter("cells", Vector2(36, 20))
	spray.material.set_shader_parameter("thickness", 0.55)
	var rim := Node2D.new()
	rim.z_index = 5                  # in front of the water
	rim.draw.connect(_draw_rim.bind(rim, at, x))
	add_child(rim)

## One boulder: dark body, lit left shoulder.
func _boulder(on: Node2D, at: Vector2, w: float, h: float) -> void:
	var p := func(u: float, v: float) -> Vector2: return (at + Vector2(u * w, v * h)).round()
	on.draw_colored_polygon(PackedVector2Array([p.call(-0.5, 0.15), p.call(-0.34, -0.38), p.call(0.08, -0.5), p.call(0.42, -0.24), p.call(0.5, 0.2), p.call(0.22, 0.5), p.call(-0.28, 0.46)]), Style.ROCK)
	on.draw_colored_polygon(PackedVector2Array([p.call(-0.5, 0.15), p.call(-0.34, -0.38), p.call(0.08, -0.5), p.call(-0.08, -0.05)]), Style.ROCK_LIT)
	on.draw_line(p.call(-0.34, -0.38), p.call(0.08, -0.5), Color(Style.MARBLE, 0.8), 4.0)

func _draw_rim(on: Node2D, at: Vector2, falls: float) -> void:
	# The lip the stream pours from.
	for side in [-1.0, 1.0]: _boulder(on, Vector2(falls + side * 30.0, at.y - 362.0), 46.0, 34.0)
	# Down both ends of the pool, then along the bottom, overlapping so no water shows through.
	for side in [-1.0, 1.0]:
		for r in [[232.0, -2.0, 62.0, 52.0], [240.0, 44.0, 56.0, 62.0], [222.0, 96.0, 70.0, 62.0], [190.0, 134.0, 78.0, 54.0]]:
			_boulder(on, at + Vector2(side * r[0], r[1]), r[2], r[3])
	for i in 7:
		_boulder(on, at + Vector2(-150.0 + i * 50.0, 148.0 + sin(i * 2.3) * 7.0), 72.0, 42.0 + sin(i * 4.1) * 8.0)


func _quad(shader: String, r: Rect2, z: int) -> ColorRect:
	var w := ColorRect.new()
	w.position = r.position
	w.size = r.size
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.material = ShaderMaterial.new()
	w.material.shader = load("res://shaders/%s.gdshader" % shader)
	w.z_index = z
	add_child(w)
	return w

func _process(dt: float) -> void:
	_t += dt
	for v in venues:
		var near := sim != null and sim.fighters.any(func(f): return f.alive and absf(f.pos.x - v.x) < 190.0 and f.pos.y <= v.y and f.pos.y > v.y - 230.0)
		_heat[v.id] = lerpf(_heat.get(v.id, 0.0), 1.0 if near else 0.0, 1.0 - exp(-3.0 * dt))
	queue_redraw()

func _poly(points: Array, c: Color) -> void: draw_colored_polygon(PackedVector2Array(points), c)

## The floating rock every part of the garden stands on: a jagged underside, lit from the left.
func _island(at: Vector2, w: float, depth: float) -> void:
	var h := w * 0.5
	var o := at + Vector2(0, roundf(sin(_t * 0.8 + at.x) * 3.0))
	_poly([o + Vector2(-h, 0), o + Vector2(h, 0), o + Vector2(h * 0.7, depth * 0.4), o + Vector2(h * 0.15, depth), o + Vector2(-h * 0.25, depth * 0.6), o + Vector2(-h * 0.7, depth * 0.45)], Style.ROCK)
	_poly([o + Vector2(-h, 0), o + Vector2(-h * 0.2, 0), o + Vector2(-h * 0.25, depth * 0.6), o + Vector2(-h * 0.7, depth * 0.45)], Style.ROCK_LIT)
	draw_rect(Rect2(o.x - h, o.y - 4, w, 8), Style.MARBLE)

## A marble column, the same wherever it appears.
func _column(foot: Vector2, tall: float) -> void:
	draw_rect(Rect2(foot.x - 12, foot.y - tall, 24, tall), Style.MARBLE)
	draw_rect(Rect2(foot.x - 12, foot.y - tall, 6, tall), Style.LIGHT)
	draw_rect(Rect2(foot.x - 18, foot.y - tall - 12, 36, 12), Style.LIGHT)
	draw_rect(Rect2(foot.x - 18, foot.y - 12, 36, 12), Style.LIGHT)

## One roof for the shrine and nothing else: marble eaves with a pink edge.
## Marble eaves with a pink edge.
func _roof(mid: Vector2, w: float) -> void:
	var h := w * 0.5
	var edge := [mid + Vector2(-h - 30, -12), mid + Vector2(-h, 8), mid + Vector2(h, 8), mid + Vector2(h + 30, -12)]
	_poly(edge + [mid + Vector2(h * 0.55, -30), mid + Vector2(-h * 0.55, -30)], Style.MARBLE)
	draw_polyline(PackedVector2Array(edge), Style.PINK, 6.0)

## The shrine itself: a three-tier pagoda on its island, standing behind the practice deck.
func _shrine(at: Vector2) -> void:
	_island(at + Vector2(0, 30), 700.0, 110.0)
	for tier in [[0.0, 300.0, 120.0], [-150.0, 190.0, 80.0]]:
		var foot: Vector2 = at + Vector2(0, tier[0])
		var w: float = tier[1]
		var h: float = tier[2]
		draw_rect(Rect2(foot.x - w * 0.5, foot.y - h, w, h), Style.ROCK)
		# A single soft window on each floor.
		draw_rect(Rect2(foot.x - w * 0.18, foot.y - h * 0.72, w * 0.36, h * 0.72), Color(Style.PINK, 0.45 + 0.1 * sin(_t * 1.5 + tier[0])))
		for side in [-1.0, 1.0]: _column(Vector2(foot.x + side * (w * 0.5 - 16), foot.y), h - 12.0)
		_roof(foot + Vector2(0, -h), w + 40.0)
	draw_rect(Rect2(at.x - 4, at.y - 320, 8, 56), Style.MARBLE)
	draw_circle(at + Vector2(0, -326), 12.0, Style.CYAN)

func _cloud(at: Vector2, size_: float) -> void:
	for row in [[0.0, 1.0], [-1.0, 0.7], [-2.0, 0.38], [1.0, 0.8]]:
		var w: float = size_ * row[1]
		draw_rect(Rect2((at + Vector2(-w * 0.5, row[0] * 18.0)).snappedf(Style.PIXEL), Vector2(w, 18.0).snappedf(Style.PIXEL)), Color(Style.MARBLE, 0.2))

## Every venue is the same marble arch; only its light and its sign differ.
func _arch(at: Vector2, c: Color, wide: float) -> void:
	var h := wide * 0.5
	var top := at + Vector2(0, -150)
	draw_rect(Rect2(at.x - h + 12, at.y - 150, wide - 24, 150), Color(c, 0.09 + 0.02 * sin(_t * 2.0 + at.x)))
	_column(at + Vector2(-h, 0), 150.0)
	_column(at + Vector2(h, 0), 150.0)
	draw_arc(top + Vector2(0, -8), h, PI, TAU, 24, Style.MARBLE, 18.0)
	draw_arc(top + Vector2(0, -8), h - 14.0, PI, TAU, 24, c, 5.0)

## A bank of soft slabs, the stuff the islands float in.
func _bank(at: Vector2, size_: float, c: Color) -> void:
	for row in [[0.0, 1.0], [-1.0, 0.72], [-2.0, 0.4], [1.0, 0.84], [2.0, 0.55]]:
		var w: float = size_ * row[1]
		draw_rect(Rect2((at + Vector2(-w * 0.5 + row[0] * 14.0, row[0] * 26.0)).snappedf(Style.PIXEL), Vector2(w, 28.0).snappedf(Style.PIXEL)), c)

## The cave that holds the Mirror Pool. Everything sits above the water, so the pool reflects it.
func _grotto(at: Vector2) -> void:
	var mid := at + Vector2(0, -6)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	const STEPS := 18
	for i in STEPS + 1:
		var a := PI + i * PI / STEPS
		# Fixed lumps, so the rock does not crawl.
		var lump := sin(i * 2.7) * 0.5 + sin(i * 5.3 + 1.0) * 0.5
		var dir := Vector2(cos(a), sin(a))
		inner.append(mid + dir * Vector2(222.0 + lump * 12.0, 262.0 + lump * 20.0))
		outer.append(mid + dir * Vector2(304.0 + lump * 30.0, 372.0 + sin(i * 3.9) * 34.0))
	# The dim hollow, then the rock ring around it, lit on the left.
	draw_colored_polygon(inner, Color(Style.INK, 0.82))
	for i in STEPS:
		_poly([outer[i], outer[i + 1], inner[i + 1], inner[i]], Style.ROCK_LIT if i < 7 else Style.ROCK)
		draw_line(inner[i], inner[i + 1], Color(Style.MARBLE, 0.55), 6.0)
	# Stalactites, some with a drop gathering and falling to the water.
	for i in range(3, STEPS - 2, 2):
		var top := inner[i]
		var long := 34.0 + absf(sin(i * 4.1)) * 46.0
		_poly([top + Vector2(-13, -4), top + Vector2(13, -4), top + Vector2(0, long)], Style.ROCK_LIT)
		if i % 4 == 1:
			var k := fposmod(_t * 0.45 + i * 0.31, 1.0)
			var y := lerpf(top.y + long, at.y - 4.0, k * k)
			draw_rect(Rect2(Vector2(top.x - 3.0, y).snappedf(3.0), Vector2(6, 9)), Color(Style.CYAN, 0.9))
	# Hanging vines that sway.
	for i in [2, 6, 13, 16]:
		var from := inner[i]
		for k in 9:
			var p := from + Vector2(sin(_t * 1.2 + i + k * 0.5) * k * 1.3, k * 13.0)
			draw_rect(Rect2(p.snappedf(3.0), Vector2(6, 12)), Color("3fbf9f") if k % 3 else Color("7ff0c0"))
	# Crystal clusters glowing at either foot.
	for side in [-1.0, 1.0]:
		var foot := at + Vector2(side * 236.0, 2.0)
		var glow := 0.75 + 0.25 * sin(_t * 2.0 + side)
		var c: Color = Style.CYAN if side < 0.0 else Style.PINK
		draw_circle(foot + Vector2(0, -26), 58.0, Color(c, 0.13 * glow))
		for shard in [[-22.0, 40.0, -10.0], [0.0, 74.0, 2.0], [22.0, 48.0, 12.0]]:
			var base := foot + Vector2(shard[0], 0)
			_poly([base + Vector2(-10, 0), base + Vector2(shard[2], -shard[1]), base + Vector2(10, 0)], Color(c, 0.65 + 0.3 * glow))
			draw_line(base + Vector2(-8, 0), base + Vector2(shard[2], -shard[1]), Style.LIGHT, 3.0)
	# Boulders where the cave meets the island.
	for side in [-1.0, 1.0]:
		var foot := at + Vector2(side * 288.0, 30.0)
		_poly([foot + Vector2(-58, 10), foot + Vector2(-36, -44), foot + Vector2(14, -58), foot + Vector2(52, -20), foot + Vector2(44, 20)], Style.ROCK)
		draw_line(foot + Vector2(-36, -44), foot + Vector2(14, -58), Style.MARBLE, 6.0)

## The Team Temple: a marble Greek temple, players stand between its columns.
func _temple(at: Vector2) -> void:
	# The inner chamber and its lit doorway.
	draw_rect(Rect2(at.x - 150, at.y - 182, 300, 182), Style.ROCK)
	var glow := 0.4 + 0.1 * sin(_t * 1.6)
	draw_rect(Rect2(at.x - 46, at.y - 124, 92, 124), Color(Style.PINK, glow))
	draw_circle(at + Vector2(0, -124), 46.0, Color(Style.PINK, glow))
	for x in [-156.0, -88.0, 88.0, 156.0]:
		_column(at + Vector2(x, 0), 170.0)
		for flute in [-3.0, 5.0]: draw_rect(Rect2(at.x + x + flute, at.y - 156, 3, 140), Color(Style.ROCK_LIT, 0.35))
	# Beam, frieze and pediment.
	draw_rect(Rect2(at.x - 184, at.y - 214, 368, 32), Style.MARBLE)
	draw_rect(Rect2(at.x - 184, at.y - 214, 368, 7), Style.LIGHT)
	for i in 9:
		var x := at.x - 164 + i * 40
		for k in 3: draw_rect(Rect2(x + k * 6, at.y - 203, 3, 17), Style.ROCK_LIT)
	var left := at + Vector2(-196, -214)
	var apex := at + Vector2(0, -284)
	var right := at + Vector2(196, -214)
	_poly([left, apex, right], Style.MARBLE)
	_poly([left + Vector2(34, -6), apex + Vector2(0, 14), right + Vector2(-34, -6)], Style.ROCK)
	draw_polyline(PackedVector2Array([left, apex, right]), Style.PINK, 6.0)
	# Two teams' shields in the gable, and a flame at each corner.
	for side in [-1.0, 1.0]:
		var c: Color = Style.CYAN if side < 0.0 else Style.PINK
		draw_circle(at + Vector2(side * 22, -235), 15.0, c)
		draw_arc(at + Vector2(side * 22, -235), 15.0, 0, TAU, 20, Style.LIGHT, 3.0)
		_flame(at + Vector2(side * 190, -220), c, _heat.get("teams", 0.0))
	# Temple steps running down into the rock.
	for i in 3:
		var w := 368.0 + i * 36.0
		draw_rect(Rect2(at.x - w * 0.5, at.y + 4 + i * 12, w, 10), Style.MARBLE.darkened(i * 0.18))

## A pixel flame.
func _flame(foot: Vector2, c: Color, grow := 0.0) -> void:
	var big := 1.0 + 0.45 * grow    # swells while someone stands there
	draw_circle(foot + Vector2(0, -12 * big), 22.0 * big, Color(c, 0.14 + 0.06 * grow))
	draw_rect(Rect2(foot.x - 10, foot.y - 4, 20, 8), Style.MARBLE)
	for i in 4:
		var w := (14.0 - i * 3.0) * big
		var sway := sin(_t * 9.0 + i + foot.x) * i
		draw_rect(Rect2(Vector2(foot.x - w * 0.5 + sway, foot.y - (12.0 + i * 7.0) * big).snappedf(3.0), Vector2(w, 9.0 * big)), c.lerp(Style.LIGHT, i * 0.22))

## A faceted crystal turning in the air.
func _gem(at: Vector2, r: float, c: Color) -> void:
	var w := r * (0.35 + 0.3 * absf(sin(_t * 1.4 + at.x * 0.05)))
	_poly([at + Vector2(0, -r), at + Vector2(w, 0), at + Vector2(0, r), at + Vector2(-w, 0)], c)
	draw_line(at + Vector2(0, -r), at + Vector2(-w, 0), Style.LIGHT, 3.0)

## Each island has one thing of its own.
func _flair(id: String, at: Vector2) -> void:
	match id:
		"ffa":
			# Banners and braziers either side, crossed blades over the gate.
			for side in [-1.0, 1.0]:
				var post: Vector2 = at + Vector2(side * 140, 0)
				draw_rect(Rect2(post.x - 4, post.y - 200, 8, 200), Style.MARBLE)
				var wave := sin(_t * 2.4 + side) * 6.0
				_poly([post + Vector2(0, -196), post + Vector2(side * 46, -190), post + Vector2(side * 46 + wave, -96), post + Vector2(side * 23 + wave, -114), post + Vector2(0, -92)], Style.PINK.darkened(0.25))
				draw_circle(post + Vector2(side * 23, -154), 9.0, Style.LIGHT)
				_flame(post + Vector2(0, -204), Style.PINK, _heat.get("ffa", 0.0))
				draw_line(at + Vector2(side * 30, -262), at + Vector2(-side * 30, -214), Style.LIGHT, 7.0)
				draw_line(at + Vector2(-side * 34, -228), at + Vector2(-side * 16, -210), Style.PINK, 7.0)
		"class":
			# Crystals of the four colours circling the arch.
			var colours := [Style.CYAN, Style.PINK, Style.MARBLE, Style.LIGHT]
			for i in 4:
				var a := _t * 0.7 + i * TAU / 4.0
				_gem(at + Vector2(cos(a) * 134.0, -100.0 + sin(a) * 34.0), 18.0, colours[i])
		"menu":
			# Loose pages drifting up out of the Archive.
			for i in 7:
				var k := fposmod(_t * 0.09 + i / 7.0, 1.0)
				var p: Vector2 = at + Vector2(sin(k * 9.0 + i * 2.0) * (60.0 + i * 12.0), -40.0 - k * 220.0)
				var w := 8.0 + 14.0 * absf(sin(_t * 2.0 + i))
				draw_rect(Rect2((p - Vector2(w * 0.5, 9)).snappedf(3.0), Vector2(w, 18)), Color(Style.LIGHT, 1.0 - k))
				draw_rect(Rect2((p - Vector2(w * 0.3, 3)).snappedf(3.0), Vector2(w * 0.6, 3)), Color(Style.CYAN, 1.0 - k))
			for side in [-1.0, 1.0]:
				# Stacks of tablets at the foot of each column.
				for i in 4: draw_rect(Rect2(at.x + side * 128 - 22 + (i % 2) * 6, at.y - 14 - i * 14, 40, 11), Style.MARBLE.darkened(0.12 * (i % 3)))

## The landing: a turning mosaic under your feet and a broken column at each end.
func _landing(at: Vector2) -> void:
	for i in 16:
		var a := _t * 0.25 + i * TAU / 16.0
		draw_rect(Rect2((at + Vector2(cos(a) * 120.0, 22.0 + sin(a) * 12.0)).snappedf(3.0), Vector2(9, 6)), Style.CYAN if i % 2 else Style.PINK)
	for side in [-1.0, 1.0]:
		var foot := at + Vector2(side * 270.0, 2.0)    # sunk a touch, so they never hover
		var tall := 120.0 if side < 0.0 else 70.0
		_column(foot, tall)
		_gem(foot + Vector2(0, -tall - 44 + sin(_t * 1.3 + side) * 8.0), 20.0, Style.CYAN if side < 0.0 else Style.PINK)

func _draw() -> void:
	# Clouds far below and drifting between the islands.
	for i in 7:
		var x := fposmod(i * 670.0 + _t * (9.0 + i % 3 * 5.0), 4700.0) - 2350.0
		_bank(Vector2(x, 860 + (i % 3) * 70), 620.0, Color(Style.MARBLE, 0.28))
	for i in 4:
		var x := fposmod(i * 1180.0 - _t * (7.0 + i * 3.0), 4700.0) - 2350.0
		_bank(Vector2(x, -520 + (i * 370) % 1000), 260.0, Color(Style.LIGHT, 0.14))
	# A rock under everything that can be stood on.
	_island(Vector2(0, 520), 600.0, 210.0)
	_landing(Vector2(0, 480))
	for v in venues:
		var at := Vector2(v.x, v.y)
		if v.id == "range":
			_shrine(at)
			continue
		var pool: bool = v.id == "skin"
		if pool: _grotto(at)
		# The pool's rock starts below its water.
		_island(at + Vector2(0, 148.0 if pool else 30.0), 440.0 if pool else 430.0 if v.id == "teams" else 320.0 if v.id == "ffa" else 290.0, 120.0)
		var gate: bool = v.id in ["ffa", "teams"]
		if v.id == "teams": _temple(at)
		elif not pool:
			_arch(at, Style.PINK if gate else Style.CYAN, 220.0 if gate else 170.0)
			_flair(v.id, at)
