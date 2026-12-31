@tool
class_name ArenaScenery extends Node2D
## Painted surroundings for one map, in place of the city skyline: something behind the fight and, on some maps, in front.
@export_enum("stream", "sky", "factory", "storm", "belt", "sea", "garden", "lawn", "desert", "reef", "office") var kind := "sky"
## Stream and sea: how high the water stands. Fighters sink behind it.
@export var water := 615.0
var _t := 0.0
var _back := Node2D.new()
var _front := Node2D.new()
var _view := Rect2(-1e6, -1e6, 2e6, 2e6)      # the part of the world on screen, with some to spare
const WIDE := 3400.0

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_child(_back)
	add_child(_front)
	_back.z_index = -5
	_front.z_index = 4
	_back.modulate = Color(0.55, 0.55, 0.62)      # dim enough for bullets to stand out
	_back.draw.connect(_draw_back)
	_front.draw.connect(_draw_front)
	if kind == "stream":
		var fall := ColorRect.new()
		fall.position = Vector2(-560, -640)
		fall.size = Vector2(1500, 1330)
		fall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fall.material = ShaderMaterial.new()
		fall.material.shader = load("res://shaders/waterfall.gdshader")
		fall.material.set_shader_parameter("cells", Vector2(150, 133))
		fall.material.set_shader_parameter("deep", Color(0.16, 0.17, 0.48, 1.0))
		fall.material.set_shader_parameter("light", Color(0.32, 0.5, 0.82))
		_back.add_child(fall)

func _process(dt: float) -> void:
	if Engine.is_editor_hint(): return
	_t += dt
	var cam := get_viewport().get_camera_2d()
	# Far things follow the view, so they seem to move less.
	if cam != null: _back.position = cam.position * {"belt": 0.8, "sky": 0.6, "storm": 0.6, "factory": 0.35, "garden": 0.5, "lawn": 0.0, "desert": 0.55, "reef": 0.35, "office": 0.0}.get(kind, 0.25)
	if cam != null:
		var wide := get_viewport_rect().size / cam.zoom
		_view = Rect2(cam.get_screen_center_position() - wide * 0.5, wide).grow(260.0)
	_back.queue_redraw()
	_front.queue_redraw()

## Whether something behind the fight, this far across, is anywhere on screen.
func _seen(at: Vector2, r: float) -> bool: return _view.grow(r).has_point(at + _back.position)

## Always the same number for the same i, from 0 to 1.
func _r(i: int) -> float: return fposmod(sin(i * 78.233 + 4.1) * 43758.5453, 1.0)

func _along(i: int, speed: float) -> float: return fposmod(_r(i) * WIDE * 2.0 + _t * speed, WIDE * 2.0) - WIDE

func _puff(at: Vector2, s: float, c: Color) -> void:
	for k in [[-1.3, 0.1, 0.62], [-0.5, -0.35, 0.85], [0.45, -0.2, 0.95], [1.3, 0.12, 0.6]]:
		_back.draw_circle(at + Vector2(k[0], k[1]) * s, k[2] * s, c)
	_back.draw_rect(Rect2(at.x - 1.75 * s, at.y, 3.5 * s, 0.7 * s), c)

func _draw_back() -> void:
	match kind:
		"stream": _stream_back()
		"factory": _factory()
		"belt": _belt()
		"sea": _sea_back()
		"garden": _garden()
		"lawn": _lawn()
		"desert": _desert()
		"reef": _reef()
		"office": _office()
		"sky":
			for i in 14: _puff(Vector2(_along(i, 14.0 + 10.0 * _r(i + 50)), lerpf(-900.0, 900.0, _r(i + 20))), lerpf(70.0, 170.0, _r(i + 30)), Color("8f8fc6").lerp(Color("b9b2e0"), _r(i + 60)))
		"storm":
			for i in 18: _puff(Vector2(_along(i, -40.0 - 30.0 * _r(i + 50)), lerpf(-1000.0, -450.0, _r(i + 20))), lerpf(130.0, 260.0, _r(i + 30)), Color(0.16, 0.15, 0.32, 0.75))
			_lightning()

## A storm over open water, with a gap of moonlight.
func _sea_back() -> void:
	for i in 6: _back.draw_circle(Vector2(620, -560), 170.0 + i * 70.0, Hdr.wash(Color(0.75, 0.8, 1.0, 0.05)))
	_back.draw_circle(Vector2(620, -560), 120.0, Hdr.beam(Color("8f95c4")))
	for i in 20: _puff(Vector2(_along(i, 50.0 + 30.0 * _r(i + 50)), lerpf(-1050.0, -420.0, _r(i + 20))), lerpf(120.0, 250.0, _r(i + 30)), Color(0.12, 0.13, 0.27, 0.72))
	_lightning()
	for k in 3: _waves(_back, 60.0 + k * 85.0, 26.0, 0.8 + k * 0.4, Color("1b2950").lightened(0.03 * k), Color("4a68a8", 0.5))

## One band of rough water, from its crest down.
func _waves(on: Node2D, y: float, high: float, fast: float, c: Color, crest: Color) -> void:
	var top := PackedVector2Array()
	for i in 137:
		var x := -WIDE + i * 50.0
		top.append(Vector2(x, y + sin(x * 0.007 + _t * fast) * high + sin(x * 0.019 - _t * fast * 1.7) * high * 0.4))
	var body := top.duplicate()
	body.append_array([Vector2(WIDE, y + 1400.0), Vector2(-WIDE, y + 1400.0)])
	on.draw_colored_polygon(body, c)
	on.draw_polyline(top, crest, 6.0)

## A moonlit garden: rows of clipped hedge going back into the mist.
func _garden() -> void:
	_back.draw_rect(Rect2(-WIDE, -1800, WIDE * 2.0, 3800), Color("0c1230"))
	for i in 70: _back.draw_circle(Vector2(lerpf(-2000.0, 2000.0, _r(i)), lerpf(-1200.0, 100.0, _r(i + 90))), 2.0 + 2.0 * _r(i + 5), Color(0.8, 0.85, 1.0, 0.5))
	for i in 4: _back.draw_circle(Vector2(520, -420), 150.0 + 50.0 * i, Hdr.wash(Color(0.7, 0.8, 1.0, 0.06)))
	_back.draw_circle(Vector2(520, -420), 140.0, Hdr.beam(Color("a9aed6")))
	for row in 3:
		var x: float = -WIDE
		var n := row * 40
		while x < WIDE:
			var w := 160.0 + 260.0 * _r(n)
			_back.draw_rect(Rect2(x, -120.0 + row * 190.0 - 130.0 * _r(n + 9), w, 1800), Color("142a3c").lerp(Color("0f2229"), row * 0.5))
			x += w + 40.0
			n += 1
		_back.draw_rect(Rect2(-WIDE, 60.0 + row * 190.0, WIDE * 2.0, 1800), Color(0.35, 0.5, 0.6, 0.06))

## More sand, far off and out of reach.
func _desert() -> void:
	for i in 4: _back.draw_circle(Vector2(-560, -330), 150.0 + 60.0 * i, Hdr.wash(Color(1.0, 0.7, 0.5, 0.07)))
	_back.draw_circle(Vector2(-560, -330), 140.0, Hdr.beam(Color("f0a878")))
	for row in 3:
		var c := [Color("7a4560"), Color("8f5060"), Color("a86058")][row] as Color
		for i in 9:
			var at := Vector2(-WIDE + (i + _r(i + row * 20)) * 760.0, -40.0 + row * 130.0 - 190.0 * _r(i + row * 31))
			var wide := lerpf(620.0, 1000.0, _r(i + row * 17))
			_back.draw_colored_polygon(PackedVector2Array([at, at + Vector2(wide * 0.5, 210), at + Vector2(wide, 420), at + Vector2(wide, 1900), at + Vector2(-wide, 1900), at + Vector2(-wide, 480)]), c)
			_back.draw_colored_polygon(PackedVector2Array([at, at + Vector2(wide * 0.5, 210), at + Vector2(wide, 420), at + Vector2(wide * 0.2, 420), at + Vector2(-30, 200)]), c.darkened(0.25))
	# Sand on the wind.
	for i in 60: _back.draw_rect(Rect2(_along(i, 260.0 + 200.0 * _r(i + 11)), lerpf(-900.0, 900.0, _r(i + 21)), 26, 4), Color(1.0, 0.85, 0.65, 0.35))

## One long window on the city at night, with the wall round it. The city is far off, so it follows the view.
func _office() -> void:
	var cam := get_viewport().get_camera_2d()
	var far := cam.position.x if cam != null else 0.0
	var pane := Rect2(-1330, -560, 2660, 700)
	_back.draw_polygon(PackedVector2Array([pane.position, Vector2(pane.end.x, pane.position.y), pane.end, Vector2(pane.position.x, pane.end.y)]),
		PackedColorArray([Color("1a1450"), Color("1a1450"), Color("a04a90"), Color("a04a90")]))
	_back.draw_circle(Vector2(620.0 + far * 0.7, -360), 80.0, Hdr.beam(Color("f0d8f0")))
	for row in 3:
		var c := [Color("5a3a86"), Color("3c2a6c"), Color("231a4c")][row] as Color
		var x := -2000.0
		var n := row * 50
		while x < 2000.0:
			var w := 110.0 + 130.0 * _r(n)
			var top := lerpf(-430.0, -120.0, _r(n + 9)) + row * 70.0
			var at := x + far * (0.6 - row * 0.15)
			if at < pane.end.x and at + w > pane.position.x:
				_back.draw_rect(Rect2(at, top, w, pane.end.y - top), c)
				if n % 4 == 0: _back.draw_rect(Rect2(at + w * 0.5 - 3, top - 70, 6, 70), c)
				for i in int(w / 28.0) - 1:
					for k in int((pane.end.y - top) / 34.0):
						var on := _r(n * 31 + i * 7 + k * 13)
						if on > 0.52: _back.draw_rect(Rect2(at + 16 + i * 28.0, top + 16 + k * 34.0, 13, 17), [Color("ffd98a"), Color("7df9ff"), Color("ff9ad8")][int(on * 40.0) % 3].lerp(c, 0.55 - row * 0.15))
			x += w + 14.0
			n += 1
	var wall := Color("35295f")
	for r in [Rect2(-WIDE, -1900, WIDE * 2.0, 1340), Rect2(-WIDE, 140, WIDE * 2.0, 1700), Rect2(-WIDE, -570, WIDE - 1330, 720), Rect2(1330, -570, WIDE - 1330, 720)]: _back.draw_rect(r, wall)
	for i in 7: _back.draw_rect(Rect2(-1330 + i * 443.3 - 9, -560, 18, 700), Color("6a5a9e"))
	_back.draw_rect(Rect2(-1350, -578, 2700, 24), Color("6a5a9e"))
	_back.draw_rect(Rect2(-1370, 134, 2740, 28), Color("8a7ac0"))
	# A skirting board, pinned-up notes, and a clock that keeps real time.
	_back.draw_rect(Rect2(-WIDE, 462, WIDE * 2.0, 38), Color("54458a"))
	for i in 16:
		var at := Vector2(-1290.0 + i * 168.0 + 50.0 * _r(i), 205.0 + 70.0 * _r(i + 4))
		_back.draw_rect(Rect2(at, Vector2(46, 56) if i % 3 else Vector2(90, 60)), [Color("ffd98a"), Color("9adcf0"), Color("f0a8d0"), Color("c8c0f0")][i % 4].darkened(0.25))
		for k in 3: _back.draw_rect(Rect2(at + Vector2(7, 12 + k * 13), Vector2(30, 4)), Color("4a3a72"))
	var now := Time.get_time_dict_from_system()
	var mid := Vector2(0, -635)
	_back.draw_circle(mid, 50.0, Color("8a7ac0"))
	_back.draw_circle(mid, 42.0, Color("f4ecff"))
	_back.draw_line(mid, mid + Vector2.from_angle(TAU * (now.hour % 12 + now.minute / 60.0) / 12.0 - PI * 0.5) * 22.0, Color("2b2444"), 7.0)
	_back.draw_line(mid, mid + Vector2.from_angle(TAU * now.minute / 60.0 - PI * 0.5) * 34.0, Color("2b2444"), 4.0)

## The colour of the water at a height in the world: sunlit at the top, next to nothing far down.
func _water(y: float) -> Color:
	const DEEP := [[-1900.0, Color("2487ab")], [-900.0, Color("1f76a0")], [0.0, Color("165a88")], [700.0, Color("0d3a66")], [1300.0, Color("07204a")], [1900.0, Color("040f2c")], [2700.0, Color("02060f")]]
	for i in range(1, DEEP.size()):
		if y < DEEP[i][0]: return DEEP[i - 1][1].lerp(DEEP[i][1], clampf((y - DEEP[i - 1][0]) / (DEEP[i][0] - DEEP[i - 1][0]), 0.0, 1.0))
	return DEEP[-1][1]

## The edge of a reef, where it drops away into the deep: shafts of sun, two walls of coral, shoals of fish, and below them only the dark.
func _reef() -> void:
	# The picture follows the camera part of the way, but the light goes by how deep it really is.
	var off := _back.position.y
	var at_y := func(y: float) -> Color: return _water(y + off)
	var rows := 40
	for i in rows:
		var y0 := lerpf(-2400.0, 4200.0, i / float(rows)) - off
		var y1 := lerpf(-2400.0, 4200.0, (i + 1) / float(rows)) - off
		var c0: Color = at_y.call(y0)
		var c1: Color = at_y.call(y1)
		_back.draw_polygon(PackedVector2Array([Vector2(-WIDE, y0), Vector2(WIDE, y0), Vector2(WIDE, y1), Vector2(-WIDE, y1)]), PackedColorArray([c0, c0, c1, c1]))
	for i in 9:
		var x := -1700.0 + i * 460.0 + 60.0 * sin(_t * 0.25 + i)
		var wide := lerpf(60.0, 150.0, _r(i + 3))
		var glow := Hdr.wash(Color(0.6, 0.95, 1.0, 0.06 + 0.02 * sin(_t * 0.6 + i * 1.7)))
		_back.draw_polygon(PackedVector2Array([Vector2(x, -1900), Vector2(x + wide, -1900), Vector2(x + wide * 2.2 - 420.0, 1000), Vector2(x - 420.0, 1000)]), PackedColorArray([glow, glow, Color(glow, 0.0), Color(glow, 0.0)]))
	# Two walls a side, stepping in and out as they go down. The far one is paler.
	for row in 2:
		for side in [-1.0, 1.0]:
			var n := 26
			var inner := PackedVector2Array()
			for i in n + 1: inner.append(Vector2(side * (900.0 + row * 330.0 + 130.0 * sin(i * 0.8 + row * 2.0 + side) + 90.0 * (_r(i + row * 40 + int(side) * 9) - 0.5) + 14.0 * i), -260.0 + row * 160.0 + i * 130.0))
			inner[0].x += side * 420.0      # a rounded shoulder
			for i in n:
				# It comes out of the haze from the top down, so there is no edge to it.
				var tone := func(y: float, j: int) -> Color: return at_y.call(y).lerp(Color("4a3f8a") if row else Color("2f5f94"), 0.42 * _lit(y + off) * smoothstep(0.0, 5.0, j))
				var a: Vector2 = inner[i]
				var b: Vector2 = inner[i + 1]
				var ca: Color = tone.call(a.y, i)
				var cb: Color = tone.call(b.y, i + 1)
				_back.draw_polygon(PackedVector2Array([a, Vector2(side * WIDE, a.y), Vector2(side * WIDE, b.y), b]), PackedColorArray([ca, ca, cb, cb]))
			# Things growing on it, fewer and dimmer the deeper it goes.
			for i in 13:
				var at := inner[i] + Vector2(side * 34.0, 10.0)
				var id := i + row * 40 + (20 if side > 0.0 else 0)
				var light := _lit(at.y + off)
				if light < 0.04: break
				if not _seen(at, 330.0): continue
				var under: Color = at_y.call(at.y)
				var hue: Color = [Color("8a3f7c"), Color("a8506a"), Color("5a4a9e"), Color("2f7f8c")][int(_r(id + 21) * 3.99)]
				hue = under.lerp(hue, (0.5 + row * 0.3) * light)
				match i % 3:
					0: _branch(at, -PI * 0.5 - side * 0.7, lerpf(70.0, 120.0, _r(id + 5)), 20.0, 4, hue, id)
					1:
						for k in 5:      # a clump of tubes
							var top := at + Vector2(-side * lerpf(50.0, 150.0, _r(id * 5 + k)), (k - 2) * 34.0 - 40.0)
							_stroke(at + Vector2(side * 30.0, (k - 2) * 26.0), top, 24.0, hue)
							_dot(top, 15.0, hue.lightened(0.15 * light))
					2:
						for k in 4:      # weed, waving
							var line := PackedVector2Array()
							for j in 9: line.append(at + Vector2((k - 1.5) * 30.0 + sin(_t * 1.1 + j * 0.55 + id + k) * j * 5.0, 40.0 - j * 32.0))
							for j in 8: _stroke(line[j], line[j + 1], 13.0, under.lerp(Color("2f8c74"), 0.75 * light))
	_pour()
	for i in 30:
		var way := 1.0 if i % 2 else -1.0
		var speed := way * lerpf(45.0, 130.0, _r(i + 61))
		var at := Vector2(_along(i, speed), lerpf(-900.0, 900.0, pow(_r(i + 71), 1.3)) + 16.0 * sin(_t * 1.3 + i))
		var c: Color = [Color("d98a5a"), Color("d0b050"), Color("c86a9a"), Color("6ab0c8")][i % 4]
		if _seen(at, 80.0): _fish(at, way, lerpf(18.0, 46.0, _r(i + 81) * _r(i + 82)), at_y.call(at.y).lerp(c, _lit(at.y + off)), i)
	# Down in the dark, small things that glow on and off.
	for i in 60:
		var at := Vector2(lerpf(-2300.0, 2300.0, _r(i + 500)) + 30.0 * sin(_t * 0.3 + i), lerpf(500.0, 2900.0, _r(i + 600)) + 20.0 * sin(_t * 0.4 + i * 2.0))
		var dark := 1.0 - _lit(at.y + off)
		if dark < 0.02 or not _seen(at, 12.0): continue
		var beat := 0.5 + 0.5 * sin(_t * lerpf(0.5, 1.3, _r(i + 9)) + i)
		_back.draw_circle(at, 11.0, Hdr.wash(Color(0.4, 0.8, 1.0, 0.10 * dark * beat)))
		_back.draw_circle(at, 3.5, Hdr.beam(Color(0.6, 0.95, 1.0, 0.75 * dark * beat)))

## How much daylight gets down to a height in the world, 1 to 0.
func _lit(y: float) -> float: return 1.0 - smoothstep(0.0, 1700.0, y)

# Hundreds of small shapes, gathered up and drawn in one go: one by one they are most of the work of a frame.
var _points := PackedVector2Array()
var _tints := PackedColorArray()
var _corners := PackedInt32Array()

func _stroke(a: Vector2, b: Vector2, wide: float, c: Color) -> void:
	var off := (b - a).orthogonal().normalized() * wide * 0.5
	var n := _points.size()
	_points.append_array([a + off, b + off, b - off, a - off])
	for i in 4: _tints.append(c)
	_corners.append_array([n, n + 1, n + 2, n, n + 2, n + 3])

func _dot(at: Vector2, r: float, c: Color) -> void:
	var n := _points.size()
	for i in 12:
		_points.append(at + Vector2.from_angle(i * TAU / 12.0) * r)
		_tints.append(c)
		if i > 1: _corners.append_array([n, n + i - 1, n + i])

func _pour() -> void:
	if not _corners.is_empty(): RenderingServer.canvas_item_add_triangle_array(_back.get_canvas_item(), _corners, _points, _tints)
	_points.clear()
	_tints.clear()
	_corners.clear()

func _branch(at: Vector2, angle: float, long: float, thick: float, more: int, c: Color, i: int) -> void:
	var tip := at + Vector2.from_angle(angle + 0.03 * sin(_t * 0.7 + i)) * long
	_stroke(at, tip, thick, c)
	_dot(tip, thick * 0.5, c)
	if more <= 0: return
	for way in [-1.0, 1.0]: _branch(tip, angle + way * lerpf(0.3, 0.6, _r(i + more * 7 + int(way))), long * 0.68, thick * 0.72, more - 1, c, i + 1)

func _fish(at: Vector2, way: float, s: float, c: Color, i: int) -> void:
	var flick := sin(_t * 9.0 + i) * 0.35
	var body := PackedVector2Array()
	for k in 14: body.append(at + Vector2(cos(TAU * k / 14.0) * s * way, sin(TAU * k / 14.0) * s * 0.52))
	_back.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.8 * way, 0) * s, at + Vector2(-1.65 * way, -0.55 + flick) * s, at + Vector2(-1.65 * way, 0.55 + flick) * s]), c.darkened(0.2))
	_back.draw_colored_polygon(PackedVector2Array([at + Vector2(0.25 * way, -0.45) * s, at + Vector2(-0.45 * way, -0.9) * s, at + Vector2(-0.4 * way, -0.38) * s]), c.darkened(0.2))
	_back.draw_colored_polygon(body, c)
	_back.draw_line(at + Vector2(0.1 * way, -0.45) * s, at + Vector2(0.1 * way, 0.45) * s, c.lightened(0.35), s * 0.16)
	_back.draw_circle(at + Vector2(0.58 * way, -0.1) * s, s * 0.12, Color("12062b"))

## Gravel paths seen from above.
func _lawn() -> void:
	_back.draw_rect(Rect2(-WIDE, -2000, WIDE * 2.0, 4000), Color("232a45"))
	for i in 700: _back.draw_circle(Vector2(lerpf(-1500.0, 1500.0, _r(i)), lerpf(-1050.0, 1050.0, _r(i + 900))), 3.0 + 4.0 * _r(i + 5), Color("323b5c") if i % 2 else Color("1a2038"))

func _stream_back() -> void:
	# A cliff with the stream pouring over it.
	var rock := Color("1f1740")
	for side in [Rect2(-WIDE, -560, WIDE - 540, 1500), Rect2(920, -520, WIDE - 920, 1500)]:
		_back.draw_rect(side, rock)
		for i in 60:
			var at := Vector2(side.position.x + _r(i) * side.size.x, side.position.y + 60.0 + _r(i + 70) * 1100.0)
			_back.draw_rect(Rect2(at, Vector2(60.0 + 120.0 * _r(i + 5), 14)), Color("2d2358"))
		_back.draw_rect(Rect2(side.position, Vector2(side.size.x, 26)), Color("2f8a7a"))
		var x: float = side.position.x + 90.0
		var n := 0
		while x < side.end.x - 60.0:
			var h := 150.0 + 130.0 * _r(n + 9)
			for k in 3:
				var y: float = side.position.y - h * k * 0.3
				var w := 70.0 - k * 17.0
				_back.draw_colored_polygon(PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y), Vector2(x, y - h * 0.5)]), Color("174a55"))
			x += 130.0 + 110.0 * _r(n)
			n += 1

func _factory() -> void:
	_back.draw_rect(Rect2(-WIDE, -1600, WIDE * 2.0, 3400), Color("150f26"))
	for i in 12:
		# Tall windows with a furnace glow behind them.
		var x := -2900.0 + i * 500.0
		_back.draw_rect(Rect2(x, -720, 260, 700), Color("5a2440"))
		_back.draw_rect(Rect2(x, -300, 260, 280), Color("a8443e"))
		for k in 4: _back.draw_rect(Rect2(x, -720 + k * 175, 260, 14), Color("150f26"))
		_back.draw_rect(Rect2(x + 122, -720, 14, 700), Color("150f26"))
		_back.draw_rect(Rect2(x - 130, -1600, 40, 3000), Color("241b3d"))
	for g in [[Vector2(-1080, 180), 210.0, 0.35], [Vector2(-770, 330), 130.0, -0.56], [Vector2(980, 150), 240.0, -0.3], [Vector2(640, 330), 140.0, 0.52]]:
		_gear(g[0], g[1], _t * g[2])
	for y in [-830.0, 60.0]:
		_back.draw_rect(Rect2(-WIDE, y, WIDE * 2.0, 34), Color("3a2c5c"))
		_back.draw_rect(Rect2(-WIDE, y, WIDE * 2.0, 8), Color("5a4788"))
		for i in 26: _back.draw_rect(Rect2(-WIDE + i * 260.0, y - 7, 24, 48), Color("4a3a72"))

func _gear(at: Vector2, r: float, a: float) -> void:
	var c := Color("3b2e60")
	for i in 12:
		var d := Vector2.from_angle(a + i * TAU / 12.0)
		_back.draw_line(at + d * r * 0.8, at + d * r * 1.16, c, r * 0.25)
	_back.draw_circle(at, r, c)
	_back.draw_circle(at, r * 0.72, Color("261c42"))
	for i in 4:
		var d := Vector2.from_angle(a + i * TAU / 4.0)
		_back.draw_line(at, at + d * r * 0.8, c, r * 0.2)
	_back.draw_circle(at, r * 0.24, Color("5a4788"))

func _belt() -> void:
	var at := Vector2(60, 40)
	_back.draw_circle(at, 660.0, Hdr.wash(Color(0.75, 0.72, 1.0, 0.10)))
	_back.draw_circle(at, 610.0, Color("aaa3d8"))
	_back.draw_circle(at + Vector2(-34, -30), 566.0, Color("cbc5ee"))
	for i in 17:
		var d := Vector2.from_angle(_r(i) * TAU) * sqrt(_r(i + 40)) * 470.0
		var r := lerpf(18.0, 88.0, _r(i + 80) * _r(i + 81))
		_back.draw_circle(at + d, r, Color("a29bd0"))
		_back.draw_arc(at + d, r, 0.3, 2.7, 18, Color("e4e0fb"), 5.0)
	# Pebbles drifting by, all the same way as the belt.
	for i in 46: _back.draw_circle(Vector2(_along(i, -50.0 - 130.0 * _r(i + 11)), lerpf(-1000.0, 1000.0, _r(i + 21))), lerpf(4.0, 15.0, _r(i + 31)), Color("6c6391"))

## Every few seconds a bolt behind the clouds. The glow is soft and brief: never a hard white flash.
func _lightning() -> void:
	var n := int(_t / 6.5)
	var age := fmod(_t, 6.5) - 4.0 * _r(n)
	if age < 0.0 or age > 0.45: return
	var k := 1.0 - age / 0.45
	_back.draw_rect(Rect2(-WIDE, -1600, WIDE * 2.0, 3400), Hdr.wash(Color(0.65, 0.7, 1.0, 0.16 * k)))
	var at := Vector2(lerpf(-1300.0, 1300.0, _r(n + 60)), -700.0)
	var line := PackedVector2Array([at])
	for i in 9:
		at += Vector2(lerpf(-90.0, 90.0, _r(n * 13 + i)), 110.0)
		line.append(at)
	# The backdrop is dimmed, so on an HDR screen it takes more than one helping to flash.
	_back.draw_polyline(line, Hdr.beam(Hdr.beam(Color(0.8, 0.95, 1.0, 0.8 * k)), 1.0), 9.0)

func _draw_front() -> void:
	match kind:
		"stream":
			# The log rolls right, so the water runs past to the left.
			for layer in 2:
				var top := PackedVector2Array()
				var y := water + layer * 46.0
				for i in 137:
					var x := -WIDE + i * 50.0
					top.append(Vector2(x, y + sin(x * 0.006 + _t * (2.2 + layer)) * 13.0 + sin(x * 0.017 + _t * 3.7) * 6.0))
				var body := top.duplicate()
				body.append_array([Vector2(WIDE, y + 1300.0), Vector2(-WIDE, y + 1300.0)])
				_front.draw_colored_polygon(body, Color(0.14, 0.24, 0.55, 0.82) if layer == 0 else Color(0.10, 0.15, 0.42, 0.9))
				_front.draw_polyline(top, Color(Style.CYAN, 0.85 - layer * 0.45), 7.0)
			for i in 40: _front.draw_rect(Rect2(_along(i, -340.0), water + 30.0 + _r(i + 3) * 260.0, 40.0 + 80.0 * _r(i + 8), 6), Color(Style.LIGHT, 0.45))
		"storm": _rain(-1.0)
		"reef":
			# Small bubbles on their way up.
			for i in 90:
				var up := fposmod(_r(i) * 4300.0 + _t * lerpf(60.0, 150.0, _r(i + 7)), 4300.0)
				var y := 3000.0 - up
				if y < _view.position.y or y > _view.end.y: continue
				_front.draw_arc(Vector2(lerpf(-1900.0, 1900.0, _r(i + 300)) + 14.0 * sin(_t * 2.0 + i), y), lerpf(4.0, 11.0, _r(i + 9)), 0, TAU, 12, Color(0.8, 0.97, 1.0, lerpf(0.16, 0.45, _lit(y))), 2.5)
		"sea":
			_waves(_front, water, 24.0, 2.1, Color(0.12, 0.2, 0.46, 0.82), Color(Style.CYAN, 0.85))
			_waves(_front, water + 85.0, 30.0, 2.7, Color(0.08, 0.13, 0.36, 0.92), Color(Style.CYAN, 0.4))
			_rain(1.0)

## Which way it slants as it falls: 1 is to the right.
func _rain(way: float) -> void:
	for i in 190:
		var fall := fposmod(_r(i) * 2400.0 + _t * (1500.0 + 500.0 * _r(i + 7)), 2400.0)
		var at := Vector2(way * (lerpf(-2700.0, 2300.0, _r(i + 300)) + fall * 0.35), fall - 1300.0)
		_front.draw_line(at, at + Vector2(20.0 * way, 57), Color(0.72, 0.86, 1.0, 0.42), 4.0)
