class_name LevelEditor extends Node
## Change the maps with the mouse. F2 opens it from the garden, or from a paused match on that match's map.
## Choose a piece under ADD and it follows the mouse until you click. Drag a piece to move it, drag an edge to resize it. PadEditor does the same with a controller. New levels are kept in
## user://levels, apart from the game. Saving one of the game's own maps writes its own .tscn file; the first save
## keeps a copy of the original in user://level_originals, which "Restore original" brings back.
signal play(data: Dictionary)
signal closed
const KEEP := "user://level_originals/"
const DRAFT := "user://level_draft/"
const PIECES := ["Solid", "Ledge", "Vanishing", "Timed", "Belt", "Ghost", "Loose block", "Pillar", "Hanging block", "Spring", "Portal pair", "Power-up", "Start"]
const PAD := 14.0                 # how close to an edge counts as grabbing it, in screen px
var path := ""
var map: Arena
var picked: Node2D
var dirty := false
var placing := ""                # the piece about to be added, which follows the mouse
var _ghost: PiecePreview
var _world := Node2D.new()
var _back := Node2D.new()
var _marks := Node2D.new()
var _cam := Camera2D.new()
var _sky := Color("1a1038")
var _undo: Array = []
var _grab := Vector2.ZERO         # where on the piece the mouse took hold
var _edges := Vector2i.ZERO       # which edges are being dragged; zero moves the whole piece
var _dragging := false
var _panning := false
var _sure := ""                   # an action waiting for a second click
var _list := OptionButton.new()
var _title := LineEdit.new()
var _fields := {}                 # map settings
var _props := VBoxContainer.new()
var _status := Label.new()
var pad := PadEditor.new()
var _frame := PanelContainer.new()
const MAP_FIELDS := [["gravity", "Gravity", 0.2, 2.0, 0.05], ["wind", "Wind", 0.0, 500.0, 10.0], ["restock", "Fallen blocks return (s)", 0.0, 30.0, 0.5]]

func _ready() -> void:
	add_child(_world)
	_world.add_child(_back)
	_world.add_child(_marks)
	_marks.z_index = 20
	_back.z_index = -5
	_back.draw.connect(_draw_back)
	_marks.draw.connect(_draw_marks)
	_world.add_child(_cam)
	_cam.make_current()
	_cam.zoom = Vector2.ONE * 0.42
	_cam.position = Vector2(300, 0)
	_build_panel()
	pad.ed = self
	_world.add_child(pad)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## The mouse panel makes way while a controller is in use.
func pad_mode(on: bool) -> void:
	if on: stop_placing()
	_frame.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE

func is_mine() -> bool: return path.begins_with(Content.LEVELS)

func rename(t: String) -> void:
	map.title = t
	_title.text = t
	_touch()

func set_field(k: String, x: float) -> void:
	_remember()
	map.set(k, x)
	_fields[k].set_value_no_signal(x)
	_touch()

func delete_level() -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	Content.forget_arenas()
	dirty = false
	closed.emit()

# --- Opening and saving ------------------------------------------------------

func open(file: String) -> void:
	path = file
	_undo.clear()
	_show(ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE).instantiate())
	dirty = false
	_check()

## Carries on with unsaved work after a test play.
func resume(file: String, scene: PackedScene, unsaved: bool) -> void:
	path = file
	_show(scene.instantiate())
	dirty = unsaved
	_check()

func _show(a: Arena) -> void:
	stop_placing()
	if map != null: map.free()
	map = a
	picked = null
	_let_go()
	_world.add_child(map)
	_world.move_child(map, 1)
	var sky: Array = _mood().get("sky", [])
	_sky = Color(sky[1]).lerp(Color.BLACK, 0.25) if sky.size() == 4 else Color("1a1038")
	_title.text = map.title
	for k in _fields: _fields[k].set_value_no_signal(map.get(k))
	var files := Content.arena_paths()
	_list.clear()
	for f in files: _list.add_item(f.get_file().get_basename().capitalize() + Ratings.tag(f))
	_list.select(files.find(path))
	_refresh()

func _mood() -> Dictionary:
	var file := "res://themes/%s/moods.json" % Content.theme
	return Content.json(file).get(path.get_file().get_basename(), {}) if FileAccess.file_exists(file) else {}

func pack() -> PackedScene:
	for n in map.get_children(): n.owner = map
	var ps := PackedScene.new()
	ps.pack(map)
	return ps

func save() -> bool:
	# The game's own files can only be written while it runs from its project. Otherwise the changed map is kept with the new levels.
	if not is_mine() and not OS.has_feature("editor"): path = Content.LEVELS + path.get_file()
	DirAccess.make_dir_recursive_absolute(Content.LEVELS)
	DirAccess.make_dir_recursive_absolute(KEEP)
	var spare := KEEP + path.get_file()
	if FileAccess.file_exists(path) and not FileAccess.file_exists(spare): DirAccess.copy_absolute(path, spare)
	var ps := pack()
	var err := ResourceSaver.save(ps, path)
	if err != OK:
		_status.text = "Could not save: %s" % error_string(err)
		return false
	ps.take_over_path(path)
	Content.forget_arenas()
	dirty = false
	_check()
	_status.text = "Saved. " + _status.text
	return true

func _restore() -> void:
	var spare := KEEP + path.get_file()
	if not FileAccess.file_exists(spare):
		_status.text = "This map has not been changed yet."
		return
	_remember()
	_show(ResourceLoader.load(spare, "", ResourceLoader.CACHE_MODE_IGNORE).instantiate())
	_touch()
	_status.text = "Original is back. Save to keep it."

## A file of its own for a level with this name.
static func file_for(title: String) -> String:
	var base := ""
	for c in title.to_lower(): base += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "_"
	var n := 1
	var out := Content.LEVELS + base + ".tscn"
	while FileAccess.file_exists(out):
		n += 1
		out = Content.LEVELS + "%s_%d.tscn" % [base, n]
	return out

func _new_map(title := "") -> void:
	if map == null: open(Content.arena_paths()[0])
	var a := Arena.new()
	a.title = title if title != "" else "My level %d" % (Content.my_levels().size() + 1)
	a.bounds = Rect2(-1600, -800, 3200, 1600)
	a.block_texture = map.block_texture
	a.ledge_texture = map.ledge_texture
	a.backdrop = map.backdrop
	path = file_for(a.title)
	_undo.clear()
	_show(a)
	for side in [-1, 1]:
		_put(_block(Vector2(400, 160)), Vector2(-1600 if side < 0 else 1200, 480))
		_put(_block(Vector2(330, 50)), Vector2(-1600 if side < 0 else 1270, 0))
		for y in [480, 0]: _put(ArenaSpawn.new(), Vector2(1500 * side, y))
	_put(_block(Vector2(2400, 160)), Vector2(-1200, 480))
	_undo.clear()
	picked = null
	_refresh()
	_touch()

func _test() -> void:
	# The file name is kept, so the map keeps its sky and colours.
	DirAccess.make_dir_recursive_absolute(DRAFT)
	var draft := DRAFT + path.get_file()
	var ps := pack()
	ResourceSaver.save(ps, draft)
	ps.take_over_path(draft)
	var d := map.to_data()
	if d.spawns.size() < 2:
		_status.text = "Add at least 2 starts to play."
		return
	d.path = draft
	play.emit(d)

## Asks for a second click before throwing work away.
func _sure_of(what: String, act: Callable) -> void:
	if dirty and _sure != what:
		_sure = what
		_status.text = "Unsaved changes will be lost. Click again to go on."
		return
	_sure = ""
	act.call()

# --- Editing -----------------------------------------------------------------

func _remember() -> void:
	_undo.append(pack())
	if _undo.size() > 60: _undo.pop_front()

func undo() -> void:
	if _undo.is_empty(): return
	_show(_undo.pop_back().instantiate())
	_touch()

func _touch() -> void:
	dirty = true
	_sure = ""
	_check()

static func _block(size: Vector2, one_way := false) -> ArenaBlock:
	var b := ArenaBlock.new()
	b.size = size
	b.one_way = one_way
	return b

static func _crate(size: Vector2, hung := false) -> ArenaCrate:
	var c := ArenaCrate.new()
	c.size = size
	c.hung = hung
	return c

## The nodes a new piece is made of, placed around the point it is put down at.
static func make_piece(kind: String, link := "a") -> Array[Node2D]:
	var n: Node2D
	match kind:
		"Solid": n = _block(Vector2(300, 60))
		"Ledge": n = _block(Vector2(260, 28), true)
		"Vanishing":
			n = _block(Vector2(230, 28), true)
			n.fades = true
		"Timed":
			n = _block(Vector2(260, 28), true)
			n.fades = true
			n.pulse = 0
		"Belt":
			n = _block(Vector2(400, 50))
			n.belt = 180.0
		"Ghost":
			n = _block(Vector2(300, 30))
			n.ghost = true
		"Loose block": n = _crate(Vector2(80, 80))
		"Pillar": n = _crate(Vector2(44, 210))
		"Hanging block": n = _crate(Vector2(200, 60), true)
		"Spring": n = ArenaSpring.new()
		"Portal pair":
			var both: Array[Node2D] = []
			for x in [-200, 200]:
				n = ArenaPortal.new()
				n.link = link
				n.position.x = x
				both.append(n)
			return both
		"Power-up": n = ArenaPowerup.new()
		_: n = ArenaSpawn.new()
	n.position = -_box(n).get_center()
	return [n]

func next_link() -> String:
	var used := map.get_children().filter(func(c): return c is ArenaPortal).map(func(c): return c.link)
	var link := "a"
	while link in used: link = char(link.unicode_at(0) + 1)
	return link

func add_piece(kind: String, where = null) -> void:
	_remember()
	var at: Vector2 = _cam.position - Vector2(300, 0) if where == null else where
	var parts := make_piece(kind, next_link())
	for n in parts: _put(n, _snap(at + n.position))
	_select(parts.back())
	_touch()

## Shows the piece under the mouse. A click puts it down there.
func start_placing(kind: String) -> void:
	stop_placing()
	_select(null)
	placing = kind
	_ghost = PiecePreview.new(kind, map, next_link())
	_ghost.outline = true
	_ghost.modulate.a = 0.7
	_ghost.z_index = 21
	_world.add_child(_ghost)
	_aim_ghost()
	_status.text = "%s: click the map to put it down. Right-click or Esc cancels." % kind

func stop_placing() -> void:
	if placing == "": return
	placing = ""
	_ghost.queue_free()
	_ghost = null
	if map != null: _check()

func place(at: Vector2) -> void:
	var kind := placing
	stop_placing()
	add_piece(kind, at)

func _over_panel() -> bool: return _frame.visible and _frame.get_global_rect().has_point(_frame.get_global_mouse_position())

func _aim_ghost() -> void:
	_ghost.visible = not _over_panel()
	_ghost.aim(_mouse())

func _put(n: Node2D, at: Vector2) -> void:
	n.position = at
	map.add_child(n, true)
	n.owner = map

func delete_piece() -> void:
	if picked == null: return
	_remember()
	picked.free()
	_select(null)
	_touch()

func copy_piece(mirrored := false) -> void:
	if picked == null: return
	_remember()
	var n: Node2D = picked.duplicate()
	var at := picked.position + Vector2(40, 40)
	if mirrored:
		var wide: float = picked.size.x if "size" in picked else 0.0
		at = Vector2(-picked.position.x - wide, picked.position.y)
		if n is ArenaBlock: n.belt = -n.belt
		if n is ArenaSpring: n.launch.x = -n.launch.x
	_put(n, at)
	_select(n)
	_touch()

static func _snap(v: Vector2) -> Vector2: return v.snapped(Vector2(10, 10))

## A piece's outline on the map.
static func _box(n: Node2D) -> Rect2:
	if "size" in n: return Rect2(n.position, n.size)
	if n is ArenaSpawn: return Rect2(n.position - Vector2(30, 72), Vector2(60, 72))
	if n is ArenaSpring: return Rect2(n.position - Vector2(48, 34), Vector2(96, 34))
	if n is ArenaPortal: return Rect2(n.position - Vector2(67, 101), Vector2(134, 161))
	return Rect2(n.position - Vector2(26, 26), Vector2(52, 52))

## The smallest piece under a point, so big floors never hide what stands on them.
func piece_at(at: Vector2) -> Node2D:
	var best: Node2D = null
	for n in map.get_children():
		if not n is Node2D or not _box(n).grow(6.0).has_point(at): continue
		if best == null or _box(n).get_area() < _box(best).get_area(): best = n
	return best

func _edges_at(at: Vector2) -> Vector2i:
	if picked == null or not "size" in picked or picked is ArenaItem: return Vector2i.ZERO
	var r := _box(picked)
	var near := PAD / _cam.zoom.x
	if not r.grow(near).has_point(at): return Vector2i.ZERO
	# Thin pieces keep a middle to hold them by.
	var inner := Vector2(minf(near, r.size.x * 0.25), minf(near, r.size.y * 0.25))
	var e := Vector2i.ZERO
	if at.x < r.position.x + inner.x: e.x = -1
	elif at.x > r.end.x - inner.x: e.x = 1
	if at.y < r.position.y + inner.y: e.y = -1
	elif at.y > r.end.y - inner.y: e.y = 1
	if picked is ArenaBlock and picked.one_way: e.y = 0
	return e

## Ends any drag, by mouse or controller: its piece is gone.
func _let_go() -> void:
	_dragging = false
	pad.holding = false

func _drag(at: Vector2) -> void:
	if _edges == Vector2i.ZERO:
		picked.position = _snap(at - _grab)
		return
	var r := _box(picked)
	var a := r.position
	var b := r.end
	var p := _snap(at)
	if _edges.x < 0: a.x = minf(p.x, b.x - 20.0)
	if _edges.x > 0: b.x = maxf(p.x, a.x + 20.0)
	if _edges.y < 0: a.y = minf(p.y, b.y - 20.0)
	if _edges.y > 0: b.y = maxf(p.y, a.y + 20.0)
	picked.position = a
	picked.size = b - a

func _mouse() -> Vector2: return _world.get_global_mouse_position()

func _unhandled_input(ev: InputEvent) -> void:
	if map == null: return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and placing != "": place(_mouse())
			elif ev.pressed: _press(_mouse())
			elif _dragging:
				_dragging = false
				_refresh_props()
				_touch()
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and placing != "": stop_placing()
		elif ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]: _panning = ev.pressed
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# Zoom about the mouse.
			var was := _mouse()
			_cam.zoom = Vector2.ONE * clampf(_cam.zoom.x * (1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.15, 2.0)
			_cam.position += was - _mouse()
	elif ev is InputEventMouseMotion:
		if ev.relative.length() > 3.0: pad.turn_off()
		if _panning: _cam.position -= ev.relative / _cam.zoom.x
		elif _dragging: _drag(_mouse())
	elif ev is InputEventKey and ev.pressed:
		var step := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
		if ev.ctrl_pressed and ev.keycode == KEY_Z: undo()
		elif ev.ctrl_pressed and ev.keycode == KEY_S: save()
		elif ev.ctrl_pressed and ev.keycode == KEY_D: copy_piece()
		elif ev.keycode in [KEY_DELETE, KEY_BACKSPACE]: delete_piece()
		elif ev.keycode == KEY_F5: _test()
		elif ev.keycode == KEY_ESCAPE:
			if placing != "": stop_placing()
			elif picked != null: _select(null)
			else: _sure_of("close", closed.emit)
		elif step.has(ev.keycode) and picked != null:
			if not ev.echo: _remember()
			picked.position += step[ev.keycode] * (50.0 if ev.shift_pressed else 10.0)
			_refresh_props()
			_touch()
		else: return
	else: return
	get_viewport().set_input_as_handled()

func _press(at: Vector2) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null: focus.release_focus()
	_edges = _edges_at(at)
	if _edges == Vector2i.ZERO: _select(piece_at(at))
	if picked == null: return
	_remember()
	_grab = at - picked.position
	_dragging = true

func _select(n: Node2D) -> void:
	picked = n
	if n == null: _let_go()
	_refresh_props()

# --- Drawing -----------------------------------------------------------------

func _process(_dt: float) -> void:
	_back.queue_redraw()
	_marks.queue_redraw()
	if _ghost != null: _aim_ghost()

func _draw_back() -> void:
	if map == null: return
	_back.draw_rect(Rect2(-9000, -9000, 18000, 18000), _sky.darkened(0.45))
	_back.draw_rect(map.bounds, _sky)
	for x in range(int(map.bounds.position.x), int(map.bounds.end.x) + 1, 100): _back.draw_line(Vector2(x, map.bounds.position.y), Vector2(x, map.bounds.end.y), Color(1, 1, 1, 0.12 if x == 0 else 0.035), 2.0)
	for y in range(int(map.bounds.position.y), int(map.bounds.end.y) + 1, 100): _back.draw_line(Vector2(map.bounds.position.x, y), Vector2(map.bounds.end.x, y), Color(1, 1, 1, 0.035), 2.0)

## What the game only draws in a match, or not at all: loose blocks, starts and power-ups.
static func mark(on: CanvasItem, n: Node2D, line := 5.0) -> void:
	var r := _box(n)
	if n is ArenaCrate:
		if n.hung:
			var peg := r.get_center() - Vector2(0, SimCrate.peg_height(r.size))
			for x in [r.position.x + 8.0, r.end.x - 8.0]: on.draw_line(Vector2(x, r.position.y), peg, Color(Style.GOLD, 0.5), 3.0)
			on.draw_rect(Rect2(peg - SimCrate.PEG * 0.5, SimCrate.PEG), Style.PINK)
		if n is ArenaItem:
			on.draw_set_transform(r.get_center())
			ItemArt.draw(on, n.kind, r.size * 0.5, 0.0, n.hung)
			on.draw_set_transform(Vector2.ZERO)
			return
		on.draw_rect(r, Style.ROCK)
		on.draw_rect(r.grow(-line * 0.5), Style.GOLD, false, line)
		on.draw_line(r.position, r.end, Color(Style.GOLD, 0.5), 3.0)
	elif n is ArenaSpawn:
		on.draw_rect(r, Color(0.4, 1.0, 0.5, 0.25))
		on.draw_rect(r, Color(0.4, 1.0, 0.5), false, 4.0)
		on.draw_string(ThemeDB.fallback_font, r.position + Vector2(-20, -8), "Start", HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(0.6, 1.0, 0.7))
	elif n is ArenaPowerup:
		on.draw_circle(n.position, 24.0, Color(Style.PINK, 0.35))
		on.draw_arc(n.position, 24.0, 0, TAU, 24, Style.PINK, 4.0)

func _draw_marks() -> void:
	if map == null: return
	for n in map.get_children():
		if n is Node2D: mark(_marks, n)
	if picked == null: return
	var box := _box(picked)
	_marks.draw_rect(box.grow(4.0), Color.WHITE, false, 3.0 / _cam.zoom.x)
	if picked is ArenaSpring: _marks.draw_line(picked.position, picked.position + picked.launch * 0.2, Color.WHITE, 4.0)
	if "size" in picked:
		var h := 5.0 / _cam.zoom.x
		var mid := box.get_center()
		for p in [Vector2(box.position.x, mid.y), Vector2(box.end.x, mid.y), Vector2(mid.x, box.position.y), Vector2(mid.x, box.end.y), box.end]:
			if picked is ArenaBlock and picked.one_way and p.y != mid.y: continue
			_marks.draw_rect(Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0), Color.WHITE)

# --- Panel -------------------------------------------------------------------

func _button(text: String, act: Callable, on: Node) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(act)
	on.add_child(b)
	return b

## A button with a picture of its piece. Click it and then the map, or drag the piece straight onto the map.
func _piece_button(kind: String, on: Node) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 58
	b.button_down.connect(start_placing.bind(kind))
	b.button_up.connect(func(): if placing != "" and not _over_panel(): place(_mouse()))
	on.add_child(b)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	b.add_child(v)
	var pic := PiecePicture.new(kind, Vector2(0, 28))
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pic)
	var l := Label.new()
	l.text = kind
	l.add_theme_font_size_override("font_size", 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)

func _row(on: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	on.add_child(h)
	return h

func _heading(text: String, on: Node) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Style.CYAN)
	on.add_child(l)

func _number(text: String, value: float, lo: float, hi: float, step: float, act: Callable, on: Node) -> SpinBox:
	var h := _row(on)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size.x = 120
	s.set_value_no_signal(value)
	s.value_changed.connect(act)
	h.add_child(s)
	return s

func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var frame := _frame
	frame.theme = Theme.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	frame.offset_left = -330
	var look := StyleBoxFlat.new()
	look.bg_color = Color("150a30f2")
	look.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", look)
	layer.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	_heading("LEVEL", v)
	_list.focus_mode = Control.FOCUS_NONE
	_list.item_selected.connect(func(i: int):
		var want: String = Content.arena_paths()[i]
		_sure_of(want, open.bind(want))
		if _sure == want: _list.select(Content.arena_paths().find(path)))
	v.add_child(_list)
	_title.text_changed.connect(func(t: String):
		map.title = t
		_touch())
	v.add_child(_title)
	var h := _row(v)
	_button("Save", save, h)
	_button("Play", _test, h)
	_button("Undo", undo, h)
	h = _row(v)
	_button("New level", func(): _sure_of("new", _new_map.bind("")), h)
	_button("Restore original", func(): _sure_of("restore", _restore), h)
	for f in MAP_FIELDS:
		_fields[f[0]] = _number(f[1], 0.0, f[2], f[3], f[4], func(x: float):
			_remember()
			map.set(f[0], x)
			_touch(), v)
	_heading("ADD", v)
	var grid := GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for p in PIECES: _piece_button(p, grid)
	_heading("SELECTED", v)
	v.add_child(_props)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Style.GOLD)
	v.add_child(_status)
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.modulate.a = 0.7
	help.text = "Click a piece above, then the map to add it. Drag to move, drag an edge to resize. Wheel zooms, right-drag pans. Arrows nudge. Ctrl+D copies, Delete removes, Ctrl+Z undoes, Ctrl+S saves, F5 plays, Esc leaves."
	v.add_child(help)
	_button("Close editor", func(): _sure_of("close", closed.emit), v)

func _refresh() -> void: _refresh_props()

func _set_prop(prop: String, axis: int, x: float) -> void:
	if picked == null: return
	_remember()
	if axis < 0: picked.set(prop, x)
	else:
		var v: Vector2 = picked.get(prop)
		v[axis] = x
		picked.set(prop, v)
	picked.queue_redraw()
	_touch()

## What can be changed about the picked piece: [text, property, axis or -1, least, most, step].
func prop_rows() -> Array:
	var rows := [["Across", "position", 0, -4000, 4000, 10], ["Down", "position", 1, -4000, 4000, 10]]
	if picked is ArenaItem: return rows      # furniture comes in one size
	if "size" in picked: rows.append(["Width", "size", 0, 20, 4000, 10])
	if "size" in picked and not (picked is ArenaBlock and picked.one_way): rows.append(["Height", "size", 1, 20, 2000, 10])
	if picked is ArenaBlock:
		if not picked.one_way and not picked.ghost: rows.append(["Belt speed (- is left)", "belt", -1, -500, 500, 10])
		if picked.pulse >= 0: rows.append(["Beat start (0 to 359)", "pulse", -1, 0, 359, 30])
	if picked is ArenaSpring: rows.append_array([["Throw sideways", "launch", 0, -2400, 2400, 50], ["Throw (- is up)", "launch", 1, -2400, 0, 50]])
	return rows

func _refresh_props() -> void:
	for c in _props.get_children(): c.queue_free()
	if picked == null:
		var l := Label.new()
		l.text = "Click a piece on the map"
		l.modulate.a = 0.6
		_props.add_child(l)
		return
	for r in prop_rows():
		var v = picked.get(r[1])
		_number(r[0], v if r[2] < 0 else v[r[2]], r[3], r[4], r[5], _setter(r[1], r[2]), _props)
	if picked is ArenaCrate:
		var c := CheckBox.new()
		c.text = "Hangs from a cable"
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = picked.hung
		c.toggled.connect(func(on: bool):
			_remember()
			picked.hung = on
			_touch())
		_props.add_child(c)
	if picked is ArenaBlock and picked.one_way:
		var c := CheckBox.new()
		c.text = "Vanishes when stood on"
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = picked.fades and picked.pulse < 0
		c.disabled = picked.pulse >= 0
		c.toggled.connect(func(on: bool):
			_remember()
			picked.fades = on
			picked.queue_redraw()
			_touch())
		_props.add_child(c)
	var h := _row(_props)
	_button("Copy", copy_piece, h)
	_button("Mirror copy", copy_piece.bind(true), h)
	_button("Delete", delete_piece, h)

func _setter(prop: String, axis: int) -> Callable:
	return func(x: float): _set_prop(prop, axis, x)

## Says what would go wrong in a match. Nothing here stops you from saving.
func _check() -> void:
	var d := map.to_data()
	var bad: Array[String] = []
	if d.spawns.size() < 4: bad.append("Needs 4 starts, has %d." % d.spawns.size())
	for s: Vector2 in d.spawns:
		if not Ground.holds(d, s): bad.append("Start at %d, %d is not standing on a block." % [s.x, s.y])
	if d.portals.any(func(p): return p.to < 0): bad.append("A portal has no partner.")
	_status.text = ("Unsaved changes. " if dirty else "") + (" ".join(bad) if bad.size() else "Ready to play.")
