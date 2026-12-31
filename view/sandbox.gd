class_name Sandbox extends Control
## Practice overlay: damage readouts, shot paths come from the match view, and a menu to try any class and patch.
## Offline only, so unlike the other views it changes the simulation directly.
signal change_class(who: int, class_id: String)
const GAP := 150               # ticks without damage before a new count starts
const STEADY := ["zone", "burn", "poison", "decay", "fray", "drown"]   # damage that comes a little every tick
const LULL := 20               # ticks without any before its number lets go
const BESIDE := Vector2(95, -30)   # where that number sits, clear of the ones that shots throw up
const COLS := 5
const TALL := 39.0             # height of a row, so every skill fits
const HEAD := 4                # menu entries before the patches
var view: MatchView
var dev: LocalInput              # whoever has the menu
var _crew: Array
var _ids_of: Array               # each player's fighter id
var _who := 0                    # which of the crew the menu is changing
var open := false
var motion := Dummy.Motion.WALK
var tally := {}                # fighter id -> {total, hits, last, from, till, note}
var _floats := []
var _steady := {}              # fighter id -> the one number its steady damage adds up in
var _over := Node2D.new()
var _cursor := 0
var _prev: SimInput
var _ids: Array
var _living := 0               # how many of _ids are still in matches; the rest are the graveyard

func setup(v: MatchView, crew: Array, ids: Array, motion_: int) -> void:
	view = v
	_crew = crew
	_ids_of = ids
	dev = crew[0].dev
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_ids = Content.patches().keys().filter(func(id): return Content.patches()[id].get("needs", "") != "team")
	var grave := _ids.filter(func(id): return Content.patches()[id].get("grave", false))
	_ids = _ids.filter(func(id): return not id in grave)
	_living = _ids.size()
	_ids.append_array(grave)
	_over.z_index = 20
	view._world.add_child(_over)
	_over.draw.connect(_draw_world)
	view._hud.visible = false
	view.stepped.connect(_on_step)
	set_motion(motion_)
	for k in crew.size():
		pick(k)
		set_cards(crew[k].get("cards", []))
	pick(0)

func me() -> SimFighter: return view.sim.fighters[_ids_of[_who]]

## Hands the menu to one of the players.
func pick(k: int) -> void:
	_who = k
	dev = _crew[k].dev

func set_motion(m: int) -> void:
	motion = m as Dummy.Motion
	view.sources[3].motion = motion

func set_cards(cards: Array) -> void:
	# A change of size grows from the feet: grown from the middle, you sink through the floor and fall out.
	var feet := me().pos.y + me().half.y
	me().cards = cards.duplicate()
	view.sim._recompute(me())
	me().pos.y = feet - me().half.y - 1.0
	me().vel = Vector2.ZERO
	me().hp = me().stats.max_hp
	me().ammo = int(me().stats.ammo)
	me().reload_t = 0
	me().charged = false

## What the gun does on paper, before armour, misses and effects.
static func gun(s: Dictionary) -> Dictionary:
	var n := int(s.ammo)
	var empty: float = (n - 1) * s.fire_gap
	var hit: float = s.damage * (1.0 + s.bulk * maxf(0.0, s.max_hp - 100.0))
	var clip: float = hit * int(s.pellets) * (n + s.last_shot)
	return {"hit": hit, "pellets": int(s.pellets), "ammo": n, "empty": empty, "clip": clip, "dps": clip / (empty + s.reload),
		"reach": s.shot_speed * s.shot_speed / ((Tuning.FEELS[Tweaks.values().feel].shot_pull) / s.range)}

func _on_step(events: Array) -> void:
	var sim := view.sim
	for e in events:
		if e.type == "damage" and e.id in [1, 2, 3]: _count(e, sim.tick)
		elif e.type == "burst" and tally.has(e.id):
			var t: Dictionary = tally[e.id]
			t.note = "Burst in %.1f s" % ((t.till - t.from) / 60.0)
	for id in _steady.keys():
		if sim.tick - _steady[id].till > LULL: _steady.erase(id)      # it floats off like the others
		else:
			_steady[id].t = -1
			_steady[id].pos = sim.fighters[id].pos + BESIDE
	for f in _floats: f.t += 1
	_floats = _floats.filter(func(f): return f.t < 55)

func _count(e: Dictionary, tick: int) -> void:
	var t: Dictionary = tally.get(e.id, {})
	if t.is_empty() or tick - t.till > GAP or t.note != "":
		t = {"total": 0.0, "hits": 0, "last": 0.0, "from": tick, "till": tick, "note": ""}
		tally[e.id] = t
	t.total += e.amount
	t.till = tick
	if e.kind in STEADY:
		_add_steady(e, tick)
		t.last = _steady[e.id].sum
		return
	t.hits += 1
	t.last = e.amount
	_float(e.pos, e.amount, {"chain": Color("bcd8f5"), "explode": Color("ffcf8a")}.get(e.kind, Color("fff2de")))

func _float(at: Vector2, amount: float, c: Color) -> void:
	_floats.append({"pos": at + Vector2(randf_range(-30, 30), -50), "text": _num(amount), "c": c, "t": 0})

## Clouds, fire and poison hurt 60 times a second: one number beside the target counts it all up.
func _add_steady(e: Dictionary, tick: int) -> void:
	if not _steady.has(e.id):
		_steady[e.id] = {"pos": e.pos + BESIDE, "sum": 0.0, "t": 0, "till": tick}
		_floats.append(_steady[e.id])
	var n: Dictionary = _steady[e.id]
	n.sum += e.amount
	n.till = tick
	n.text = "%d" % maxi(1, roundi(n.sum))
	n.c = _steady_colour(e)

func _steady_colour(e: Dictionary) -> Color:
	if e.kind == "zone":
		for z in view.sim.zones:
			if z.owner == e.by and z.kind in ["toxic", "tesla", "saw", "horizon"] and z.pos.distance_to(e.pos) < z.radius + 60.0: return ZoneView.LOOK[z.kind]
	return {"burn": Color("ffb35c"), "poison": Color("7fe08a")}.get(e.kind, Color("fff2de"))

static func _num(v: float) -> String:
	return "%d" % roundi(v) if v >= 9.95 or is_equal_approx(v, roundf(v)) else "%.1f" % v

func readout(id: int) -> String:
	if not tally.has(id): return "Hit me"
	var t: Dictionary = tally[id]
	var secs := maxf(1.0, (t.till - t.from) / 60.0)
	return "Last %s   Total %s   %s a second" % [_num(t.last), _num(t.total), _num(t.total / secs)]

func _draw_world() -> void:
	var font := get_theme_font("font", "Label")
	var sim := view.sim
	for id in [1, 2, 3]:
		var f := sim.fighters[id]
		if not f.alive: continue
		# The two still dummies stand close together, so their readouts sit at different heights.
		var at := f.pos + Vector2(-300, -160 - (80 if id == 2 else 0))
		_say(font, at, readout(id), 26, Color("fff2de"))
		var note: String = tally[id].note if tally.has(id) and tally[id].note != "" else "%d px away" % roundi(f.pos.distance_to(me().pos))
		_say(font, at + Vector2(0, 28), note, 21, Color("cdbad6"))
	for n in _floats:
		var c: Color = n.c
		c.a = clampf((55 - n.t) / 20.0, 0.0, 1.0)
		_say(font, n.pos + Vector2(-300, -n.t * 1.6), n.text, 44, c)

func _say(font: Font, at: Vector2, s: String, size_: int, c: Color) -> void:
	_over.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, 600, size_, 10, Color(0.11, 0.07, 0.15, c.a))
	_over.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, 600, size_, c)

# --- Menu --------------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo(): return
	var tab: bool = (ev is InputEventKey and ev.keycode == KEY_TAB) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_Y)
	var esc: bool = (ev is InputEventKey and ev.keycode == KEY_ESCAPE) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START)
	if open and (tab or esc): _toggle()
	elif tab and view.running:
		pick(_asker(ev))
		_toggle()
	else: return
	get_viewport().set_input_as_handled()

## Whose button that was: their menu opens.
func _asker(ev: InputEvent) -> int:
	for k in _crew.size():
		var d: LocalInput = _crew[k].dev
		if (ev is InputEventKey and d.kind != "pad") or (ev is InputEventJoypadButton and d.kind == "pad" and d.pad == ev.device): return k
	return _who

func _toggle() -> void:
	open = not open
	view.running = not open
	_prev = dev.frame(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or dev.kind != "mouse" else Input.MOUSE_MODE_CONFINED

func _input(ev: InputEvent) -> void:
	if open and ev is InputEventMouseMotion:
		for i in HEAD + _ids.size():
			if _cell(i).has_point(ev.position): _cursor = i

func _process(_dt: float) -> void:
	_over.queue_redraw()
	queue_redraw()
	if not open: return
	var f := dev.frame(true)
	var p := _prev
	_prev = f
	var n := HEAD + _ids.size()
	if f.mx > 64 and p.mx <= 64: _move(1, 0)
	if f.mx < -64 and p.mx >= -64: _move(-1, 0)
	if f.my > 64 and p.my <= 64: _move(0, 1)
	if f.my < -64 and p.my >= -64: _move(0, -1)
	var hit := f.buttons & ~p.buttons
	if hit & SimInput.BLOCK: press(_cursor, -1)
	elif hit & (SimInput.JUMP | SimInput.SHOOT): press(_cursor, 1)

func press(i: int, dir: int) -> void:
	match i:
		0:
			var all := Content.classes().keys()
			change_class.emit(_who, all[posmod(all.find(me().class_id) + dir, all.size())])
		1: set_motion(posmod(motion + dir, Dummy.LABELS.size()))
		2: set_cards([])
		3: _toggle()
		_:
			var id: String = _ids[i - HEAD]
			var cards := me().cards.duplicate()
			if dir < 0: cards.erase(id)
			elif cards.count(id) < int(Content.patches()[id].get("max", 3)): cards.append(id)
			set_cards(cards)

## The living fill a grid; the graveyard is a single column to its right.
func _move(dx: int, dy: int) -> void:
	var first := HEAD + _living
	var dead := _ids.size() - _living
	if _cursor >= first:
		var row := _cursor - first
		if dy != 0: _cursor = first + posmod(row + dy, dead)
		elif dx < 0: _cursor = mini(first - 1, HEAD + row * COLS + COLS - 1)
		else: _cursor = mini(first - 1, HEAD + row * COLS)
		return
	if dx != 0:
		var row := (_cursor - HEAD) / COLS
		if dx > 0 and _cursor >= HEAD and (_cursor - HEAD) % COLS == COLS - 1 and row < dead: _cursor = first + row
		else: _cursor = posmod(_cursor + dx, first)
		return
	# The commands sit on a row of their own above the grid.
	var col := (_cursor - HEAD) % COLS if _cursor >= HEAD else _cursor
	if _cursor < HEAD: _cursor = HEAD + col if dy > 0 else HEAD + col + (_living - 1 - col) / COLS * COLS
	elif _cursor + dy * COLS >= HEAD and _cursor + dy * COLS < first: _cursor += dy * COLS
	else: _cursor = mini(col, HEAD - 1)

func _cell(i: int) -> Rect2:
	var w := minf(440.0, (size.x - 60.0) / (COLS + 1))
	var left := size.x * 0.5 - w * (COLS + 1) * 0.5
	if i >= HEAD + _living:
		return Rect2(left + w * COLS + 20, 146 + (1 + i - HEAD - _living) * TALL + 12, w - 10, TALL - 4)
	return Rect2(left + (i - HEAD if i >= HEAD else i) % COLS * w, 146 + ((i - HEAD) / COLS + 1 if i >= HEAD else 0) * TALL + (12 if i >= HEAD else 0), w - 10, TALL - 4)

func _text(s: String, at: Vector2, width: float, size_: int, c: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := get_theme_font("font", "Label")
	draw_string_outline(font, at, s, align, width, size_, 8, Color("1d1226"))
	draw_string(font, at, s, align, width, size_, c)

func _draw() -> void:
	if view == null: return
	var g := gun(me().stats)
	if not open:
		_text("Firing range", Vector2(0, 50), size.x, 34, Content.accent())
		_text(gun_line(g), Vector2(0, 86), size.x, 24, Color("fff2de"))
		_text("%s: classes, patches and targets     %s: pause or leave" % [Prompts.btn("menu"), Prompts.btn("start")], Vector2(0, size.y - 24), size.x, 24, Color("cdbad6"))
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d1226e8"))
	_text("Try things out", Vector2(0, 80), size.x, 46, Content.accent())
	_text("%s or click adds, %s removes, %s closes" % [Prompts.btn("jump", dev), Prompts.btn("block", dev), Prompts.btn("menu", dev)], Vector2(0, 122), size.x, 24, Color("cdbad6"))
	var top := [("Class: " if _crew.size() == 1 else "P%d class: " % (_who + 1)) + Content.classes()[me().class_id].name, "Target " + Dummy.LABELS[motion], "Remove all patches", "Back to the range"]
	for i in HEAD + _ids.size():
		var r := _cell(i)
		var on := i == _cursor
		var s: String
		var have := 0
		var tint := Content.accent()
		var pic: Texture2D = null
		if i < HEAD: s = top[i]
		else:
			var c: Dictionary = Content.patches()[_ids[i - HEAD]]
			have = me().cards.count(_ids[i - HEAD])
			pic = Content.icon(_ids[i - HEAD])
			tint = PatchCard.RARITY[c.get("rarity", "common")][1].darkened(0.15)
			s = c.name + ("  x%d" % have if have else "")
		draw_rect(r, tint.darkened(0.35) if have else Color("33223f"))
		draw_rect(Rect2(r.position, Vector2(8, r.size.y)), tint)
		if on: draw_rect(r, Color("fff2de"), false, 4.0)
		if pic != null: draw_texture_rect(pic, Rect2(r.position + Vector2(13, 2), Vector2(31, 31)), false)
		_text(s, r.position + Vector2(20 if pic == null else 52, 25), r.size.x - (28 if pic == null else 58), 21, Color("fff2de"), HORIZONTAL_ALIGNMENT_LEFT)
	if _ids.size() > _living:
		var g0 := _cell(HEAD + _living)
		_text("Graveyard", g0.position + Vector2(0, -20), g0.size.x, 28, Color("8f86a8"))
	if _cursor >= HEAD:
		var id: String = _ids[_cursor - HEAD]
		_text(Content.patches()[id].text, Vector2(0, size.y - 130), size.x, 28, Color("fff2de"))
	_text(gun_line(g), Vector2(0, size.y - 70), size.x, 26, Content.accent())

static func gun_line(g: Dictionary) -> String:
	return "%s damage a shot%s     %d shots in %.1f s     %s damage a reload     %s a second on average     reaches %d px" % [_num(g.hit),
		" x%d" % g.pellets if g.pellets > 1 else "", g.ammo, g.empty, _num(g.clip), _num(g.dps), roundi(g.reach)]
