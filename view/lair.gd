class_name Lair extends Lobby
## The room under the firing range. Everyone comes down together. The supercomputer opens the level editor and the lift
## goes back up. Shares its seats and options with the garden.
signal leave
signal build(path: String, title: String)      # "" and a name for a new level
var home: Node
var view: MatchView
var at_desk := false           # back from the editor: start beside the computer
var _art: LairArt
var _bleeps := []              # the servers, then the computer
var _lovers := Lovers.new()
var _menu: PadMenu
var _keys: PadKeys
var _who: LocalInput           # whose hands are on the computer
var _centre := CenterContainer.new()
var _fade := ColorRect.new()
var _age := 0.0
var _news := ""                # an outfit just opened, along the bottom as in a match
var _news_left := 0.0

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_setup()
	_lovers.caught.connect(_found)
	_build()
	_centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_centre)
	_fade.color = Style.INK
	_fade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fade)
	view._fx.play({"type": "lift", "pos": LairArt.LIFT})

func _exit_tree() -> void:
	if view != null: view.queue_free()
	if is_instance_valid(_lovers) and _lovers.get_parent() == null: _lovers.free()

func _seats() -> Array: return range(4).filter(func(i): return slots[i] != null)

static func room() -> Dictionary:
	var solid := func(r: Rect2) -> Dictionary: return {"rect": r, "one_way": false}
	return {"title": "Lair", "path": "res://content/hub/lair.tscn", "bounds": Rect2(-1140, -800, 2280, 1500), "powerups": [], "crates": [], "springs": [], "portals": [],
		"blocks": [solid.call(Rect2(-1140, 300, 2280, 400)), solid.call(Rect2(-1140, -900, 40, 1300)), solid.call(Rect2(1100, -900, 40, 1300)), solid.call(Rect2(-1140, -900, 2280, 440))],
		"spawns": range(4).map(func(i): return Vector2(LairArt.LIFT.x - 45 + i * 30, 300))}

func _build() -> void:
	var was := {}
	if view != null:
		for i in view.sources.size(): was[view.sources[i]] = view.sim.fighters[i].pos
		_art.remove_child(_lovers)
		view.queue_free()
	var players := []
	var sources := []
	var colours := []
	for i in _seats():
		var s: Dictionary = slots[i]
		players.append({"name": shown_name(s, i), "class_id": _class_of(s), "team": i, "handicap": 100, "skin": worn(s)})
		sources.append(s.device)
		colours.append(Content.COLOURS[i])
	view = MatchView.new()
	view.hub = true
	view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": opts.jumps, "tweaks": Tweaks.values(),
		"healers": range(players.size()), "arenas": [room()]}), sources, colours)
	home.add_child(view)
	view.stepped.connect(func(_e): _hit_lovers())
	_lovers.fx = view._fx
	view._arena.visible = false
	_art = LairArt.new()
	_art.add_child(_lovers)
	view._world.add_child(_art)
	view._world.move_child(_art, 0)
	_bleeps = []
	for at in [Vector2(-430, 120), LairArt.DESK + Vector2(0, -200)]:
		var b := Cascade.new("servers", -20.0, 2000.0)
		b.position = at
		_art.add_child(b)
		_bleeps.append(b)
	# The computer talks lower and slower, so the two never say the same thing together.
	_bleeps[1]._p.pitch_scale = 0.8
	for i in sources.size():
		if was.has(sources[i]): view.sim.fighters[i].pos = was[sources[i]]
		elif at_desk: view.sim.fighters[i].pos = Vector2(LairArt.DESK.x - 60 + i * 40, 298.0 - view.sim.fighters[i].half.y)
	view._cam.position = view.sim.fighters[0].pos + Vector2(0, -150)

## Shots and blasts reach the lovers down here, as they do everyone in the garden.
func _hit_lovers() -> void:
	var sim := view.sim
	var blasts := sim.events.filter(func(e): return e.type == "explode")
	for s in sim.shots:
		for i in _lovers.hp.size():
			if s.dead or not _lovers.alive(i) or 100 + i in s.hit: continue
			var box: Rect2 = _lovers.body(i).grow(s.radius)
			if not Hub._crosses(s.pos - s.vel * Sim.DT, s.pos, box) and not box.has_point(s.pos): continue
			var dir: Vector2 = s.vel.normalized()
			s.hit.append(100 + i)
			_lovers.hurt(i, s.damage, dir)
			view._fx.play({"type": "hit", "pos": s.pos, "dir": dir, "damage": s.damage}, Style.PINK)
			if s.explode > 0.0:
				var seen := sim.events.size()
				sim._explode(s, -1)
				for e in sim.events.slice(seen):
					view._on_event(e)
					if e.type == "explode": blasts.append(e)
			if s.pierce > 0: s.pierce -= 1
			else: s.dead = true
	for e in blasts:
		for i in _lovers.hp.size():
			var box: Rect2 = _lovers.body(i)
			var d: float = e.pos.distance_to(e.pos.clamp(box.position, box.end))
			if _lovers.alive(i) and d < e.radius: _lovers.hurt(i, Tuning.BASE.damage * lerpf(0.7, 0.3, d / e.radius), (box.get_center() - e.pos).normalized())

## Him with two women is worth a jacket for everybody.
func _found(women: int) -> void:
	if women < 2: return
	var opened := Achievements.feat("scandals")
	if opened.is_empty(): return
	progress = Achievements.load_stats()
	_news = "%s! New outfit for everyone: the leather jacket" % Achievements.skins()[opened[0]].how
	_news_left = 6.0
	Shimmer.chime(self)

func close_options() -> bool:
	if _keys != null: return true
	if _menu != null: _close()
	else: leave.emit()
	return true

func _process(dt: float) -> void:
	_age += dt
	_news_left -= dt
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
	var up := []
	for d in _devices:
		if not d.connected(): continue
		var f: SimInput = d.frame(true)
		var p: SimInput = _prev.get(d, f)
		_prev[d] = f
		var hit := f.buttons & ~p.buttons
		if not d in seated:
			if hit & SimInput.JUMP and not join(d).is_empty(): changed = true
			continue
		if d == _who:
			var dx := int(f.mx > 64 and p.mx <= 64) - int(f.mx < -64 and p.mx >= -64)
			var dy := int(f.my > 64 and p.my <= 64) - int(f.my < -64 and p.my >= -64)
			if absi(f.mx) > absi(f.my): dy = 0
			else: dx = 0
			# On a keyboard the letters type, so only a controller steers the grid.
			if _keys != null:
				if d.kind == "pad": _keys.nav(dx, dy, hit & SimInput.JUMP != 0, hit & SimInput.BLOCK != 0)
			elif _menu != null: _menu.nav(dx, dy, hit & SimInput.JUMP != 0, hit & SimInput.BLOCK != 0)
			continue
		if f.my > 64 and p.my <= 64: down.append(d)
		if f.my < -64 and p.my >= -64: up.append(d)
	if not is_inside_tree(): return
	if changed: _build()
	view.frozen = {}
	var near := false
	for k in view.sources.size():
		var f: SimFighter = view.sim.fighters[k]
		if absf(f.pos.x - LairArt.DESK.x) < 230.0: near = true
		if view.sources[k] == _who: view.frozen[k] = true
		if _age < 0.6: continue
		if view.sources[k] in up and absf(f.pos.x - LairArt.LIFT.x) < 100.0:
			leave.emit()
			return
		if not view.sources[k] in down: continue
		if absf(f.pos.x - LairArt.DESK.x) < 230.0 and _who == null:
			_who = view.sources[k]
			_levels()
	_lovers.visitors = view.sim.fighters.map(func(f): return f.pos.x)
	for b in _bleeps: b.follow(view.sim.fighters.map(func(f): return f.pos), dt)
	_art.busy = move_toward(_art.busy, 1.0 if near else 0.0, dt * 3.0)
	queue_redraw()

func _close() -> void:
	if _menu != null: _menu.queue_free()
	if _keys != null: _keys.queue_free()
	_menu = null
	_keys = null
	_who = null

## New level, then the players' own, then the game's.
func _levels() -> void:
	var rows := [{"text": "Build a new level", "ok": func():
		_menu.queue_free()
		_menu = null
		_keys = PadKeys.new("Name your level")
		_keys.done.connect(func(t): build.emit("", t))
		_keys.back.connect(_close)
		_centre.add_child(_keys)}]
	var row := func(p: String) -> Dictionary: return {"text": _title(p) + Ratings.tag(p), "ok": func(): build.emit(p, "")}
	var mine := Content.my_levels()
	if not mine.is_empty():
		rows.append({"text": "YOUR LEVELS", "head": true})
		rows.append_array(mine.map(row))
	rows.append({"text": "THE GAME'S LEVELS", "head": true})
	rows.append_array(Content.arena_paths().filter(func(p): return not p in mine).map(row))
	_menu = PadMenu.new("LEVEL COMPUTER", rows)
	_menu.back.connect(_close)
	_centre.add_child(_menu)

static func _title(path: String) -> String:
	var a: Arena = load(path).instantiate()
	var t := a.title
	a.free()
	return t

func _draw() -> void:
	if _news_left > 0.0: _say(_news, Vector2(size.x * 0.5, size.y - 40.0), 30, Content.accent(), size.x)
	if view == null or _menu != null or _keys != null: return
	var cam := get_viewport().get_canvas_transform()
	for spot in [[LairArt.DESK, -385.0, "Level computer", "press down to build a level", 230.0, Style.CYAN], [LairArt.LIFT, 60.0, "Lift", "press up to go back up", 100.0, Style.PINK]]:
		var here: bool = view.sim.fighters.any(func(f): return absf(f.pos.x - spot[0].x) < spot[4])
		var at: Vector2 = cam * Vector2(spot[0].x, spot[1])
		at.y = maxf(at.y, 60.0)
		_say(spot[2], at, 28, spot[5].lightened(0.35))
		if here: _say(("▲ " if spot[2] == "Lift" else "▼ ") + spot[3], at + Vector2(0, 28), 21, Content.accent())

func _say(s: String, at: Vector2, size_: int, c: Color, width := 700.0) -> void:
	var font := get_theme_font("font", "Label")
	draw_string_outline(font, at - Vector2(width * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, width, size_, 9, Style.INK)
	draw_string(font, at - Vector2(width * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, width, size_, c)
