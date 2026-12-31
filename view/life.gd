class_name Life extends Node2D
## Small stirrings around the lobby: petals, fireflies, grass, torchlight, dust, lanterns and far-off birds.
## All faint on purpose. You should only notice them when you stand still.
var garden: Garden
var _t := 0.0
var _sky := Node2D.new()       # behind every building, the pagoda's halo included
var _grass := []               # [x, y, seed]

func _init() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_sky.z_index = -4
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	# Tufts in loose groups along the paving, clear of the pool and the stairs.
	for n in 53:
		var x := -1470.0 + n * 114.0 + Ruins.pick(n, 3.0) * 80.0
		if x > -1330.0 and x < -330.0 or x > 610.0 and x < 910.0 or x > 3540.0 and x < 3820.0 or x > 4520.0: continue
		if Ruins.pick(n, 9.0) < 0.35: continue
		for k in 1 + int(Ruins.pick(n, 4.0) * 3.0): _grass.append([x + k * 13.0, Ruins.LOW if x > 880.0 and x < 3600.0 else Ruins.HIGH, n * 3.0 + k])

func _process(dt: float) -> void:
	_t += dt
	_sky.queue_redraw()
	queue_redraw()

func _px(at: Vector2, size: float, c: Color) -> void: draw_rect(Rect2(at.snappedf(3.0), Vector2(size, size)), c)

func _draw() -> void:
	var mid := garden.cam.position if garden.cam != null else Vector2.ZERO
	for g in _grass:
		var x := garden._by_cam(g[0])
		if absf(x - mid.x) > 2000.0: continue
		# One slow gust rolls along the whole lobby.
		var lean := sin(_t * 1.1 - g[0] * 0.006) * 2.5 + sin(_t * 2.3 + g[2]) * 0.8
		for b in 3:
			var foot := Vector2(x + b * 4.0 - 4.0, g[1] + 1.0)
			var tall := 7.0 + Ruins.pick(g[2], b) * 9.0
			draw_line(foot, foot + Vector2((b - 1) * 2.5 + lean * tall / 12.0, -tall), Moss.DARK.lerp(Moss.MID, 0.2 + b * 0.25), 3.0)
	# Petals on the breeze, everywhere.
	for i in 14:
		var life := fposmod(_t * (0.035 + Ruins.pick(i, 1.0) * 0.02) + Ruins.pick(i, 2.0), 1.0)
		var x := mid.x - 1500.0 + fposmod(Ruins.pick(i, 7.0) * 3000.0 + life * 700.0 - mid.x, 3000.0)
		var at := Vector2(x + sin(_t * 0.9 + i) * 24.0, lerpf(-260.0, 470.0, life) + sin(_t * 1.7 + i * 2.0) * 9.0)
		var c := Style.PINK.lightened(0.35) if i % 3 else Style.LIGHT
		c.a = 0.55 * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.88, 1.0, life))
		draw_rect(Rect2(at.snappedf(3.0), Vector2(6, 3) if sin(_t * 2.2 + i) > 0.0 else Vector2(3, 6)), c)
	# Fireflies in the ruin.
	for i in 8:
		var home := Vector2(garden._by_cam(-180.0 + i * 98.0), 330.0 - Ruins.pick(i, 5.0) * 190.0)
		var at := home + Vector2(sin(_t * 0.31 + i * 1.7) * 46.0 + sin(_t * 0.83 + i) * 12.0, cos(_t * 0.27 + i * 2.3) * 28.0)
		var glow := pow(maxf(0.0, sin(_t * 0.9 + i * 2.1)), 2.0)
		draw_circle(at, 9.0, Color(Style.GOLD, 0.1 * glow))
		_px(at, 3.0, Color(Style.GOLD.lightened(0.3), 0.85 * glow))
	_torches(garden._venue("ffa"))
	# Dust turning in the temple's light.
	var temple := garden._venue("teams")
	for i in 9:
		var k := fposmod(_t * 0.05 + i * 0.37, 1.0)
		var at := Vector2(garden._by_cam(temple.x) - 52.0 + Ruins.pick(i, 6.0) * 104.0 + sin(_t * 0.5 + i) * 7.0, temple.y - 14.0 - k * 180.0)
		_px(at, 3.0, Color(Style.LIGHT, 0.4 * sin(k * PI)))
	_lanterns(garden._venue("range"))
	_book(garden._venue("menu"))
	_crumb()

func _draw_sky() -> void:
	var mid := garden.cam.position if garden.cam != null else Vector2.ZERO
	_birds(mid)
	_comet(mid)

## Someone has left torches burning in the lower arches.
func _torches(at: Vector2) -> void:
	for side in [-1.0, 1.0]:
		var foot := Vector2(garden._by_cam(at.x) + side * 298.0, at.y - 34.0)
		var f := 0.75 + 0.15 * sin(_t * 7.0 + side) + 0.1 * sin(_t * 11.3 + side * 2.0)
		draw_circle(foot + Vector2(0, -10), 24.0, Hdr.wash(Color(Style.GOLD, 0.09 * f)))
		draw_circle(foot + Vector2(0, -10), 13.0, Color(Style.PINK, 0.16 * f))
		draw_rect(Rect2(foot.x - 2.0, foot.y, 4, 18), Style.ROCK_LIT)
		_px(foot + Vector2(-3, -6), 6.0, Style.PINK.lerp(Style.GOLD, 0.5))
		_px(foot + Vector2(-1.5 + sin(_t * 9.0 + side), -12.0 * f), 3.0, Style.GOLD.lightened(0.3))
		if side < 0.0:      # one moth, forever undecided
			var moth := foot + Vector2(cos(_t * 1.9) * 17.0 + sin(_t * 5.1) * 4.0, -20.0 + sin(_t * 2.7) * 11.0)
			draw_rect(Rect2(moth.snappedf(1.5), Vector2(4.5 if sin(_t * 23.0) > 0.0 else 2.0, 3)), Color(Style.LIGHT, 0.55))

## Now and then one book in the Settings shelf nudges itself out, thinks better of it, and slides back.
func _book(at: Vector2) -> void:
	var k := fposmod(_t + 9.0, 23.0)
	var out := smoothstep(0.0, 0.5, k) * (1.0 - smoothstep(2.2, 2.6, k)) * 5.0
	var c := Style.CYAN.darkened(0.45)
	var foot := Vector2(garden._by_cam(at.x) + 62.0, at.y - 116.0 - out)
	draw_rect(Rect2(foot.x, foot.y - 40.0, 14, 40), c)
	draw_rect(Rect2(foot.x, foot.y - 40.0, 3, 40), c.lightened(0.3))
	draw_rect(Rect2(foot.x + 3, foot.y - 32.0, 11, 3), Style.GOLD.darkened(0.2))

## A crumb of stone lets go of the ruin.
func _crumb() -> void:
	var k := fposmod(_t + 12.0, 19.0)
	if k > 1.6: return
	var land := Folk.ground(694.0) - 3.0
	var y := 166.0 + 560.0 * k * k
	var x := garden._by_cam(686.0) + minf(k, 0.8) * 10.0
	if y < land: _px(Vector2(x, y), 6.0, Style.ROCK_LIT)
	else:
		_px(Vector2(x + 3.0, land - 3.0), 6.0, Color(Style.ROCK_LIT, 1.0 - k / 1.6))
		for i in 3: _px(Vector2(x + (i - 1) * 9.0 * k, land - 6.0 - i % 2 * 4.0), 3.0, Color(Style.MARBLE, 0.4 * (1.0 - k / 1.6)))

## A shooting star, seldom enough to be a small event.
func _comet(mid: Vector2) -> void:
	var k := fposmod(_t + 30.0, 71.0) / 0.8
	if k > 1.0: return
	var at := mid + Vector2(-420.0 + floorf((_t + 30.0) / 71.0) * 190.0 + k * 300.0, -390.0 + k * 90.0)
	_sky.draw_line(at - Vector2(66, 20) * sin(k * PI), at, Color(Style.LIGHT, 0.35 * sin(k * PI)), 3.0)
	_sky.draw_rect(Rect2(at.snappedf(3.0), Vector2(3, 3)), Color(Style.LIGHT, 0.8 * sin(k * PI)))

## Little lamps under the pagoda's eaves.
func _lanterns(at: Vector2) -> void:
	for i in 4:
		var hook := Vector2(garden._by_cam(at.x) + [-152.0, -124.0, 124.0, 152.0][i], at.y - 104.0)
		var end := hook + Vector2(sin(_t * 1.3 + i * 0.8) * 3.5, 13.0 + i % 2 * 5.0)
		draw_line(hook, end, Style.MARBLE.darkened(0.3), 2.0)
		draw_circle(end + Vector2(0, 5), 11.0, Hdr.wash(Color(Style.GOLD, 0.1 + 0.03 * sin(_t * 2.0 + i))))
		draw_rect(Rect2(end.x - 4.0, end.y, 8, 10), Style.GOLD.darkened(0.1))
		draw_rect(Rect2(end.x - 5.0, end.y - 1.0, 10, 2), Style.PINK)

## A few birds cross the sky, then nothing for a good while.
func _birds(mid: Vector2) -> void:
	var k := fposmod(_t + 34.0, 48.0) / 16.0
	if k > 1.0: return
	for i in 5:
		var at := mid + Vector2(lerpf(-1300.0, 1300.0, k) - absf(i - 2) * 34.0, -300.0 + (i - 2) * 20.0 + sin(_t * 0.7 + i) * 6.0 - k * 60.0)
		var flap := sin(_t * 7.0 + i * 1.3) * 4.0
		_sky.draw_polyline(PackedVector2Array([at + Vector2(-8, -flap), at, at + Vector2(8, -flap)]), Color(Style.INK, 0.55), 3.0)
