class_name Hub extends Lobby
## The sky garden: the lobby as a place. Walk to a venue and press down to use it.
## A match starts when everyone stands in the same gate. Shares its seats and options with the classic menu.
signal lair
signal hall
signal classic                 # unused while the garden is the lobby; Main still listens
const REACH := 115.0
const POOL_AT := Vector2(-820, 480)      # middle of the Mirror Pool: outfits in its left half, classes in its right
const VENUES := [
	# From left to right, one lap. Past the pagoda the hall begins again.
	{"id": "class", "x": POOL_AT.x + 165.0, "y": POOL_AT.y, "name": "Class", "colour": Style.CYAN, "reach": 164.0, "sign": 470.0},
	{"id": "skin", "x": POOL_AT.x - 165.0, "y": POOL_AT.y, "name": "Outfit", "colour": Style.PINK, "reach": 164.0, "sign": 470.0},
	{"id": "menu", "x": 240.0, "y": 480.0, "name": "Settings", "colour": Style.CYAN, "sign": 350.0},
	{"id": "hall", "x": 1350.0, "y": 600.0, "name": "Hall of Records", "colour": Style.CYAN, "reach": 110.0, "sign": 440.0},
	{"id": "ffa", "x": 2280.0, "y": 600.0, "name": "Free-for-All", "colour": Style.PINK, "reach": 230.0, "sign": 480.0},
	{"id": "teams", "x": 3215.0, "y": 600.0, "name": "Team Temple", "colour": Style.PINK, "reach": 200.0, "sign": 410.0},
	{"id": "lair", "x": 4140.0, "y": 480.0, "name": "?", "colour": Style.CYAN, "reach": 80.0, "sign": 150.0},
	{"id": "range", "x": 4140.0, "y": 130.0, "name": "Firing Range", "colour": Style.PINK, "reach": 230.0, "sign": 380.0},
]
var home: Node                 # where the garden's world is added
var view: MatchView
var _down := {}
var back_from := ""            # the venue everyone has just come out of
var _target := 0
var _folk: Array[Folk] = []
var _lost := 0                 # ticks the target has been off its platform
var _pool: MirrorPool
var _cards: Array[StatCard] = []

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_setup()
	_build()
	for i in 4:
		var c := StatCard.new()
		add_child(c)
		_cards.append(c)
	add_child(BuildTag.new())
	_build_sheet()
	for s in humans(): _close_gate(s)
	for v in VENUES:
		if v.id != back_from: continue
		for k in _seats().size(): view.sim.fighters[k].pos = Vector2(v.x - 45 + k * 30, v.y - 2.0 - view.sim.fighters[k].half.y)
		view._cam.position = Vector2(v.x, v.y - 230.0)

func _exit_tree() -> void:
	if view != null: view.queue_free()

func _seats() -> Array: return range(4).filter(func(i): return slots[i] != null)

## Rebuilds the world for the current players, leaving everyone where they stood.
func _build() -> void:
	var was := {}
	if _folk.is_empty():
		for id in Folk.WHO:
			var n := Folk.new(id)
			add_child(n.voice)
			_folk.append(n)
	if view != null:
		for n in _folk: n.get_parent().remove_child(n)
		for i in view.sources.size(): was[view.sources[i]] = view.sim.fighters[i].pos
		view.queue_free()
	var players := []
	var sources := []
	var colours := []
	for i in _seats():
		var s: Dictionary = slots[i]
		players.append({"name": shown_name(s, i), "class_id": Content.classes().keys()[s["class"]], "team": i, "handicap": 100, "skin": worn(s)})
		sources.append(s.device)
		colours.append(Content.COLOURS[i])
	players.append({"name": "Target", "class_id": "cosy", "team": 4, "handicap": 100})
	sources.append(Dummy.new(sources.size()))
	colours.append(Color("c6b6ff"))
	# Chosen bots wait in the garden, where you can see them.
	view = MatchView.new()
	view.hub = true
	view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": opts.jumps, "tweaks": Tweaks.values(), "healers": range(_seats().size()),
		"arenas": [_ring(Content.hub_arena())]}), sources, colours)
	home.add_child(view)
	# Garden draws the ground, three laps of it, so the map's own blocks stay out of sight.
	view._arena.visible = false
	view._arena.bounds = view.sim.arena().bounds
	view._cam.position = Vector2(0, 250)
	view.stepped.connect(func(_e):
		_hit_folk()
		_walk())
	for i in sources.size():
		if was.has(sources[i]): view.sim.fighters[i].pos = was[sources[i]]
	# The practice target is the princess, on her beat at the shrine, and the camera only shows it when someone is up there.
	_target = sources.size() - 1
	view.unframed = [_target]
	var g := Garden.new()
	g.venues = VENUES
	g.pool_at = POOL_AT
	g.sim = view.sim
	g.cam = view._cam
	g.people = func() -> Array:
		return range(view.sources.size()).filter(func(i): return view.sources[i] is LocalInput and i < view.sim.fighters.size()).map(func(i): return view.sim.fighters[i].pos)
	view._world.add_child(g)
	view._world.move_child(g, 0)
	for n in _folk:
		n.garden = g
		n.fx = view._fx
		if n.id == "lady": n.inhabit(view.sim.fighters[_target], view._fighters[_target])
		g.add_child(n)
	# The water hangs just under the pool's surface.
	var pool := MirrorPool.new(Rect2(POOL_AT.x - 220.0 * Garden.POOL, POOL_AT.y, 440.0 * Garden.POOL, 150.0 * Garden.POOL))
	pool.sim = view.sim
	pool.material.set_shader_parameter("cells", Vector2(110, 30) * Garden.POOL)    # same grain, more of it
	view._world.add_child(pool)
	_pool = pool

func _process(dt: float) -> void:
	_scan_pads()
	var changed := false
	for i in 4:
		if slots[i] != null and not slots[i].device.connected():
			slots[i] = null
			changed = true
	var seated := humans().map(func(s): return s.device)
	for d in _devices:
		if not d.connected(): continue
		var f := d.frame(true)
		var p: SimInput = _prev.get(d, f)
		_prev[d] = f
		if not d in seated:
			if f.buttons & ~p.buttons & SimInput.JUMP and not join(d).is_empty(): changed = true
			continue
		var mine: Dictionary = humans().filter(func(o): return o.device == d)[0]
		if mine.in_opts:
			_down[d] = false
			_settings_input(mine, f, p)
			continue
		_down[d] = f.my > 64 and p.my <= 64
	if changed: _build()
	var seats := _seats()
	# Anyone in the settings stands still.
	view.frozen = {}
	for k in seats.size():
		if slots[seats[k]].in_opts: view.frozen[k] = true
	_refresh_sheet()
	for k in seats.size():
		var s: Dictionary = slots[seats[k]]
		if not _down.get(s.device, false): continue
		_down[s.device] = false
		var v := _venue_at(view.sim.fighters[k])
		if not v.is_empty() and _use(v.id, s, seats[k]): return
	if _pool != null: _pool.position.x = Garden.nearest(POOL_AT.x, view._cam.position.x) - _pool.size.x * 0.5
	_readouts(dt)
	queue_redraw()

# --- Going round -------------------------------------------------------------
# The lobby is a ring one lap long, unrolled three times so there is always more to either side.

## Both flights of steps, walked as smooth slopes along the edges of their treads.
const SLOPES := [[Vector2(640, 480), Vector2(880, 600)], [Vector2(3560, 600), Vector2(3800, 480)]]
const LAPS := 2                # copies laid to each side of the first

func _ring(arena: Dictionary) -> Dictionary:
	var a := arena.duplicate()
	a.blocks = []
	a.slopes = []
	for k in range(-LAPS, LAPS + 1):
		var over := Vector2(k * Garden.LAP, 0)
		for s in SLOPES: a.slopes.append([s[0] + over, s[1] + over])
		for b in arena.blocks:
			var c: Dictionary = b.duplicate()
			c.rect = Rect2(b.rect.position + Vector2(k * Garden.LAP, 0), b.rect.size)
			a.blocks.append(c)
	a.bounds = arena.bounds.grow_individual(LAPS * Garden.LAP, 0, LAPS * Garden.LAP, 0)
	return a

## After every tick: back a lap before anyone could reach the end.
func _hit_folk() -> void:
	var sim := view.sim
	var blasts := sim.events.filter(func(e): return e.type == "explode")
	for s in sim.shots:
		if s.dead: continue
		for n in _folk:
			var tag := 100 + _folk.find(n)      # for shots that go through: once each
			if n.host != null or n.gone > 0.0 or tag in s.hit: continue
			# Seen from the lap the character is on, and all the way along this step's flight.
			var to := Vector2(Garden.nearest(s.pos.x, n.x), s.pos.y)
			var box: Rect2 = n.body().grow(s.radius)
			var from: Vector2 = to - s.vel * Sim.DT
			if not box.has_point(to) and not _crosses(from, to, box): continue
			var dir: Vector2 = s.vel.normalized()
			if not n.hurt(s.damage, dir): continue
			s.hit.append(tag)
			view._fx.play({"type": "hit", "pos": s.pos, "dir": dir, "damage": s.damage}, Folk.LOOK[n.id][0])
			if s.explode > 0.0:
				var seen := sim.events.size()
				sim._explode(s, -1)
				for e in sim.events.slice(seen):
					view._on_event(e)
					if e.type == "explode": blasts.append(e)
			if s.pierce > 0: s.pierce -= 1
			else:
				s.dead = true
				break
	for e in blasts:
		for n in _folk:
			if n.host != null: continue
			var at := Vector2(Garden.nearest(e.pos.x, n.x), e.pos.y)
			var box: Rect2 = n.body()
			var d := at.distance_to(at.clamp(box.position, box.end))
			if d < e.radius: n.hurt(Tuning.BASE.damage * lerpf(0.7, 0.3, d / e.radius), (box.get_center() - at).normalized())

static func _crosses(a: Vector2, b: Vector2, box: Rect2) -> bool:
	for i in range(1, 4): if box.has_point(a.lerp(b, i / 4.0)): return true
	return box.has_point(a)

func _walk() -> void:
	var folk := _seats().size()
	if view.sim.fighters.size() != folk + 1: return      # about to be rebuilt
	_gather(folk)
	# Everything together, unseen, once the camera is past the middle lap.
	var lap := roundf((view._cam.position.x - Garden.MIDDLE) / Garden.LAP)
	if lap != 0.0: view.slide(-lap * Garden.LAP)
	var dummy: SimFighter = view.sim.fighters[_target]
	var home_x := Garden.nearest(4140.0, view._cam.position.x)
	view.sources[_target].post = home_x
	view.carry(_target, Garden.nearest(dummy.pos.x, home_x) - dummy.pos.x)      # same spot, nearest lap
	# Knocked off its platform, it is back a moment later.
	_lost = _lost + 1 if dummy.pos.y > 140.0 else 0
	if _lost > 50 or absf(dummy.pos.x - home_x) > 900.0:
		_lost = 0
		dummy.pos = Vector2(home_x, 130.0 - dummy.half.y - 2.0)
		dummy.vel = Vector2.ZERO

## Players part ways round the ring: the shared view covers the shortest stretch that holds everyone.
func _gather(folk: int) -> void:
	if folk < 2: return
	var f: Array = view.sim.fighters.slice(0, folk)
	var xs := f.map(func(o): return o.pos.x)
	var span: float = xs.max() - xs.min()
	var best := []
	for first in f:
		# Everyone else at their first spot to the right of this one.
		var row := f.map(func(o): return first.pos.x + fposmod(o.pos.x - first.pos.x, Garden.LAP))
		if best.is_empty() or row.max() - row.min() < best.max() - best.min(): best = row
	# Some slack, so it does not flicker between two as good.
	if span < best.max() - best.min() + 240.0: return
	var shift := Garden.LAP * roundf((view._cam.position.x - (best.max() + best.min()) * 0.5) / Garden.LAP)
	for k in folk: view.carry(k, best[k] + shift - f[k].pos.x)

func _venue_at(f: SimFighter) -> Dictionary:
	for v in VENUES:
		if absf(Garden.nearest(f.pos.x, v.x) - v.x) < v.get("reach", REACH) and f.pos.y <= v.y and f.pos.y > v.y - 230.0: return v
	return {}

## Gives one player their new class or skin where they stand. Sizes differ, so the feet stay put.
func _redress(s: Dictionary, seat: int) -> void:
	var k := _seats().find(seat)
	var f: SimFighter = view.sim.fighters[k]
	var feet := f.pos.y + f.half.y
	f.class_id = Content.classes().keys()[s["class"]]
	view.sim.config.players[k].class_id = f.class_id
	view.sim.config.players[k].skin = worn(s)
	view.sim._recompute(f)
	f.pos.y = feet - f.half.y - 1.0
	f.vel = Vector2.ZERO
	f.hp = f.stats.max_hp
	f.ammo = int(f.stats.ammo)
	view.remake(k)
	remember()

## How many bots the current choice would add to the players here.
func _waiting() -> int: return clampi(opts.bots, 0, 4 - _seats().size())

## True if the hub is being left.
func _use(id: String, s: Dictionary, seat: int) -> bool:
	match id:
		"class": _next_class(s)
		"skin": _next_outfit(s)
		"bots":
			opts.bots = posmod(_waiting() + 1, 5 - _seats().size())
		"range":
			set_process(false)
			practice.emit(crew(s))
			return true
		"lair":
			set_process(false)
			lair.emit()
			return true
		"hall":
			set_process(false)
			hall.emit()
			return true
		"menu":
			s.in_opts = true
			s.opt = 0
		"ffa", "teams": _open_gate(s, id)
	return false

# --- The Mirror Pool ---------------------------------------------------------

func _next_class(s: Dictionary) -> void:
	change_class(s, posmod(s["class"] + 1, 4))
	_redress(s, slots.find(s))

func _next_outfit(s: Dictionary) -> void:
	var open := [""] + Achievements.outfits(_class_of(s)).filter(func(k): return Achievements.unlocked(k, progress))
	s.skin = open[posmod(open.find(s.skin) + 1, open.size())]
	_redress(s, slots.find(s))

# --- Settings ----------------------------------------------------------------
# The Settings island only changes settings. Games start at the gates.

## The rows, as the options they stand for. The gate picks the mode, so it is not listed.
const SETTINGS := [NAME_ROW, CONTROLS_ROW, TWEAKS_ROW, LOBBY_MUSIC_ROW, MATCH_MUSIC_ROW, HDR_ROW, 1, 10, 2, 3, 4, 5, LEGACY_ROW, 6, 7, 8, 9]
const NAME_ROW := -1
const CONTROLS_ROW := -2
const TWEAKS_ROW := -3
const LOBBY_MUSIC_ROW := -4
const MATCH_MUSIC_ROW := -5
const HDR_ROW := -6
const LEGACY_ROW := -7
const MUSIC := {LOBBY_MUSIC_ROW: "lobby", MATCH_MUSIC_ROW: "match"}
var _tweaks: TweakPanel        # open over the settings

func _open_tweaks(s: Dictionary) -> void:
	if _tweaks != null: return
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	_tweaks = TweakPanel.new(true)
	_tweaks.changed.connect(func(): Tweaks.apply(view.sim))
	_tweaks.closed.connect(func():
		centre.queue_free()
		_tweaks = null
		s.fresh = true)
	centre.add_child(_tweaks)

func close_options() -> bool:
	var open := humans().filter(func(s): return s.in_opts and s.edit == null and s.device.kind != "pad")
	for s in open: _close_settings(s)
	return not open.is_empty()

func _close_settings(s: Dictionary) -> void:
	s.erase("bind")
	s.erase("waiting")
	if s.has("gate"):
		_close_gate(s)
		return
	s.in_opts = false
	remember()
	# Only your name tag changes: rebuilding the garden would send the camera back to its start.
	var k := _seats().find(slots.find(s))
	if k >= 0:
		view.names[k] = shown_name(s, slots.find(s))
		view.sim.config.players[k].name = view.names[k]
		view.remake(k)

func _settings_input(s: Dictionary, f: SimInput, p: SimInput) -> void:
	var dx := int(f.mx > 64 and p.mx <= 64) - int(f.mx < -64 and p.mx >= -64)
	var dy := int(f.my > 64 and p.my <= 64) - int(f.my < -64 and p.my >= -64)
	# A stick pushed at an angle only counts the way it leans most.
	if absi(f.mx) > absi(f.my): dy = 0
	else: dx = 0
	var hit := f.buttons & ~p.buttons
	var ok := (hit & SimInput.JUMP) != 0
	var back := (hit & SimInput.BLOCK) != 0
	if s.edit != null:
		if s.device.kind == "pad": _edit_pad(s, dx, dy, ok, back)
		return
	if _tweaks != null: return
	if s.has("bind"):
		_bind_input(s, dy, ok, back)
		return
	# The press that closed the sliders does nothing else.
	if s.get("fresh", false):
		s.erase("fresh")
		return
	if back:
		_close_settings(s)
		return
	if s.has("gate"):
		_gate_input(s, dx, dy, ok)
		return
	s.opt = posmod(s.opt + dy, SETTINGS.size())
	var row: int = SETTINGS[s.opt]
	if row == CONTROLS_ROW:
		if ok:
			s.bind = 0
		return
	if row == TWEAKS_ROW:
		if ok: _open_tweaks(s)
		return
	if MUSIC.has(row):
		if dx != 0: Music.put(MUSIC[row], Music.volume(MUSIC[row]) + dx * Music.STEP)
		return
	if row == HDR_ROW:
		if dx != 0: Hdr.choose(not Hdr.wanted())
		elif ok and Hdr.waiting():
			remember()
			Hdr.restart(get_window())
		return
	if row == LEGACY_ROW:
		if dx != 0 or ok:
			Content.set_legacy(not Content.legacy())
			_list_maps()
		return
	if row == NAME_ROW:
		if dx != 0: _cycle_name(s, dx)
		if ok: s.edit = "A" if s.device.kind == "pad" else ""
	elif dx != 0 or ok:
		_change_opt(row, dx if dx != 0 else 1)
		view.sim.config.jumps = opts.jumps
		for fighter in view.sim.fighters: view.sim._recompute(fighter)

func _refresh_sheet() -> void:
	var who := humans().filter(func(s): return s.in_opts)
	_sheet.visible = not who.is_empty() and _tweaks == null
	if who.is_empty(): return
	var s: Dictionary = who[0]
	if s.has("gate"):
		_gate_sheet(s)
		return
	if s.has("bind"):
		_bind_sheet(s)
		return
	var all := option_text()
	var lines := ["[font_size=40]Settings[/font_size]", ""]
	for i in SETTINGS.size():
		var row: int = SETTINGS[i]
		var label := "Controls" if row == CONTROLS_ROW else "Movement and bullets" if row == TWEAKS_ROW else "Lobby music" if row == LOBBY_MUSIC_ROW else "Music in matches" if row == MATCH_MUSIC_ROW else "HDR" if row == HDR_ROW else "Legacy maps" if row == LEGACY_ROW else "Your name" if row == NAME_ROW else "Your health and damage" if row == 9 else "Round format" if row == 10 else str(all[row][0])
		var value := ""
		if row in [CONTROLS_ROW, TWEAKS_ROW]: value = "Change"
		elif MUSIC.has(row): value = Music.shown(MUSIC[row])
		elif row == HDR_ROW: value = Hdr.shown()
		elif row == LEGACY_ROW: value = "On" if Content.legacy() else "Off"
		elif row == NAME_ROW: value = shown_name(s, slots.find(s)) if s.edit == null else s.edit + "_"
		elif row == 9: value = "%d%%" % s.handicap
		elif row == 10: value = "BO2" if opts.get("bo2", false) else "BO1"
		else: value = all[row][1]
		if who.any(func(o): return o.opt == i):
			lines.append("[bgcolor=#ff4fd833][color=#%s]  %s     ◀ %s ▶  [/color][/bgcolor]" % [Content.accent().to_html(false), label, value])
		else: lines.append("[color=#e8ddff]%s     %s[/color]" % [label, value])
	var help := "Up and down to choose, left and right to change, %s on your name to add one, %s to close. F2 opens the level editor" % [Prompts.btn("jump", s.device), Prompts.btn("block", s.device)]
	if SETTINGS[s.opt] == NAME_ROW and records.has(s.name):
		lines.append("")
		for l in Records.summary(records[s.name]): lines.append("[font_size=20][color=#7df9ff]%s[/color][/font_size]" % l)
	if SETTINGS[s.opt] == HDR_ROW: help = Hdr.help(Prompts.btn("jump", s.device))
	if SETTINGS[s.opt] == LEGACY_ROW: help = "Adds the %d older maps to the random maps, and to the Map setting above" % Content.graveyard_size()
	if s.edit != null: help = "Type a name, then Enter" if s.device.kind != "pad" else "Up/down letter, right adds, left removes, %s saves" % Prompts.btn("jump", s.device)
	lines.append_array(["", "[font_size=20][color=#cdbad6]%s[/color][/font_size]" % help])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

# --- Controls ----------------------------------------------------------------

## The actions this device can rebind, then "reset" and "back".
func _bind_rows(dev: LocalInput) -> Array:
	return Binds.LABELS.keys().filter(func(a): return Binds.defaults(dev.kind).has(a)) + ["reset", "done"]

func _bind_input(s: Dictionary, dy: int, ok: bool, back: bool) -> void:
	# While waiting for a press, or on the frame it lands, the menu holds still.
	if s.has("waiting"): return
	if s.get("fresh", false):
		s.erase("fresh")
		return
	if back:
		s.erase("bind")
		return
	var rows_ := _bind_rows(s.device)
	s.bind = posmod(s.bind + dy, rows_.size())
	if not ok: return
	match rows_[s.bind]:
		"reset": Binds.reset(s.device.kind)
		"done": s.erase("bind")
		var action: s.waiting = action

## Catches the press for whoever is rebinding.
func _input(ev: InputEvent) -> void:
	for s in humans():
		if not s.has("waiting"): continue
		var dev: LocalInput = s.device
		var cancel: bool = (ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and dev.kind != "pad") or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_START and ev.device == dev.pad)
		var code := Binds.code_of(ev, dev.kind, dev.pad)
		if code == "" and not cancel: continue
		if not cancel: Binds.assign(dev.kind, s.waiting, code)
		s.erase("waiting")
		s.fresh = true
		get_viewport().set_input_as_handled()
		return

func _bind_sheet(s: Dictionary) -> void:
	var dev: LocalInput = s.device
	var look := Prompts.style(dev)
	var lines := ["[font_size=40]Controls: %s[/font_size]" % dev.label(), ""]
	var rows_ := _bind_rows(dev)
	for i in rows_.size():
		var text := "Reset to default" if rows_[i] == "reset" else "Back"
		if Binds.LABELS.has(rows_[i]):
			var bound: Array = Binds.of(dev.kind)[rows_[i]]
			var value := " or ".join(bound.map(func(c): return Binds.name_of(c, look)))
			if value == "": value = "double tap" if rows_[i] == "dash" else "nothing"
			if s.get("waiting", "") == rows_[i]: value = "press something..."
			text = "%s     %s" % [Binds.LABELS[rows_[i]], value]
		if i == s.bind: lines.append("[bgcolor=#ff4fd833][color=#%s]  %s  [/color][/bgcolor]" % [Content.accent().to_html(false), text])
		else: lines.append("[color=#e8ddff]%s[/color]" % text)
	var help := "%s to change, %s to go back" % [Prompts.btn("jump", dev), Prompts.btn("block", dev)]
	if s.has("waiting"): help = "Press the new one. %s cancels" % Prompts.btn("start", dev)
	elif dev.kind == "pad": help += ". Moving stays on the stick and pad arrows"
	lines.append_array(["", "[font_size=20][color=#cdbad6]%s[/color][/font_size]" % help])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

# --- Starting a match --------------------------------------------------------
# Down in a gate opens its match panel. Nothing starts until Start is chosen there.

func _open_gate(s: Dictionary, id: String) -> void:
	s.gate = id
	s.in_opts = true
	s.opt = 0
	opts.mode = 1 if id == "teams" else 0
	for o in humans():
		if o != s and o.get("gate", "") == id: s.opt = o.opt

func _gate_rows(id: String) -> Array:
	return (["bots"] if id == "ffa" else []) + ["rounds", "start"]

func _close_gate(s: Dictionary) -> void:
	s.in_opts = false
	s.erase("gate")

## Everyone seated has to be standing in the gate that is starting.
func _all_in(id: String) -> bool:
	var seats := _seats()
	for k in seats.size():
		if _venue_at(view.sim.fighters[k]).get("id", "") != id: return false
	return true

func _gate_input(s: Dictionary, dx: int, dy: int, ok: bool) -> void:
	var rows_ := _gate_rows(s.gate)
	s.opt = posmod(s.opt + dy, rows_.size())
	for o in humans():
		if o.get("gate", "") == s.gate: o.opt = s.opt
	var step := dx if dx != 0 else 1
	match rows_[s.opt]:
		"bots":
			if dx != 0 or ok:
				opts.bots = posmod(mini(opts.bots, 4 - humans().size()) + step, 5 - humans().size())
		"rounds":
			if dx != 0 or ok:
				var lengths := [3, 5, 7, 10]
				opts.rounds = lengths[posmod(maxi(0, lengths.find(opts.rounds)) + step, lengths.size())]
		"start":
			if ok and _all_in(s.gate) and can_start():
				_close_gate(s)
				remember()
				set_process(false)
				_launch()

func _gate_sheet(s: Dictionary) -> void:
	var lines := ["[font_size=40]%s[/font_size]" % ("Team Temple" if s.gate == "teams" else "Free-for-All"), ""]
	var rows_ := _gate_rows(s.gate)
	for i in rows_.size():
		var text := ""
		match rows_[i]:
			"bots": text = "Bots     ◀ %d ▶" % mini(opts.bots, 4 - humans().size())
			"rounds": text = "First to     ◀ %d ▶" % opts.rounds
			"start": text = "START"
		if i == s.opt: lines.append("[bgcolor=#ff4fd833][color=#%s]  %s  [/color][/bgcolor]" % [Content.accent().to_html(false), text])
		else: lines.append("[color=#e8ddff]%s[/color]" % text.replace("◀ ", "").replace(" ▶", ""))
	var help := "Up and down to choose, left and right to change, %s on START to play, %s to close" % [Prompts.btn("jump", s.device), Prompts.btn("block", s.device)]
	if not _all_in(s.gate): help = "Waiting for everyone to step into the gate. %s to close" % Prompts.btn("block", s.device)
	if total() < 2: lines.append("\n[font_size=22][color=#ffd36b]Needs another player or a bot[/color][/font_size]")
	else: lines.append("\n[font_size=22][color=%s]%s[/color][/font_size]" % ["#7df9ff" if is_ranked() else "#cdbad6", "Ranked: this match changes your Elo" if is_ranked() else "Unranked: " + why_unranked()])
	lines.append_array(["", "[font_size=20][color=#cdbad6]%s[/color][/font_size]" % help])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

func _status(id: String, near := -1) -> String:
	match id:
		"bots": return "Bots: %d" % _waiting()
		"ffa": return "Everyone for themselves"
		"teams": return "2 v 2"
		"class": return "Change class"
		"skin":
			var s: Dictionary = humans()[0] if near < 0 else slots[_seats()[near]]
			var mine := Achievements.outfits(_class_of(s))
			var next := Achievements.nearest(progress, 1, _class_of(s))
			return "%d of %d outfits open%s" % [mine.filter(func(k): return Achievements.unlocked(k, progress)).size(), mine.size(), "" if next.is_empty() else ". Next: %s%s" % [Achievements.how(next[0], progress), Achievements.so_far(next[0], progress)]]
		"range": return "Practice"
		"hall":
			var top := Records.ranking(records)
			return "Best of all: %s, Elo %s" % [top[0], Records.shown(records[top[0]])] if not top.is_empty() and records[top[0]].matches > 0 else "Elo, graphs and statistics"
		"lair": return "Something hums under the floor"
	return "Your name and match settings"

## A stat card floats beside anyone in the class half of the Mirror Pool.
func _readouts(dt: float) -> void:
	var cam := get_viewport().get_canvas_transform()
	var seats := _seats()
	var inside := 0
	for k in 4:
		var on := false
		if k < seats.size():
			var f: SimFighter = view.sim.fighters[k]
			on = _venue_at(f).get("id", "") == "class"
			if on:
				_cards[k].dev = slots[seats[k]].device
				_cards[k].show_fighter(f)
				var at: Vector2 = cam * Vector2(_near(POOL_AT.x), POOL_AT.y - 330.0)
				var side := 1.0 if inside % 2 == 0 else -1.0
				var want := at + Vector2(side * 520.0 * cam.get_scale().x - (0.0 if side > 0 else StatCard.SIZE.x), -StatCard.SIZE.y * 0.5 + (inside / 2) * 340.0)
				_cards[k].position = want.clamp(Vector2(16, 140), size - StatCard.SIZE - Vector2(16, 90))
				inside += 1
		_cards[k].modulate.a = move_toward(_cards[k].modulate.a, 1.0 if on else 0.0, dt * (1.0 if on else 4.0))

func _near(x: float) -> float: return Garden.nearest(x, view._cam.position.x)

func _say(s: String, at: Vector2, size_: int, c: Color, width := 700.0) -> void:
	var font := get_theme_font("font", "Label")
	var from := at - Vector2(width * 0.5, 0)
	draw_string_outline(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, size_, 9, Color("12062b"))
	draw_string(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, size_, c)

func _draw() -> void:
	if view == null: return
	var cam := get_viewport().get_canvas_transform()
	var seats := _seats()
	var near := {}
	for k in seats.size():
		var v := _venue_at(view.sim.fighters[k])
		if not v.is_empty(): near[v.id] = k
	var wet: bool = near.has("class") or near.has("skin")
	for v in VENUES:
		if v.id in ["class", "skin"] and not wet or v.id == "lair" and not near.has("lair"): continue      # the pool only shows its own name until someone steps in
		var at: Vector2 = cam * Vector2(_near(v.x), v.y - v.get("sign", 305.0))
		if near.has(v.id): at.y = maxf(at.y, 126.0)      # clear of the title
		_say(v.name, at, 28, v.colour.lightened(0.35), 340)
		if near.has(v.id): _say(_status(v.id, near[v.id]), at + Vector2(0, 26), 19, Color("f4ecff"), 700)
		if near.has(v.id):
			_say("▼ press down to set up a match" if v.id in ["ffa", "teams"] else "▼ press down: add a bot" if v.id == "bots" else "▼ press down", at + Vector2(0, 52), 21, Content.accent(), 340)
	# What each player at the pool has chosen, over their head.
	for k in seats.size():
		var f: SimFighter = view.sim.fighters[k]
		var here: String = _venue_at(f).get("id", "")
		if not here in ["class", "skin"]: continue
		var s: Dictionary = slots[seats[k]]
		var now: String = Content.classes().values()[s["class"]].name if here == "class" else "No outfit" if s.skin == "" else Achievements.skins()[s.skin].name
		_say(now, cam * (f.pos - Vector2(0, f.half.y + 62.0)) - Vector2(0, 34 + (k % 2) * 44), 28, Color.WHITE, 420)    # two heights, so neighbours do not overlap
	if not wet: _say("Mirror Pool", cam * Vector2(_near(POOL_AT.x), POOL_AT.y - 470.0), 28, Style.CYAN.lightened(0.35), 340)
	var mid := size.x * 0.5
	_say("FRAY", Vector2(mid, 74), 52, Color("ffffff"))
	var line := ""
	if seats.is_empty(): line = "Press Space or / to enter" if Input.get_connected_joypads().is_empty() else "Press %s on the controller, or Space, to enter" % Prompts.btn("jump", LocalInput.new("pad", Input.get_connected_joypads()[0]))
	_say(line, Vector2(mid, size.y - 40), 28, Color("ffffff"), size.x)
