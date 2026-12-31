class_name Garden extends Node2D
## Everything in the lobby that moves: the Mirror Pool and its stream, the temple, the pagoda, flames, vines and pages.
## The lobby is a ring. Whatever is drawn here goes at its nearest spot to the camera, and Ruins lays the stonework.
var venues: Array = []         # the Hub's venue list
var sim: Sim                   # so the braziers can notice who is standing by them
var cam: Camera2D
var _laps: Array[Ruins] = []
var _heat := {}                # gate id -> how many players stand there, eased
var _t := 0.0
const POOL := 1.5              # the Mirror Pool is drawn at its original size, then scaled by this
var pool_at := Vector2.ZERO
var _pool := Node2D.new()
const LAP := 6060.0            # once round the lobby
const MIDDLE := 1530.0         # halfway along the lap as it is laid out
var _whirr := Cascade.new("observatory", -20.0, 800.0)      # the observatory's motor
const ANGEL := 1.85            # how large the angel stands
const ANGEL_AT := Vector2(-404, 0)      # her feet, from the middle of the pool
const CHEER := -20.0           # dB, right at a gate: about as loud as the music
var _halo: ColorRect
var _angel := Angel.new()
var people := func() -> Array: return []      # where those playing here are
var _cascade := Cascade.new()
# Behind the two gates somebody is always cheering.
var _crowds := {"ffa": Cascade.new("cheer_ffa", CHEER, 800.0), "teams": Cascade.new("cheer_temple", CHEER, 800.0)}

## The copy of a place that is closest to another.
static func nearest(x: float, to: float) -> float: return x + LAP * roundf((to - x) / LAP)

func _by_cam(x: float) -> float: return nearest(x, cam.position.x if cam != null else MIDDLE)

func _venue(id: String) -> Vector2:
	for v in venues: if v.id == id: return Vector2(v.x, v.y)
	return Vector2.ZERO

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_halo = _quad("halo", Rect2(0, 0, 660, 660), -3)
	for i in 3:
		var r := Ruins.new()
		r.seats = [_venue("ffa"), _venue("menu")]
		add_child(r)
		_laps.append(r)
	_place()
	_pool.scale = Vector2.ONE * POOL
	_angel.scale = Vector2.ONE * ANGEL
	var life := Life.new()
	life.garden = self
	add_child(life)
	add_child(_whirr)
	add_child(_angel)
	add_child(_pool)
	var green := Node2D.new()
	green.draw.connect(_draw_green.bind(green))
	_pool.add_child(green)
	_pool_falls(Vector2.ZERO)
	add_child(_cascade)
	for id in _crowds: add_child(_crowds[id])

## A thin stream pours from the angel's vase into the Mirror Pool, and rocks close the water in.
func _pool_falls(at: Vector2) -> void:
	var mouth := (ANGEL_AT + Angel.MOUTH * ANGEL) / POOL
	var x := mouth.x + 6.0
	_quad("waterfall", Rect2(x - 12.0, mouth.y - 2.0, 24.0, at.y + 12.0 - mouth.y), 0, _pool).material.set_shader_parameter("cells", (Vector2(4, 27) * POOL).round())
	var spray: ColorRect = _quad("mist", Rect2(x - 46.0, at.y - 60.0, 110.0, 64.0), 3, _pool)
	spray.material.set_shader_parameter("cells", (Vector2(25, 15) * POOL).round())
	spray.material.set_shader_parameter("thickness", 0.5)
	var rim := Node2D.new()
	rim.z_index = 5                  # in front of the water
	rim.draw.connect(_draw_rim.bind(rim, at))
	_pool.add_child(rim)

## One boulder: dark body, lit left shoulder.
func _boulder(on: Node2D, at: Vector2, w: float, h: float) -> void:
	var p := func(u: float, v: float) -> Vector2: return (at + Vector2(u * w, v * h)).round()
	on.draw_colored_polygon(PackedVector2Array([p.call(-0.5, 0.15), p.call(-0.34, -0.38), p.call(0.08, -0.5), p.call(0.42, -0.24), p.call(0.5, 0.2), p.call(0.22, 0.5), p.call(-0.28, 0.46)]), Style.ROCK)
	on.draw_colored_polygon(PackedVector2Array([p.call(-0.5, 0.15), p.call(-0.34, -0.38), p.call(0.08, -0.5), p.call(-0.08, -0.05)]), Style.ROCK_LIT)
	on.draw_line(p.call(-0.34, -0.38), p.call(0.08, -0.5), Color(Style.MARBLE, 0.8), 4.0)

func _draw_rim(on: Node2D, at: Vector2) -> void:
	# Down both ends of the pool, then along the bottom, overlapping so no water shows through.
	for side in [-1.0, 1.0]:
		for r in [[232.0, -2.0, 62.0, 52.0], [240.0, 44.0, 56.0, 62.0], [222.0, 96.0, 70.0, 62.0], [190.0, 134.0, 78.0, 54.0]]:
			_boulder(on, at + Vector2(side * r[0], r[1]), r[2], r[3])
	for i in 7:
		_boulder(on, at + Vector2(-150.0 + i * 50.0, 148.0 + sin(i * 2.3) * 7.0), 72.0, 42.0 + sin(i * 4.1) * 8.0)
	# Moss along the tops of some of the rocks, and water lilies.
	for side in [-1.0, 1.0]:
		Moss.flower(on, at + Vector2(side * 222.0, -26.0), 8.0, Style.PINK if side > 0.0 else Style.LIGHT)
	for r in [[-232.0, -2.0, 62.0, 52.0, 0.75], [232.0, -2.0, 62.0, 52.0, 0.6], [-222.0, 96.0, 70.0, 62.0, 0.5], [240.0, 44.0, 56.0, 62.0, 0.65], [190.0, 134.0, 78.0, 54.0, 0.5], [-100.0, 145.0, 72.0, 40.0, 0.6], [50.0, 147.0, 72.0, 44.0, 0.45]]:
		var o := at + Vector2(r[0], r[1])
		Moss.creep(on, [o + Vector2(-0.5 * r[2], 0.12 * r[3]), o + Vector2(-0.34 * r[2], -0.38 * r[3]), o + Vector2(0.08 * r[2], -0.5 * r[3]), o + Vector2(0.42 * r[2], -0.24 * r[3])], 16.0, r[4], r[0])
	for l in [[-128.0, 15.0], [118.0, 13.0], [166.0, 17.0]]:
		var p := at + Vector2(l[0], 3.0)
		on.draw_rect(Rect2(p.x - l[1], p.y - 1.0, l[1] * 2.0, 4.0), Moss.MID)
		on.draw_rect(Rect2(p.x - l[1] + 3.0, p.y - 2.0, l[1] * 1.2, 2.0), Moss.PALE)
		if l[1] > 14.0: Moss.flower(on, p + Vector2(2, -6), 6.5, Style.PINK.lightened(0.2))

## What has grown over the stones: moss on the arch and wall, and blossom climbing about it.
func _draw_green(on: Node2D) -> void:
	var outer: PackedVector2Array = _arch_edges(Vector2.ZERO)[1]
	var inner: PackedVector2Array = _arch_edges(Vector2.ZERO)[0]
	# It took hold on the shadier left shoulder of the arch and thins out towards the right.
	Moss.creep(on, Array(outer.slice(2, 11)), 26.0, 0.62, 11.0)
	Moss.creep(on, Array(outer.slice(10, 17)), 18.0, 0.42, 23.0)
	Moss.creep(on, Array(inner.slice(4, 9)), 12.0, 0.4, 37.0)
	# Along the tops of the broken wall.
	Moss.creep(on, [Vector2(-300, -428), Vector2(212, -428)], 24.0, 0.45, 51.0)
	Moss.creep(on, [Vector2(212, -374), Vector2(264, -374)], 16.0, 0.6, 64.0)
	Moss.creep(on, [Vector2(264, -320), Vector2(318, -320)], 14.0, 0.5, 72.0)
	# At the foot of the wall.
	for x in [286.0, 322.0, 350.0, -404.0, -372.0]: Moss.leaves(on, Vector2(x, -5), 9.0, x)
	# Sprays of blossom.
	var hues := [Style.PINK, Style.LIGHT, Style.PINK.lightened(0.25), Color("b9a2ff")]
	var spots := [[196, -300, 9], [214, -282, 7], [190, -276, 6], [226, -308, 7], [208, -260, 6], [274, -190, 8], [292, -176, 6], [270, -168, 6], [262, -120, 7], [280, -104, 6], [-40, -372, 8], [-22, -358, 6], [-58, -360, 6],
			[-6, -374, 6], [96, -344, 8], [114, -332, 6], [84, -330, 5], [-140, -352, 8], [-156, -338, 6], [-122, -340, 6], [330, -16, 7], [312, -12, 6], [-390, -14, 7]]
	for f in spots:
		Moss.leaves(on, Vector2(f[0], f[1]) + Vector2(3, 5), f[2] * 1.3, f[0])
	for i in spots.size(): Moss.flower(on, Vector2(spots[i][0], spots[i][1]), spots[i][2], hues[i % 4], i * 1.3)


func _quad(shader: String, r: Rect2, z: int, on: Node2D = self) -> ColorRect:
	var w := ColorRect.new()
	w.position = r.position
	w.size = r.size
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.material = ShaderMaterial.new()
	w.material.shader = load("res://shaders/%s.gdshader" % shader)
	w.z_index = z
	on.add_child(w)
	return w

func _place() -> void:
	var lap := roundf(((cam.position.x if cam != null else MIDDLE) - MIDDLE) / LAP)
	for i in 3: _laps[i].position.x = (lap + i - 1) * LAP
	_pool.position = Vector2(_by_cam(pool_at.x), pool_at.y)
	_angel.position = _pool.position + ANGEL_AT
	_cascade.position = _angel.position + Vector2(Angel.MOUTH.x * ANGEL + 9.0, -60)
	var shrine := _venue("range")
	var tower := _venue("hall")
	_whirr.position = Vector2(_by_cam(tower.x), tower.y - 100.0)
	_halo.position = Vector2(_by_cam(shrine.x), shrine.y - 230.0) - _halo.size * 0.5
	for id in _crowds:
		var gate := _venue(id)
		_crowds[id].position = Vector2(_by_cam(gate.x), gate.y - 60.0)

func _process(dt: float) -> void:
	_t += dt
	_place()
	_cascade.follow(people.call().map(func(at): return Vector2(nearest(at.x, _cascade.position.x), at.y)), dt)
	for c in _crowds.values(): c.follow(people.call().map(func(at): return Vector2(nearest(at.x, c.position.x), at.y)), dt)
	for v in venues:
		var here := 0 if sim == null else sim.fighters.filter(func(f): return f.alive and absf(nearest(f.pos.x, v.x) - v.x) < v.get("reach", 190.0) + 40.0 and f.pos.y <= v.y and f.pos.y > v.y - 230.0).size()
		_heat[v.id] = lerpf(_heat.get(v.id, 0.0), here, 1.0 - exp(-3.0 * dt))
	_whirr.follow(people.call().map(func(at): return Vector2(nearest(at.x, _whirr.position.x), at.y)), dt)
	queue_redraw()

func _poly(points: Array, c: Color) -> void: draw_colored_polygon(PackedVector2Array(points), c)

## The floating rock every part of the garden stands on: a jagged underside, lit from the left.
func _island(at: Vector2, w: float, depth: float) -> void:
	var h := w * 0.5
	var o := at
	_poly([o + Vector2(-h, 0), o + Vector2(h, 0), o + Vector2(h * 0.7, depth * 0.4), o + Vector2(h * 0.15, depth), o + Vector2(-h * 0.25, depth * 0.6), o + Vector2(-h * 0.7, depth * 0.45)], Style.ROCK)
	_poly([o + Vector2(-h, 0), o + Vector2(-h * 0.2, 0), o + Vector2(-h * 0.25, depth * 0.6), o + Vector2(-h * 0.7, depth * 0.45)], Style.ROCK_LIT)
	draw_rect(Rect2(o.x - h, o.y - 4, w, 8), Style.MARBLE)

## A marble column, the same wherever it appears.
func _column(foot: Vector2, tall: float) -> void:
	draw_rect(Rect2(foot.x - 12, foot.y - tall, 24, tall), Style.MARBLE)
	draw_rect(Rect2(foot.x - 12, foot.y - tall, 6, tall), Style.LIGHT)
	draw_rect(Rect2(foot.x - 18, foot.y - tall - 12, 36, 12), Style.LIGHT)
	draw_rect(Rect2(foot.x - 18, foot.y - 12, 36, 12), Style.LIGHT)

## Marble eaves with a pink edge.
func _roof(mid: Vector2, w: float) -> void:
	var h := w * 0.5
	var edge := [mid + Vector2(-h - 30, -12), mid + Vector2(-h, 8), mid + Vector2(h, 8), mid + Vector2(h + 30, -12)]
	_poly(edge + [mid + Vector2(h * 0.55, -30), mid + Vector2(-h * 0.55, -30)], Style.MARBLE)
	draw_polyline(PackedVector2Array(edge), Style.PINK, 6.0)

## The shrine itself: a three-tier pagoda on its island, standing behind the practice deck.
func _shrine(at: Vector2) -> void:
	_island(at + Vector2(0, 4), 560.0, 120.0)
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

## The observatory that holds the Hall of Records: a round marble tower under a dome, its telescope following the sky.
## The three lamps by the door light up for whoever stands there.
func _observatory(at: Vector2) -> void:
	var k: float = clampf(_heat.get("hall", 0.0), 0.0, 1.0)
	var stone := Style.MARBLE.lerp(Style.ROCK_LIT, 0.45)
	var hub := at + Vector2(0, -214)
	# The telescope comes out through the slit in the dome.
	var aim := Vector2.from_angle(-1.05 + 0.16 * sin(_t * 0.25))
	var side := aim.orthogonal()
	_poly([hub + side * 17.0, hub + side * 17.0 + aim * 178.0, hub - side * 17.0 + aim * 178.0, hub - side * 17.0], Style.MARBLE)
	_poly([hub + aim * 172.0 + side * 23.0, hub + aim * 196.0 + side * 23.0, hub + aim * 196.0 - side * 23.0, hub + aim * 172.0 - side * 23.0], Style.LIGHT)
	draw_circle(hub + aim * 200.0, 9.0 + 4.0 * k, Color(Style.CYAN, 0.55 + 0.4 * k))
	var dome := []
	for i in 17: dome.append(hub + Vector2(-cos(i * PI / 16.0) * 128.0, -sin(i * PI / 16.0) * 122.0))
	_poly(dome, Style.ROCK_LIT.lerp(Style.PINK, 0.18))
	_poly(dome.slice(0, 7) + [hub + Vector2(-20, 0)], Style.ROCK_LIT.lerp(Style.LIGHT, 0.3))
	for a in [0.32, 0.68, 2.25, 2.75]: draw_line(hub + Vector2(-cos(a) * 128.0, 0) * 0.98, hub + Vector2(-cos(a) * 60.0, -sin(1.2) * 122.0), Color(Style.INK, 0.35), 3.0)
	_poly([hub + aim * 40.0 + side * 25.0, hub + aim * 121.0 + side * 25.0, hub + aim * 121.0 - side * 25.0, hub + aim * 40.0 - side * 25.0], Style.INK)
	_poly([hub + aim * 40.0 + side * 17.0, hub + aim * 124.0 + side * 17.0, hub + aim * 124.0 - side * 17.0, hub + aim * 40.0 - side * 17.0], Style.MARBLE)
	draw_polyline(PackedVector2Array(dome), Style.LIGHT, 5.0)
	# The drum, its cornice, and columns either side of the door.
	draw_rect(Rect2(at.x - 122, at.y - 200, 244, 200), stone)
	draw_rect(Rect2(at.x - 122, at.y - 200, 30, 200), stone.lerp(Style.LIGHT, 0.3))
	draw_rect(Rect2(at.x + 86, at.y - 200, 36, 200), stone.darkened(0.28))
	draw_rect(Rect2(at.x - 142, at.y - 220, 284, 20), Style.MARBLE)
	draw_rect(Rect2(at.x - 142, at.y - 220, 284, 6), Style.LIGHT)
	draw_rect(Rect2(at.x - 142, at.y - 200, 284, 5), Style.CYAN)
	var door := [at + Vector2(-42, 0), at + Vector2(-42, -92)]
	for i in 9: door.append(at + Vector2(-cos(i * PI / 8.0) * 42.0, -92.0 - sin(i * PI / 8.0) * 42.0))
	door.append(at + Vector2(42, 0))
	_poly(door, Style.INK.lerp(Style.CYAN, 0.2 + 0.4 * k + 0.04 * sin(_t * 2.0)))
	draw_polyline(PackedVector2Array(door), Style.LIGHT, 7.0)
	for i in 3: draw_rect(Rect2(at.x - 27 + i * 21, at.y - 172, 12, 12), Style.GOLD if k * 3.0 > i + 0.3 else Style.GOLD.darkened(0.6))
	# A rising line in each window: what is kept inside.
	for s in [-1.0, 1.0]:
		var w := Rect2(at.x + s * 82.0 - 18, at.y - 142, 36, 62)
		draw_rect(w, Style.INK)
		for i in 4: draw_rect(Rect2(w.position.x + 5 + i * 7, w.end.y - 6 - (12 + i * 11), 5, 12 + i * 11), Color(Style.CYAN if s < 0.0 else Style.PINK, 0.65 + 0.3 * k))
		draw_rect(w, Style.LIGHT, false, 3.0)
	draw_rect(Rect2(at.x - 150, at.y - 8, 300, 10), Style.LIGHT)

## A seam in the floor with a light under it. Easy to walk past; it opens a little for whoever stops on it.
func _hatch(at: Vector2) -> void:
	var k: float = clampf(_heat.get("lair", 0.0), 0.0, 1.0)
	var w := 66.0
	draw_rect(Rect2(at.x - w, at.y - 1, w * 2.0, 10), Style.INK)
	draw_rect(Rect2(at.x - w, at.y + 2, w * 2.0, 5), Color(Style.CYAN, 0.18 + 0.1 * sin(_t * 2.0) + 0.6 * k))
	var gap := roundf(k * 5.0) * 6.0
	for s in [-1.0, 1.0]:
		var from := at.x + gap if s > 0.0 else at.x - w - gap * 0.4
		draw_rect(Rect2(from, at.y - 3, w - gap * 0.6, 6), Style.MARBLE)
	for i in 6: draw_rect(Rect2(at.x - gap - i * 3, at.y - 10 - i * 12, (gap + i * 3) * 2.0, 12), Color(Style.CYAN, k * 0.16 * (1.0 - i / 6.0)))

## The cave that holds the Mirror Pool. Everything sits above the water, so the pool reflects it.
const STEPS := 18

## The arch of stones round the hollow: its inner edge and its outer one.
func _arch_edges(at: Vector2) -> Array:
	var mid := at + Vector2(0, -6)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in STEPS + 1:
		var a := PI + i * PI / STEPS
		# Fixed lumps, so the rock does not crawl.
		var lump := sin(i * 2.7) * 0.5 + sin(i * 5.3 + 1.0) * 0.5
		var dir := Vector2(cos(a), sin(a))
		inner.append(mid + dir * Vector2(222.0 + lump * 12.0, 262.0 + lump * 20.0))
		outer.append(mid + dir * Vector2(258.0 + lump * 10.0, 300.0 + lump * 14.0))
	return [inner, outer]

func _grotto(at: Vector2) -> void:
	var edges := _arch_edges(at)
	var inner: PackedVector2Array = edges[0]
	var outer: PackedVector2Array = edges[1]
	# The dim hollow, framed by the arch stones it was cut through.
	draw_colored_polygon(inner, Color(Style.INK, 0.9))
	for i in STEPS:
		var c := Style.ROCK_LIT.lerp(Style.MARBLE, 0.35 if i % 2 else 0.18).darkened(0.0 if i < 9 else 0.18)
		_poly([outer[i], outer[i + 1], inner[i + 1], inner[i]], c)
		draw_line(outer[i], inner[i], Style.ROCK.darkened(0.3), 3.0)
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
	for i in [6, 13]:
		var from := inner[i]
		for k in 6:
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
	# A low plinth under it all.
	draw_rect(Rect2(at.x - 196, at.y - 6, 392, 8), Style.LIGHT)

## A pixel flame: out until someone stands there, and bigger with each player who does.
func _flame(foot: Vector2, c: Color, players := 0.0) -> void:
	draw_rect(Rect2(foot.x - 10, foot.y - 4, 20, 8), Style.MARBLE)
	if players < 0.03: return
	var big := 1.17 * (minf(players, 1.0) + maxf(players - 1.0, 0.0) * 0.5)
	draw_circle(foot + Vector2(0, -12 * big), 22.0 * big, Hdr.wash(Color(c, 0.14 + 0.03 * players)))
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
			# Banners between the columns, a brazier on the inner two, crossed blades over the gate.
			for side in [-1.0, 1.0]:
				var wave := sin(_t * 2.4 + side) * 5.0
				var top: Vector2 = at + Vector2(side * 260.0, -262.0)
				draw_rect(Rect2(top.x - 40, top.y - 6, 80, 7), Style.LIGHT)
				_poly([top + Vector2(-32, 0), top + Vector2(32, 0), top + Vector2(32 + wave, 118), top + Vector2(wave, 96), top + Vector2(-32 + wave, 118)], Style.PINK.darkened(0.25))
				draw_circle(top + Vector2(wave * 0.4, 44), 13.0, Style.LIGHT)
				_flame(at + Vector2(side * 190.0, -330.0), Style.PINK, _heat.get("ffa", 0.0))
				draw_line(at + Vector2(side * 44, -352), at + Vector2(-side * 44, -284), Style.LIGHT, 8.0)
				draw_line(at + Vector2(-side * 50, -300), at + Vector2(-side * 28, -276), Style.PINK, 8.0)
			draw_circle(at + Vector2(0, -80), 90.0, Hdr.wash(Color(Style.PINK, 0.07 + 0.03 * sin(_t * 2.0))))
		"menu":
			# Loose pages drifting up out of the Archive.
			for i in 7:
				var k := fposmod(_t * 0.09 + i / 7.0, 1.0)
				var p: Vector2 = at + Vector2(sin(k * 9.0 + i * 2.0) * (70.0 + i * 12.0), -90.0 - k * 260.0)
				var w := 8.0 + 14.0 * absf(sin(_t * 2.0 + i))
				draw_rect(Rect2((p - Vector2(w * 0.5, 9)).snappedf(3.0), Vector2(w, 18)), Color(Style.LIGHT, 1.0 - k))
				draw_rect(Rect2((p - Vector2(w * 0.3, 3)).snappedf(3.0), Vector2(w * 0.6, 3)), Color(Style.CYAN, 1.0 - k))


## Vines down the broken wall beside the pool, as in the hollow itself.
func _vine(from: Vector2, links: int) -> void:
	for k in links:
		var p := from + Vector2(sin(_t * 0.7 + links + k * 0.35) * k * 0.6, k * 19.0)
		draw_rect(Rect2(p.snappedf(4.0), Vector2(8, 18)), Color("3fbf9f") if k % 3 else Color("7ff0c0"))
		if k % 4 == 2: draw_rect(Rect2((p + Vector2(8 if k % 8 == 2 else -10, 4)).snappedf(4.0), Vector2(10, 8)), Color("7ff0c0"))
		if k % 5 == 4: Moss.leaves(self, p + Vector2(4, 8), 11.0, k + from.x)
		if k == links - 1:
			Moss.leaves(self, p + Vector2(4, 20), 13.0, from.x)
			Moss.flower(self, p + Vector2(4, 20), 10.0, Style.PINK if links % 2 else Style.LIGHT, links)

func _draw() -> void:
	var pool := Vector2(_by_cam(pool_at.x), pool_at.y)
	for v in [[-150.0, -636.0, 5], [360.0, -540.0, 13], [448.0, -470.0, 8], [690.0, -590.0, 6]]: _vine(pool + Vector2(v[0], v[1]), v[2])
	draw_set_transform(pool, 0.0, Vector2.ONE * POOL)
	_grotto(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	for v in venues:
		var at := Vector2(_by_cam(v.x), v.y)
		match v.id:
			"range": _shrine(at)
			"lair": _hatch(at)
			"hall": _observatory(at)
			"teams":
				draw_set_transform(at, 0.0, Vector2.ONE * 1.3)
				_temple(Vector2.ZERO)
				draw_set_transform(Vector2.ZERO)
			"ffa", "menu": _flair(v.id, at)
