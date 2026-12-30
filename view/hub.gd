class_name Hub extends Lobby
## The sky garden: the lobby as a place. Walk to a venue and press down to use it.
## A match starts when everyone stands in the same gate. Shares its seats and options with the classic menu.
signal classic                 # unused while the garden is the lobby; Main still listens
const REACH := 115.0
const VENUES := [
	# Each on its own island, every gap small enough for a single jump.
	{"id": "class", "x": -570.0, "y": 330.0, "name": "Armory", "colour": Style.CYAN},
	{"id": "skin", "x": -1060.0, "y": 180.0, "name": "Mirror Pool", "colour": Style.CYAN},
	{"id": "menu", "x": 560.0, "y": 480.0, "name": "Settings", "colour": Style.CYAN},
	{"id": "ffa", "x": 940.0, "y": 330.0, "name": "Free-for-All", "colour": Style.PINK},
	{"id": "teams", "x": 1380.0, "y": 180.0, "name": "Team Temple", "colour": Style.PINK},
	{"id": "range", "x": 0.0, "y": -240.0, "name": "Firing Range", "colour": Style.PINK},
]
var home: Node                 # where the garden's world is added
var view: MatchView
var _down := {}
var _target := 0
var _armory: Armory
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
	_build_sheet()
	for s in humans(): _close_gate(s)

func _exit_tree() -> void:
	if view != null: view.queue_free()

func _seats() -> Array: return range(4).filter(func(i): return slots[i] != null)

## Rebuilds the world for the current players, leaving everyone where they stood.
func _build() -> void:
	var was := {}
	if view != null:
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
	view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": opts.jumps,
		"arenas": [Content.hub_arena()]}), sources, colours)
	home.add_child(view)
	for i in sources.size():
		if was.has(sources[i]): view.sim.fighters[i].pos = was[sources[i]]
	# The practice target waits at the shrine, and the camera only shows it when someone is up there.
	_target = sources.size() - 1
	view.unframed = [_target]
	var g := Garden.new()
	g.venues = VENUES
	g.sim = view.sim
	view._world.add_child(g)
	view._world.move_child(g, 0)
	_armory = Armory.new()
	_armory.x = VENUES.filter(func(v): return v.id == "class")[0].x
	_armory.foot = VENUES.filter(func(v): return v.id == "class")[0].y
	view._world.add_child(_armory)
	# The water hangs just under the pool's surface.
	var skin: Dictionary = VENUES.filter(func(v): return v.id == "skin")[0]
	var pool := MirrorPool.new(Rect2(skin.x - 220.0, skin.y, 440.0, 150.0))
	pool.sim = view.sim
	view._world.add_child(pool)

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
	var dummy: SimFighter = view.sim.fighters[_target]
	if dummy.pos.y > -100.0: dummy.pos = Vector2(view.sim.arena().spawns[_target].x, -280.0)
	# Nobody is lost in the clouds: anyone who drops off is set back on the landing.
	for f in view.sim.fighters:
		if f.alive and f.pos.y > 900.0:
			f.pos = Vector2(0, 420)
			f.vel = Vector2.ZERO
	_readouts(dt)
	queue_redraw()

func _venue_at(f: SimFighter) -> Dictionary:
	for v in VENUES:
		if absf(f.pos.x - v.x) < REACH and f.pos.y <= v.y and f.pos.y > v.y - 230.0: return v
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
		"class":
			s["class"] = posmod(s["class"] + 1, 4)
			_redress(s, seat)
			_armory.change()
		"skin":
			var open := [""] + Achievements.skins().keys().filter(func(k): return Achievements.unlocked(k, progress))
			s.skin = open[posmod(open.find(s.skin) + 1, open.size())]
			_redress(s, seat)
		"bots":
			opts.bots = posmod(_waiting() + 1, 5 - _seats().size())
		"range":
			set_process(false)
			practice.emit(s.device, Content.classes().keys()[s["class"]], Content.COLOURS[seat], worn(s))
			return true
		"menu":
			s.in_opts = true
			s.opt = 0
		"ffa", "teams": _open_gate(s, id)
	return false

# --- Settings ----------------------------------------------------------------
# The Settings island only changes settings. Games start at the gates.

## The rows, as the options they stand for. The gate picks the mode, so it is not listed.
const SETTINGS := [NAME_ROW, 1, 10, 2, 3, 4, 5, 6, 7, 8, 9]
const NAME_ROW := -1

func close_options() -> bool:
	var open := humans().filter(func(s): return s.in_opts and s.edit == null and s.device.kind != "pad")
	for s in open: _close_settings(s)
	return not open.is_empty()

func _close_settings(s: Dictionary) -> void:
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
	var hit := f.buttons & ~p.buttons
	var ok := (hit & SimInput.JUMP) != 0
	var back := (hit & SimInput.BLOCK) != 0
	if s.edit != null:
		if s.device.kind == "pad": _edit_pad(s, dx, dy, ok, back)
		return
	if back:
		_close_settings(s)
		return
	if s.has("gate"):
		_gate_input(s, dx, dy, ok)
		return
	s.opt = posmod(s.opt + dy, SETTINGS.size())
	var row: int = SETTINGS[s.opt]
	if row == NAME_ROW:
		if dx != 0: _cycle_name(s, dx)
		if ok: s.edit = "A" if s.device.kind == "pad" else ""
	elif dx != 0 or ok:
		_change_opt(row, dx if dx != 0 else 1)
		view.sim.config.jumps = opts.jumps
		for fighter in view.sim.fighters: view.sim._recompute(fighter)

func _refresh_sheet() -> void:
	var who := humans().filter(func(s): return s.in_opts)
	_sheet.visible = not who.is_empty()
	if who.is_empty(): return
	var s: Dictionary = who[0]
	if s.has("gate"):
		_gate_sheet(s)
		return
	var all := option_text()
	var lines := ["[font_size=40]Settings[/font_size]", ""]
	for i in SETTINGS.size():
		var row: int = SETTINGS[i]
		var label := "Your name" if row == NAME_ROW else "Your health and damage" if row == 9 else "Round format" if row == 10 else str(all[row][0])
		var value := ""
		if row == NAME_ROW: value = shown_name(s, slots.find(s)) if s.edit == null else s.edit + "_"
		elif row == 9: value = "%d%%" % s.handicap
		elif row == 10: value = "BO2" if opts.get("bo2", false) else "BO1"
		else: value = all[row][1]
		if who.any(func(o): return o.opt == i):
			lines.append("[bgcolor=#ff4fd833][color=#%s]  %s     ◀ %s ▶  [/color][/bgcolor]" % [Content.accent().to_html(false), label, value])
		else: lines.append("[color=#e8ddff]%s     %s[/color]" % [label, value])
	var help := "Up and down to choose, left and right to change, jump on your name to add one, block to close"
	if s.edit != null: help = "Type a name, then Enter" if s.device.kind != "pad" else "Up/down letter, right adds, left removes, A saves"
	lines.append_array(["", "[font_size=20][color=#cdbad6]%s[/color][/font_size]" % help])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

# --- Starting a match --------------------------------------------------------
# Down in a gate opens its match panel. Nothing starts until Start is chosen there.

func _open_gate(s: Dictionary, id: String) -> void:
	s.gate = id
	s.in_opts = true
	s.opt = 0
	opts.mode = 1 if id == "teams" else 0
	# Alone, at least one bot has to play.
	if humans().size() < 2: opts.bots = maxi(opts.bots, 1)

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
	var step := dx if dx != 0 else 1
	match rows_[s.opt]:
		"bots":
			if dx != 0 or ok:
				var least := 1 if humans().size() < 2 else 0
				opts.bots = least + posmod(mini(opts.bots, 4 - humans().size()) - least + step, 5 - humans().size() - least)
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
	var help := "Up and down to choose, left and right to change, jump on Start to play, block to close"
	if not _all_in(s.gate): help = "Waiting for everyone to step into the gate. Block to close"
	lines.append_array(["", "[font_size=20][color=#cdbad6]%s[/color][/font_size]" % help])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

func _status(id: String) -> String:
	match id:
		"bots": return "Bots: %d" % _waiting()
		"ffa": return "Everyone for themselves"
		"teams": return "2 v 2"
		"class": return "Change class"
		"skin": return "Change skin"
		"range": return "Practice"
	return "Your name and match settings"

## A stat card floats beside anyone standing in the Armory.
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
				_cards[k].show_fighter(f)
				var at: Vector2 = cam * Vector2(_armory.x, _armory.foot - 280.0)
				var side := 1.0 if inside % 2 == 0 else -1.0
				var want := at + Vector2(150.0 if side > 0 else -150.0 - StatCard.SIZE.x, -StatCard.SIZE.y * 0.5 + (inside / 2) * 340.0)
				_cards[k].position = want.clamp(Vector2(16, 140), size - StatCard.SIZE - Vector2(16, 90))
				inside += 1
		_cards[k].modulate.a = move_toward(_cards[k].modulate.a, 1.0 if on else 0.0, dt * (1.0 if on else 4.0))
	_armory.occupied(inside > 0)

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
	for v in VENUES:
		var at: Vector2 = cam * Vector2(v.x, v.y - 305.0)
		_say(v.name, at, 28, v.colour.lightened(0.35), 340)
		if near.has(v.id): _say(_status(v.id), at + Vector2(0, 26), 19, Color("f4ecff"), 340)
		if near.has(v.id):
			_say("▼ press down to set up a match" if v.id in ["ffa", "teams"] else "▼ press down: add a bot" if v.id == "bots" else "▼ press down", at + Vector2(0, 52), 21, Content.accent(), 340)
			if v.id in ["class", "skin"]:
				var s: Dictionary = slots[seats[near[v.id]]]
				var now: String = Content.classes().values()[s["class"]].name if v.id == "class" else ("No skin" if s.skin == "" else Achievements.skins()[s.skin].name)
				_say(now, at + Vector2(0, -30), 24, Color.WHITE, 340)
	var mid := size.x * 0.5
	_say("FRAY", Vector2(mid, 74), 52, Color("ffffff"))
	var line := ""
	if seats.is_empty(): line = "Press jump to enter: Space, / or controller A"
	_say(line, Vector2(mid, size.y - 40), 28, Color("ffffff"), size.x)
