class_name LairArt extends Node2D
## The hidden room under the sky garden: dark steel, a supercomputer with a level turning in its hologram, server racks,
## a reactor and a lift. Drawn on the 6 px grid in the same few colours as everything else.
const ROOM := Rect2(-1100, -460, 2200, 760)      # its floor is at y 300
const DESK := Vector2(330, 300)
const LIFT := Vector2(-760, 300)
const STEEL := Color("1b1140")
const DEEP := Color("0c0620")
const PANEL := Color("281a58")
var _t := 0.0
var _pen: CanvasItem = self    # what _r draws on
var _rack := Node2D.new()      # the far racks, see-through while someone looks behind them
var lovers := Lovers.new()

func _ready() -> void:
	lovers.position = Vector2(894, 300)
	add_child(lovers)
	_rack.draw.connect(func():
		_pen = _rack
		_racks(760.0, 3)
		_pen = self)
	add_child(_rack)
	add_child(lovers.bubble)
var busy := 0.0                # 0 to 1 while somebody stands at the computer
var level: Dictionary = {}     # the map in the hologram

func _process(dt: float) -> void:
	_t += dt
	_rack.modulate.a = move_toward(_rack.modulate.a, 0.14 if lovers.found else 1.0, dt * 3.5)
	_rack.queue_redraw()
	queue_redraw()

func _r(x: float, y: float, w: float, h: float, c: Color) -> void: _pen.draw_rect(Rect2(x, y, w, h), c)

func _draw() -> void:
	# Solid rock all round, so nothing of the sky shows.
	_r(-5000, -4000, 10000, 8000, DEEP)
	for i in 60:
		var p := Vector2(fposmod(sin(i * 91.7) * 4001.0, 3600.0) - 1800.0, fposmod(sin(i * 47.3) * 3001.0, 2200.0) - 1200.0)
		if not ROOM.grow(40.0).has_point(p): _r(snappedf(p.x, 6), snappedf(p.y, 6), 36 + i % 4 * 18, 6, Color(PANEL, 0.35))
	# Back wall: plates, seams and a slow band of light passing over them.
	draw_rect(ROOM, STEEL)
	var sweep := fposmod(_t * 160.0, 3200.0) - 1600.0
	for x in range(-1100, 1100, 110):
		var lit := clampf(1.0 - absf(x + 55 - sweep) / 260.0, 0.0, 1.0)
		for y in range(-460, 300, 190):
			_r(x + 3, y + 3, 104, 184, STEEL.lerp(PANEL, 0.35 + lit * 0.4))
			for c in [Vector2(12, 12), Vector2(92, 12), Vector2(12, 172), Vector2(92, 172)]: _r(x + c.x, y + c.y, 6, 6, Color(Style.MARBLE, 0.12))
	_tubes()
	_racks(-610.0, 4)
	_reactor(Vector2(-150, 300))
	_computer()
	_lift()
	_floor()

func _tubes() -> void:
	# Neon strips under the ceiling, and cables sagging from the racks to the computer.
	for i in 4:
		var x := -900.0 + i * 520.0
		var on := 0.75 + 0.25 * sin(_t * 1.3 + i * 2.0)
		if i == 2 and int(_t * 9.0) % 47 in [0, 2]: on = 0.2      # one of them flickers
		var c := Style.PINK if i % 2 else Style.CYAN
		_r(x, -432, 300, 8, Color(c, on))
		for j in 5: _r(x - j * 8, -424 + j * 14, 300 + j * 16, 14, Color(c, 0.045 * on * (1.0 - j / 5.0)))
	for k in 4:
		var from := Vector2(-200 + k * 16, -460)
		var to := Vector2(120, -170 + k * 16)
		var last := from
		for i in range(1, 17):
			var u := i / 16.0
			var p := from.lerp(to, u) + Vector2(0, sin(u * PI) * (120.0 + k * 22.0))
			draw_line(last, p, PANEL.lightened(0.12), 6.0)
			last = p
		var u := fposmod(_t * 0.35 + k * 0.27, 1.0)
		_r(from.lerp(to, u).x - 6, from.lerp(to, u).y + sin(u * PI) * (120.0 + k * 22.0) - 3, 12, 6, [Style.CYAN, Style.PINK, Style.LIGHT, Style.CYAN][k])

func _racks(x: float, n: int) -> void:
	for i in n:
		var at := x + i * 92.0
		_r(at, -60, 84, 360, DEEP)
		_r(at, -60, 84, 6, Color(Style.MARBLE, 0.5))
		for row in 13:
			_r(at + 6, -46 + row * 26, 72, 20, PANEL)
			for l in 6:
				var seed_ := i * 131 + row * 17 + l * 7 + int(x)
				var blink := sin(_t * (1.5 + seed_ % 5) + seed_) > 0.2 - busy
				if blink: _r(at + 12 + l * 11, -39 + row * 26, 6, 6, [Style.CYAN, Style.PINK, Style.CYAN, Color("7dffa8")][seed_ % 4])

func _reactor(foot: Vector2) -> void:
	_r(foot.x - 66, foot.y - 330, 132, 330, DEEP)
	_r(foot.x - 48, foot.y - 300, 96, 264, Color("12305a"))
	for i in 22:
		var y := foot.y - 42.0 - i * 12.0
		var w := 14.0 + 26.0 * absf(sin(_t * 1.6 + i * 0.42))
		_r(snappedf(foot.x - w, 3), y, snappedf(w * 2.0, 3), 6, Color(Style.CYAN.lerp(Style.PINK, i / 22.0), 0.55 + 0.35 * sin(_t * 3.0 + i)))
	for y in [-330.0, -36.0]:
		_r(foot.x - 78, foot.y + y, 156, 36, Style.MARBLE)
		_r(foot.x - 78, foot.y + y, 156, 8, Style.LIGHT)

func _computer() -> void:
	var at := DESK
	# A wall of screens round one big one.
	_r(at.x - 270, -330, 540, 420, DEEP)
	draw_rect(Rect2(at.x - 270, -330, 540, 420), Color(Style.CYAN, 0.5 + 0.3 * busy), false, 6.0)
	var side := 0
	for s in [-1.0, 1.0]:
		for i in 3:
			var r := Rect2(at.x + (s * 222.0) - 36.0, -306 + i * 126.0, 72, 108)
			draw_rect(r, Color("0f2a4a"))
			side += 1
			for l in 8:
				var w := 12.0 + 42.0 * absf(sin(floorf(_t * 3.0 + l + side * 3) * 12.9))
				_r(r.position.x + 9, r.position.y + 9 + l * 12, w, 5, Color([Style.CYAN, Style.PINK, Style.MARBLE][side % 3], 0.65))
	var big := Rect2(at.x - 168, -306, 336, 234)
	draw_rect(big, Color("0a1c3c"))
	for y in range(int(big.position.y), int(big.end.y), 12): _r(big.position.x, y, big.size.x, 3, Color(Style.CYAN, 0.05))
	_map(big.grow(-16.0))
	var line := big.position.y + fposmod(_t * 70.0, big.size.y)
	_r(big.position.x, line, big.size.x, 4, Color(Style.CYAN, 0.3))
	# Two traces running underneath, livelier while someone is at the keys.
	for k in 2:
		for i in 56:
			var y := sin(i * (0.35 + k * 0.17) + _t * (3.0 + k * 2.0)) * sin(i * 0.11 - _t) * (20.0 + busy * 22.0)
			_r(at.x - 168 + i * 6, snappedf(12.0 + y, 3), 6, 5, Color(Style.CYAN if k == 0 else Style.PINK, 0.7))
	# The desk, its keys, and a chair nobody has ever sat in.
	_r(at.x - 210, 216, 420, 24, Style.MARBLE)
	_r(at.x - 210, 216, 420, 7, Style.LIGHT)
	for s in [-1.0, 1.0]: _r(at.x + s * 180 - 15, 240, 30, 60, PANEL.lightened(0.1))
	for i in 18: _r(at.x - 108 + i * 12, 205, 8, 8, Style.PINK if sin(_t * 5.0 + i * 2.1) > 0.75 - busy * 0.5 else Color(Style.CYAN, 0.6))
	# The glow it throws on the floor.
	for i in 5: _r(at.x - 260 + i * 26, 294 - i * 8, 520 - i * 52, 8, Color(Style.CYAN, (0.05 + 0.05 * busy)))

## One of the maps, small, on the big screen: a different one every few seconds.
func _map(on: Rect2) -> void:
	var all := Content.arena_data()
	if all.is_empty(): return
	level = all[int(_t / 5.0) % all.size()]
	var b: Rect2 = level.bounds
	var k := minf(on.size.x / b.size.x, on.size.y / b.size.y)
	var shown := clampf(fposmod(_t, 5.0) * 1.6, 0.0, 1.0)
	var place := func(r: Rect2) -> Rect2: return Rect2(on.get_center() + (r.position - b.get_center()) * k, r.size * k)
	for o in level.blocks:
		var r: Rect2 = place.call(o.rect)
		if (r.position.x - on.position.x) / on.size.x > shown: continue
		draw_rect(r.grow(0.5), Color(Style.CYAN, 0.35))
		draw_rect(r.grow(0.5), Style.CYAN, false, 2.0)
	for o in level.crates:
		var r: Rect2 = place.call(o.rect)
		if (r.position.x - on.position.x) / on.size.x <= shown: draw_rect(r, Style.GOLD, false, 2.0)

func _lift() -> void:
	var at := LIFT
	_r(at.x - 100, -460, 200, 760, DEEP)
	for y in range(-460, 60, 48): _r(at.x - 72, y + fposmod(_t * 20.0, 48.0), 144, 4, Color(Style.PINK, 0.12))
	for s in [-1.0, 1.0]:
		_r(at.x + s * 94 - 6, -460, 12, 760, Style.MARBLE if s < 0.0 else Color("8f7bd0"))
		_r(at.x + s * 60 - 2, -460, 4, 560, Color(Style.MARBLE, 0.4))
	_r(at.x - 88, 88, 176, 12, Style.LIGHT)
	_r(at.x - 88, 100, 176, 194, Color(PANEL, 0.7))
	for i in 3:
		var k := fposmod(_t * 1.2 - i * 0.33, 1.0)
		var y := 260.0 - k * 130.0
		draw_polyline(PackedVector2Array([Vector2(at.x - 24, y + 14), Vector2(at.x, y), Vector2(at.x + 24, y + 14)]), Color(Style.PINK, sin(k * PI) * 0.8), 6.0)

func _floor() -> void:
	_r(-1100, 300, 2200, 400, DEEP)
	_r(-1100, 300, 2200, 60, PANEL)
	_r(-1100, 300, 2200, 7, Style.LIGHT)
	for x in range(-1100, 1100, 44): _r(x, 318, 28, 5, Color(Style.PINK, 0.35 + 0.3 * sin(_t * 2.0 - x * 0.01)))
	_r(-1140, -500, 40, 1200, PANEL)
	_r(1100, -500, 40, 1200, PANEL)
	_r(-1140, -500, 2280, 40, PANEL)
	_r(-1100, -460, 2200, 5, Color(Style.CYAN, 0.5))
