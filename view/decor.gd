class_name Decor extends Node2D
## The theme's pixel-art scenery behind the action: pillars, busts, a torii, palms, a yacht, a jetski rider and petals.
## Does nothing for a theme without a decor folder.
var _art := {}
var _t := 0.0
var _props: Array = []         # [sprite, place on screen as fractions, bob]
var _yacht: Sprite2D
const HAZE := Color(0.72, 0.64, 0.95, 0.9)    # distance washes things towards the sky
var _riders := {}                # name -> sprite
## Passers-by: name -> [average seconds between visits, seconds to cross, hop height]
const RIDERS := {"wakeboard": [45.0, 24.0, 8.0], "windsurf": [45.0, 36.0, 1.0], "jetski": [360.0, 18.0, 2.0]}
## Shared between screens, so a short match does not reset the wait for the rare one.
static var _due := {}            # name -> [start time, heading right]
var _city: Sprite2D
var _petals: Array = []
var _spray: Array = []         # [place, age], thrown up behind the jetski
var _next_spray := 0.0
const WHALE_EVERY := 55.0      # average seconds between surfacings
const WHALE_STAY := 11.0        # seconds up: rising, two spouts, going under
static var _whale_due := []     # [start time, place across the screen, facing right]
var _whale: Sprite2D
var quiet := false             # fewer props, for the hub where venues take their place
var city := false              # menus draw the skyline; matches have their own backdrop
var _water := 0.69             # where the boats float, as a share of screen height

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if Content.theme == "": return
	var dir := "res://themes/%s/decor/" % Content.theme
	for n in ["bust", "pillar", "torii", "palm", "yacht", "jetski", "wakeboard", "windsurf", "petal", "whale"]:
		if ResourceLoader.exists(dir + n + ".png"): _art[n] = load(dir + n + ".png")
	if _art.is_empty(): return
	if quiet: return              # the hub floats in cloud: no city, no water traffic
	_water = 0.755 if quiet else 0.66
	if city:
		var path := "res://themes/%s/arenas/backdrop_far.png" % Content.theme
		if ResourceLoader.exists(path):
			_city = Sprite2D.new()
			_city.texture = load(path)
			_city.centered = false
			_city.region_enabled = true
			_city.region_rect = Rect2(0, 0, 2048, 432)    # down to the waterline
			_city.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			_city.scale = Vector2.ONE * 1.5
			_city.modulate = Color(0.8, 0.72, 1.0, 0.6)
			add_child(_city)
	_yacht = _sprite("yacht", 1.25, 0.0)
	_yacht.modulate = HAZE
	if _art.has("whale"):
		_whale = _sprite("whale", 1.5, 0.0)
		_whale.modulate = HAZE
		_whale.centered = false
		_whale.region_enabled = true
		_whale.visible = false
		if _whale_due.is_empty(): _plan_whale(randf_range(6.0, 25.0))
	for n in RIDERS:
		_riders[n] = _sprite(n, 0.9, 0.0)
		_riders[n].modulate = HAZE
		_riders[n].visible = false
		if not _due.has(n): _plan(n, true)
	for i in 0:
		var p := Sprite2D.new()
		p.texture = _art.get("petal")
		p.scale = Vector2.ONE * randf_range(2.0, 4.0)
		add_child(p)
		_petals.append([p, Vector2(randf(), randf()), randf_range(0.02, 0.07), randf() * TAU])

func _sprite(art: String, scale_: float, glitch: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _art.get(art)
	s.scale = Vector2.ONE * scale_
	if glitch > 0.0:
		s.material = ShaderMaterial.new()
		s.material.shader = load("res://themes/%s/shaders/hologram.gdshader" % Content.theme)
		s.material.set_shader_parameter("power", glitch)
	add_child(s)
	return s

func _prop(art: String, at: Vector2, scale_: float, bob: float, flip := false, glitch := 0.0) -> void:
	var s := _sprite(art, scale_, glitch)
	s.flip_h = flip
	_props.append([s, at, bob])

func _process(dt: float) -> void:
	if _art.is_empty() or quiet: return
	_t += dt
	var size := get_viewport_rect().size
	# Chungking Mansions sits a little right of the middle of the picture.
	if _city != null: _city.position = Vector2(size.x * 0.5 - 140.0 * 6.0, _water * size.y - 648.0).snappedf(2.0)
	for i in _props.size():
		var p: Array = _props[i]
		p[0].position = (p[1] * size + Vector2(0, sin(_t * 0.9 + i * 2.0) * p[2])).snappedf(4.0)
	# The yacht idles across; now and then someone rides past a little nearer.
	var sea := _water * size.y
	var drift := fposmod(_t * 0.012 + 0.12, 1.3) - 0.15
	_yacht.position = Vector2(drift * size.x, sea - 18.0 + sin(_t * 1.1)).round()
	var now := Time.get_ticks_msec() / 1000.0
	_next_spray -= dt
	var puff := _next_spray <= 0.0
	if puff: _next_spray = 0.04
	for n in RIDERS:
		var r: Sprite2D = _riders[n]
		var k: float = (now - _due[n][0]) / RIDERS[n][1]
		if k > 1.0:
			_plan(n, false)
			k = -1.0
		r.visible = k >= 0.0
		if not r.visible: continue
		var right: bool = _due[n][1]
		var along := (k if right else 1.0 - k) * 1.5 - 0.25
		var tall: float = r.texture.get_height() * 0.45
		var hop: float = absf(sin(now * (2.2 if n == "wakeboard" else 6.0))) * RIDERS[n][2]
		r.position = Vector2(along * size.x, sea + 12.0 - tall - hop).round()
		r.flip_h = not right
		r.rotation = sin(now * 5.0) * 0.04
		if puff:
			var back := r.texture.get_width() * 0.36
			_spray.append([Vector2(r.position.x + (-back if right else back), sea + 9.0), 0.0])
	_surface(now, size, sea)
	for s in _spray: s[1] += dt
	_spray = _spray.filter(func(s): return s[1] < 0.6)
	queue_redraw()
	for p in _petals:
		var at: Vector2 = p[1]
		at.y = fmod(at.y + p[2] * dt, 1.05)
		at.x = fposmod(at.x - dt * 0.015, 1.0)
		p[1] = at
		p[0].position = at * size + Vector2(sin(_t + p[3]) * 30.0, 0)
		p[0].rotation = _t * 1.5 + p[3]

func _plan_whale(wait: float) -> void:
	_whale_due = [Time.get_ticks_msec() / 1000.0 + wait, randf_range(0.12, 0.88), randf() < 0.5]

## The whale lifts out of the water, blows, and slips back under.
func _surface(now: float, size: Vector2, sea: float) -> void:
	if _whale == null: return
	var t: float = now - _whale_due[0]
	if t > WHALE_STAY:
		_plan_whale(WHALE_EVERY * randf_range(0.5, 1.5))
		t = -1.0
	_whale.visible = t >= 0.0
	if not _whale.visible: return
	# Only the part above the waterline is drawn.
	var up := smoothstep(0.0, 2.5, t) * (1.0 - smoothstep(WHALE_STAY - 2.5, WHALE_STAY, t))
	var art := _whale.texture.get_size()
	var shown := roundf(art.y * up)
	var right: bool = _whale_due[2]
	_whale.flip_h = not right
	_whale.region_rect = Rect2(0, 0, art.x, shown)
	_whale.position = Vector2(_whale_due[1] * size.x - art.x * 0.75, sea + 16.0 - shown * 1.5).round()

## Its spout: two blows, each a column that opens out and falls.
func _draw_spout() -> void:
	if _whale == null or not _whale.visible: return
	var t: float = Time.get_ticks_msec() / 1000.0 - _whale_due[0]
	var art := _whale.texture.get_size()
	var hole := Vector2(_whale.position.x + art.x * 1.5 * (0.68 if _whale_due[2] else 0.32), _whale.position.y + 15.0)
	for start in [3.0, 6.0]:
		var age: float = t - start
		if age < 0.0 or age > 1.6: continue
		for i in 40:
			var k := age - i * 0.012
			if k < 0.0 or k > 1.2: continue
			var side := (i % 5 - 2) * 11.0
			var p := hole + Vector2(side * k, -(105.0 + (i % 3) * 12.0) * k + 95.0 * k * k)
			draw_rect(Rect2(p.snappedf(3.0), Vector2(3, 3)), Color(0.88, 0.99, 1.0, 0.85 * (1.0 - k / 1.2)))

## Picks the next visit: somewhere between half and one and a half times the average wait.
func _plan(n: String, first: bool) -> void:
	var wait: float = RIDERS[n][0] * randf_range(0.5, 1.5)
	if first: wait *= randf_range(0.2, 1.0)
	_due[n] = [Time.get_ticks_msec() / 1000.0 + wait, randf() < 0.5]

## Wakes behind whoever is passing.
func _draw() -> void:
	_draw_spout()
	for s in _spray:
		var at: Vector2 = s[0]
		var t: float = s[1]
		var fade := 1.0 - t / 0.6
		for i in 3:
			var p := at + Vector2((i - 1) * 12.0 * t, -26.0 * t * (i + 1) / 2.0 + 52.0 * t * t)
			draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(0.84, 0.98, 1.0, fade * 0.8))
		draw_rect(Rect2(at.x - 3.0 - t * 9.0, at.y + 2.0, 6.0 + t * 18.0, 2), Color(1.0, 0.76, 0.94, fade * 0.7))
