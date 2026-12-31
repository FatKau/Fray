class_name PadEditor extends Node2D
## The level editor on a controller. The left stick moves a pointer; jump picks a piece up and puts it down; the right
## stick resizes what is picked. Everything else is in lists. Touching the mouse brings the mouse panel back.
var ed: LevelEditor
var on := false                # a controller was used last
var at := Vector2.ZERO         # the pointer, on the map
var holding := false
var menu: PadMenu
var keys: PadKeys
var fake: Dictionary = {}      # buttons and axes pressed by a test
var _was := {}
var _repeat := {}
var _grow := Vector2.ZERO
var _growing := false
var _ui := CanvasLayer.new()
var _legend := Label.new()
var _name := Label.new()
var _centre := CenterContainer.new()

const BTN := {"ok": JOY_BUTTON_A, "no": JOY_BUTTON_B, "add": JOY_BUTTON_X, "piece": JOY_BUTTON_Y, "start": JOY_BUTTON_START, "undo": JOY_BUTTON_BACK,
	"out": JOY_BUTTON_LEFT_SHOULDER, "in": JOY_BUTTON_RIGHT_SHOULDER, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN}

func _ready() -> void:
	z_index = 30
	_ui.layer = 21
	add_child(_ui)
	_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_centre)
	for l in [_legend, _name]:
		l.theme = load(Content.asset("res://content/ui/theme.tres"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 24)
		_ui.add_child(l)
	_legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_legend.offset_top = -84
	_legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_name.offset_top = 18
	# Whatever is still held from the menu before does not count.
	for b in BTN: _was[b] = _held(b)

func _held(b: String) -> bool:
	return fake.get(b, false) or Input.get_connected_joypads().any(func(p): return Input.is_joy_button_pressed(p, BTN[b]))

func _hit(b: String) -> bool: return _held(b) and not _was.get(b, false)

func _stick(right: bool) -> Vector2:
	if fake.has("right_stick" if right else "stick"): return fake["right_stick" if right else "stick"]
	for p in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(p, JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X), Input.get_joy_axis(p, JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y))
		if v.length() > 0.22: return v.limit_length(1.0)
	return Vector2.ZERO

## One step at a time in a list, again and again while held.
func _steps(dt: float, sticks := true) -> Vector2i:
	var s := _stick(false) if sticks else Vector2.ZERO
	if absf(s.x) > absf(s.y): s.y = 0.0
	else: s.x = 0.0
	var out := Vector2i.ZERO
	for d in [["left", s.x < -0.55, Vector2i.LEFT], ["right", s.x > 0.55, Vector2i.RIGHT], ["up", s.y < -0.55, Vector2i.UP], ["down", s.y > 0.55, Vector2i.DOWN]]:
		if not (_held(d[0]) or d[1]):
			_repeat[d[0]] = -1.0
			continue
		var t: float = _repeat.get(d[0], -1.0)
		if t < 0.0:
			out += d[2]
			_repeat[d[0]] = 0.38
		else:
			_repeat[d[0]] = t - dt
			if t - dt <= 0.0:
				out += d[2]
				_repeat[d[0]] = 0.07
	return out

func _process(dt: float) -> void:
	if ed == null or ed.map == null: return
	if not on:
		if BTN.keys().any(_held) or _stick(false) != Vector2.ZERO or _stick(true) != Vector2.ZERO: _turn_on()
	if on: _tick(dt)
	for b in BTN: _was[b] = _held(b)
	visible = on
	_legend.visible = on
	_name.visible = on and menu == null and keys == null
	queue_redraw()

func _turn_on() -> void:
	on = true
	at = ed._cam.position
	ed.pad_mode(true)

## The mouse was moved.
func turn_off() -> void:
	if not on or menu != null or keys != null: return
	on = false
	_drop()
	ed.pad_mode(false)

func _tick(dt: float) -> void:
	var ok := _hit("ok")
	var no := _hit("no")
	if keys != null or menu != null:
		var s := _steps(dt)
		if keys != null: keys.nav(s.x, s.y, ok, no, _hit("start"))
		else: menu.nav(s.x, s.y, ok, no or _hit("start"))
		_help()
		return
	# The pointer, and the view with it once it nears the edge.
	var move := _stick(false)
	at += move * move.length() * 780.0 / ed._cam.zoom.x * dt
	var step := Vector2(_steps(dt, false)) * 10.0
	if step != Vector2.ZERO:
		if ed.picked != null and not holding:
			ed._remember()
			ed.picked.position += step
			ed._touch()
			at += step
		else: at += step
	if holding: ed._drag(at)
	var room := get_viewport_rect().size * 0.33 / ed._cam.zoom.x
	ed._cam.position = ed._cam.position.clamp(at - room, at + room)
	if _held("in"): ed._cam.zoom *= 1.0 + dt * 1.2
	if _held("out"): ed._cam.zoom /= 1.0 + dt * 1.2
	ed._cam.zoom = Vector2.ONE * clampf(ed._cam.zoom.x, 0.2, 1.6)
	var r := _stick(true)
	if ed.picked != null and "size" in ed.picked: _resize(r, dt)
	else: 
		ed._cam.position += r * 900.0 / ed._cam.zoom.x * dt
		if r != Vector2.ZERO: at = at.clamp(ed._cam.position - room, ed._cam.position + room)
	if ok:
		if holding: _drop()
		else:
			var under := ed.piece_at(at)
			ed._select(under)
			if under == null: _add_menu()
			else:
				ed._remember()
				ed._edges = Vector2i.ZERO
				ed._grab = at - under.position
				holding = true
	elif no:
		if holding:
			_drop()
			ed.undo()
		elif ed.picked != null: ed._select(null)
		else: _main_menu()
	elif _hit("add"):
		_drop()
		_add_menu()
	elif _hit("piece"):
		_drop()
		if ed.picked == null: ed._select(ed.piece_at(at))
		if ed.picked != null: _piece_menu()
	elif _hit("undo"):
		holding = false
		ed.undo()
	elif _hit("start"):
		_drop()
		_main_menu()
	_help()

func _drop() -> void:
	if not holding: return
	holding = false
	ed._refresh_props()
	ed._touch()

func _resize(r: Vector2, dt: float) -> void:
	if r == Vector2.ZERO:
		if _growing: ed._touch()
		_growing = false
		_grow = Vector2.ZERO
		return
	if not _growing: ed._remember()
	_growing = true
	if ed.picked is ArenaBlock and ed.picked.one_way: r.y = 0.0
	_grow += r * r.length() * 520.0 * dt
	var by := (_grow / 10.0).round() * 10.0      # both edges are on the grid
	if by == Vector2.ZERO: return
	_grow -= by
	ed.picked.size = (ed.picked.size + by).clamp(Vector2(20, 20), Vector2(4000, 2000))
	ed.picked.queue_redraw()

# --- Lists -------------------------------------------------------------------

func open_menu(title: String, rows: Array, to := Callable()) -> void:
	close_menu()
	menu = PadMenu.new(title, rows)
	menu.back.connect(func():
		close_menu()
		if to.is_valid(): to.call())
	_centre.add_child(menu)

func close_menu() -> void:
	if menu != null: menu.queue_free()
	menu = null

func ask(title: String, was: String, then: Callable) -> void:
	close_menu()
	keys = PadKeys.new(title, was)
	keys.done.connect(func(t):
		_close_keys()
		then.call(t))
	keys.back.connect(_close_keys)
	_centre.add_child(keys)

func _close_keys() -> void:
	if keys != null: keys.queue_free()
	keys = null

const ABOUT := {"Solid": "Ground and walls", "Ledge": "Jump up through it, drop down through it", "Vanishing": "Goes when stood on", "Timed": "Comes and goes on a beat", "Belt": "Carries players along",
	"Ghost": "Only holds up loose blocks", "Loose block": "Can be pushed and shot", "Pillar": "Topples when shot", "Hanging block": "Drops when the small block above it is shot", "Spring": "Throws players up",
	"Portal pair": "In one, out of the other", "Power-up": "Where power-ups appear", "Start": "Where a player begins. Needs 4"}

func _add_menu() -> void:
	open_menu("Add a piece", LevelEditor.PIECES.map(func(p): return {"text": "%s:  %s" % [p, ABOUT[p]], "picture": func(): return PiecePicture.new(p, Vector2(420, 300), ed.map, ed.next_link()), "ok": func():
		close_menu()
		ed.add_piece(p, at)
		if p == "Portal pair": return
		ed._edges = Vector2i.ZERO
		ed._grab = at - ed.picked.position
		holding = true}))

func _piece_menu() -> void:
	var rows := [
		{"text": "Move", "ok": func():
			close_menu()
			ed._remember()
			ed._edges = Vector2i.ZERO
			ed._grab = at - ed.picked.position
			holding = true},
		{"text": "Copy", "ok": func():
			close_menu()
			ed.copy_piece()
			ed._grab = at - ed.picked.position
			holding = true},
		{"text": "Copy to the other side", "ok": func():
			close_menu()
			ed.copy_piece(true)},
		{"text": "Delete", "ok": func():
			close_menu()
			ed.delete_piece()}]
	for r in ed.prop_rows().slice(2):
		rows.append({"text": r[0], "value": func(): return str(roundi(ed.picked.get(r[1]) if r[2] < 0 else ed.picked.get(r[1])[r[2]])),
			"turn": func(d: int):
				var v: float = ed.picked.get(r[1]) if r[2] < 0 else ed.picked.get(r[1])[r[2]]
				ed._set_prop(r[1], r[2], clampf(v + d * r[5], r[3], r[4]))})
	if ed.picked is ArenaCrate: rows.append(_switch("Hangs from a cable", "hung"))
	if ed.picked is ArenaBlock and ed.picked.one_way and ed.picked.pulse < 0: rows.append(_switch("Vanishes when stood on", "fades"))
	open_menu("This piece", rows)

func _switch(text: String, prop: String) -> Dictionary:
	return {"text": text, "value": func(): return "Yes" if ed.picked.get(prop) else "No", "turn": func(_d):
		ed._remember()
		ed.picked.set(prop, not ed.picked.get(prop))
		ed.picked.queue_redraw()
		ed._touch()}

func _main_menu() -> void:
	var rows := [
		{"text": "Carry on building", "ok": close_menu},
		{"text": "Play it", "ok": func():
			close_menu()
			ed._test()},
		{"text": "Save", "ok": func():
			close_menu()
			ed.save()},
		{"text": "Name", "value": func(): return ed.map.title, "ok": func(): ask("Name this level", ed.map.title, ed.rename), "turn": func(_d): pass},
		{"text": "Undo", "ok": ed.undo}]
	for f in LevelEditor.MAP_FIELDS:
		rows.append({"text": f[1], "value": func(): return str(snappedf(ed.map.get(f[0]), 0.01)), "turn": func(d: int): ed.set_field(f[0], clampf(ed.map.get(f[0]) + d * f[4], f[2], f[3]))})
	if ed.is_mine(): rows.append({"text": "Delete this level", "ok": func():
		open_menu("Delete %s for good?" % ed.map.title, [{"text": "Keep it", "ok": _main_menu}, {"text": "Delete it", "ok": func():
			close_menu()
			ed.delete_level()}], _main_menu)})
	rows.append({"text": "Leave", "ok": _leave})
	open_menu(ed.map.title, rows)

func _leave() -> void:
	if not ed.dirty:
		ed.closed.emit()
		return
	open_menu("Save %s first?" % ed.map.title, [
		{"text": "Save and leave", "ok": func(): if ed.save(): ed.closed.emit()},
		{"text": "Leave without saving", "ok": func(): ed.closed.emit()},
		{"text": "Stay", "ok": close_menu}], _main_menu)

# --- Drawing -----------------------------------------------------------------

func _help() -> void:
	var ps := Prompts.style() == "ps"
	var n := {"ok": "X", "no": "Circle", "add": "Square", "piece": "Triangle", "start": "Options", "undo": "Share", "zoom": "L1/R1"} if ps else {"ok": "A", "no": "B", "add": "X", "piece": "Y", "start": "Menu", "undo": "View", "zoom": "LB/RB"}
	var t := ""
	if keys != null: t = "%s: letter    %s: delete    %s: done" % [n.ok, n.no, n.start]
	elif menu != null: t = "%s: choose    left and right: change    %s: back" % [n.ok, n.no]
	elif holding: t = "%s: put it down    right stick: resize    %s: cancel" % [n.ok, n.no]
	elif ed.picked != null: t = "%s: move    right stick: resize    %s: copy, delete, settings    %s: let go    pad arrows: nudge" % [n.ok, n.piece, n.no]
	else: t = "%s: pick up    %s: add a piece    %s: play, save, name    %s: undo    %s: zoom" % [n.ok, n.add, n.start, n.undo, n.zoom]
	_legend.text = ed._status.text + "\n" + t
	_name.text = ed.map.title + ("  *" if ed.dirty else "")

func _draw() -> void:
	if not on or menu != null or keys != null: return
	var k := 1.0 / ed._cam.zoom.x
	var c := Style.GOLD if holding else Style.CYAN
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(at + d * 7.0 * k, at + d * 22.0 * k, c, 4.0 * k)
	draw_rect(Rect2(at - Vector2(2, 2) * k, Vector2(4, 4) * k), Color.WHITE)
