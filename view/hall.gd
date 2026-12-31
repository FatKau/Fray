class_name Hall extends Lobby
## The Hall of Records, inside the observatory. Everyone goes in together. The lectern under the great screen opens the
## book of statistics and the door goes back out. Shares its seats and options with the garden.
signal leave
var home: Node
var view: MatchView
var _art: HallArt
var _whirr: Cascade            # the motor that turns the dome
var _book: StatBook
var _who: LocalInput           # whose hands are on the book
var _fade := ColorRect.new()
var _age := 0.0

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_setup()
	_build()
	_fade.color = Style.INK
	_fade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fade)

func _exit_tree() -> void: if view != null: view.queue_free()

func _seats() -> Array: return range(4).filter(func(i): return slots[i] != null)

## True while the book is open: its small text wants a clean screen.
func reading() -> bool: return _book != null

static func room() -> Dictionary:
	var solid := func(r: Rect2) -> Dictionary: return {"rect": r, "one_way": false}
	return {"title": "Hall of Records", "path": "res://content/hub/hall.tscn", "bounds": Rect2(-1140, -800, 2280, 1500), "powerups": [], "crates": [], "springs": [], "portals": [],
		"blocks": [solid.call(Rect2(-1140, 300, 2280, 400)), solid.call(Rect2(-1140, -900, 40, 1300)), solid.call(Rect2(1100, -900, 40, 1300)), solid.call(Rect2(-1140, -900, 2280, 440))],
		"spawns": range(4).map(func(i): return Vector2(HallArt.DOOR.x - 45 + i * 30, 300))}

func _build() -> void:
	var was := {}
	if view != null:
		for i in view.sources.size(): was[view.sources[i]] = view.sim.fighters[i].pos
		view.queue_free()
	var players := []
	var sources := []
	var colours := []
	var here := {}
	for i in _seats():
		var s: Dictionary = slots[i]
		players.append({"name": shown_name(s, i), "class_id": _class_of(s), "team": i, "handicap": 100, "skin": worn(s)})
		sources.append(s.device)
		colours.append(Content.COLOURS[i])
		if s.name != "": here[s.name] = Content.COLOURS[i]
	view = MatchView.new()
	view.hub = true
	view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": opts.jumps, "tweaks": Tweaks.values(),
		"healers": range(players.size()), "arenas": [room()]}), sources, colours)
	home.add_child(view)
	view._arena.visible = false
	_art = HallArt.new()
	_art.records = records
	_art.here = here
	view._world.add_child(_art)
	view._world.move_child(_art, 0)
	# Up under the open dome, and reaching well past the walls so it never fades out in here.
	_whirr = Cascade.new("observatory", -16.0, 4000.0)
	_whirr.position = Vector2(0, -300)
	_art.add_child(_whirr)
	for i in sources.size(): if was.has(sources[i]): view.sim.fighters[i].pos = was[sources[i]]
	view._cam.position = view.sim.fighters[0].pos + Vector2(0, -150)

func close_options() -> bool:
	if _book != null: _close()
	else: leave.emit()
	return true

func _process(dt: float) -> void:
	_age += dt
	_fade.modulate.a = clampf(1.0 - (_age - 0.1) * 2.2, 0.0, 1.0)
	_scan_pads()
	var changed := false
	for i in 4:
		if slots[i] != null and not slots[i].device.connected():
			if slots[i].device == _who: _close()
			slots[i] = null
			changed = true
	if humans().is_empty():
		leave.emit()
		return
	var seated := humans().map(func(s): return s.device)
	var down := []
	for d in _devices:
		if not d.connected(): continue
		var f: SimInput = d.frame(true)
		var p: SimInput = _prev.get(d, f)
		_prev[d] = f
		var hit := f.buttons & ~p.buttons
		if not d in seated:
			if _book == null and hit & SimInput.JUMP and not join(d).is_empty(): changed = true
			continue
		if d == _who:
			var dx := int(f.mx > 64 and p.mx <= 64) - int(f.mx < -64 and p.mx >= -64)
			var dy := int(f.my > 64 and p.my <= 64) - int(f.my < -64 and p.my >= -64)
			if absi(f.mx) > absi(f.my): dy = 0
			else: dx = 0
			_book.nav(dx, dy, hit & SimInput.JUMP != 0, hit & SimInput.BLOCK != 0)
			continue
		if f.my > 64 and p.my <= 64: down.append(d)
	if changed: _build()
	view.frozen = {}
	var near := false
	for k in view.sources.size():
		var f: SimFighter = view.sim.fighters[k]
		var at_book := absf(f.pos.x - HallArt.SCREEN.x) < 300.0
		if at_book: near = true
		# The book covers the whole screen, so nobody walks about behind it.
		if _book != null: view.frozen[k] = true
		if _age < 0.6 or _book != null or not view.sources[k] in down: continue
		if absf(f.pos.x - HallArt.DOOR.x) < 110.0:
			leave.emit()
			return
		if at_book: _open(view.sources[k])
	_whirr.follow(view.sim.fighters.map(func(f): return f.pos), dt)
	_art.busy = move_toward(_art.busy, 1.0 if near else 0.0, dt * 3.0)
	queue_redraw()

func _open(dev: LocalInput) -> void:
	_who = dev
	var s: Dictionary = humans().filter(func(o): return o.device == dev)[0]
	_book = StatBook.new(s.name, dev)
	_book.back.connect(_close)
	add_child(_book)

func _close() -> void:
	if _book != null: _book.queue_free()
	_book = null
	_who = null

func _draw() -> void:
	if view == null or _book != null: return
	var cam := get_viewport().get_canvas_transform()
	for spot in [[HallArt.SCREEN, -400.0, "Book of statistics", "press down to read it", 300.0, Style.CYAN], [HallArt.DOOR, 20.0, "Way out", "press down to leave", 110.0, Style.PINK]]:
		var here: bool = view.sim.fighters.any(func(f): return absf(f.pos.x - spot[0].x) < spot[4])
		var at: Vector2 = cam * Vector2(spot[0].x, spot[1])
		at.y = maxf(at.y, 60.0)
		_say(spot[2], at, 28, spot[5].lightened(0.35))
		if here: _say("▼ " + spot[3], at + Vector2(0, 28), 21, Content.accent())

func _say(s: String, at: Vector2, size_: int, c: Color) -> void:
	var font := get_theme_font("font", "Label")
	draw_string_outline(font, at - Vector2(350, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 700, size_, 9, Style.INK)
	draw_string(font, at - Vector2(350, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 700, size_, c)
