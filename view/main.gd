class_name Main extends Node
var lobby: Lobby
var match_view: MatchView
var sandbox: Sandbox
var _ui := CanvasLayer.new()
var music := Music.new()
var _mouse := Input.MOUSE_MODE_VISIBLE      # as it was before pausing
var _pause: Label
var _saved := []
var _ranked := false
var _skin := ""               # worn in the firing range
var quit := func(): get_tree().quit()
## False opens straight into the panel menu.
static var use_garden := true
var _classic := false
var _post: CanvasLayer
var _hdr_note: CanvasLayer
var editor: LevelEditor
var _below := false           # the editor was opened from the lair
var _draft := {}               # the map being edited, while it is test played

func _ready() -> void:
	_ui.layer = 10
	add_child(_ui)
	add_child(music)
	_screen_effects()
	Hdr.follow(get_window())
	Hdr.fit(load(Content.asset("res://content/ui/theme.tres")))
	open_lobby()

## back_from: the venue to come out of, or "" for the usual start.
func open_lobby(back_from := "") -> void:
	_clear()
	_below = false
	lobby = Hub.new() if use_garden and not _classic else Lobby.new()
	if lobby is Hub:
		lobby.home = self
		lobby.back_from = back_from
		lobby.lair.connect(func(): open_lair.call_deferred())
		lobby.hall.connect(func(): open_hall.call_deferred())
		lobby.classic.connect(func():
			_classic = true
			open_lobby.call_deferred())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _saved.size():
		lobby.slots = _saved[0]
		lobby.opts = _saved[1]
	_ui.add_child(lobby)
	lobby.start.connect(start_match)
	lobby.practice.connect(func(crew): start_sandbox(crew))

## Down the lift, to the room with the level computer.
func open_lair(at_desk := false) -> void:
	if lobby != null:
		lobby.remember()
		_saved = [lobby.slots, lobby.opts]
	_clear()
	_below = true
	var l := Lair.new()
	lobby = l
	l.home = self
	l.at_desk = at_desk
	l.slots = _saved[0]
	l.opts = _saved[1]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.add_child(l)
	l.leave.connect(func():
		l.set_process(false)
		remember_seats()
		open_lobby.call_deferred("lair"), CONNECT_ONE_SHOT)
	l.build.connect(func(path, title):
		l.set_process(false)
		edit_level.call_deferred(path, title), CONNECT_ONE_SHOT)

## Into the observatory, where the ratings and statistics are.
func open_hall() -> void:
	remember_seats()
	_clear()
	var h := Hall.new()
	lobby = h
	h.home = self
	h.slots = _saved[0]
	h.opts = _saved[1]
	_ui.add_child(h)
	h.leave.connect(func():
		h.set_process(false)
		remember_seats()
		open_lobby.call_deferred("hall"), CONNECT_ONE_SHOT)

func remember_seats() -> void:
	lobby.remember()
	_saved = [lobby.slots, lobby.opts]

## The theme's full-screen shader, if it has one.
func _screen_effects() -> void:
	if _post != null: _post.queue_free()
	_post = null
	var path := Content.asset("res://shaders/post.gdshader")
	if path == "res://shaders/post.gdshader": return
	_post = CanvasLayer.new()
	_post.layer = 50
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_post.add_child(copy)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = ShaderMaterial.new()
	r.material.shader = load(path)
	_post.add_child(r)
	add_child(_post)

func _clear() -> void:
	for c in _ui.get_children(): c.queue_free()
	if match_view != null:
		if match_view.tally != null: match_view.tally.bank()      # before the lobby reads the profiles again
		match_view.queue_free()
	match_view = null
	if editor != null: editor.queue_free()
	editor = null
	lobby = null
	sandbox = null
	_pause = null

func start_match(players: Array, options: Dictionary, sources: Array, colours: Array) -> void:
	if lobby != null: 
		lobby.remember()
		_saved = [lobby.slots, lobby.opts]
	_clear()
	_ranked = options.get("ranked", false)
	options.erase("ranked")
	options.fair = _ranked
	options.tweaks = Tweaks.values()
	match_view = MatchView.new()
	match_view.setup(Content.match_config(players, options), sources, colours)
	match_view.finished.connect(_on_finished)
	# Everyone with a profile, whether or not the match is ranked.
	var known := Records.load_all()
	var who := {}
	for i in players.size(): if sources[i] is LocalInput and known.has(players[i].name): who[i] = players[i].name
	match_view.tally = Tally.new(who)
	add_child(match_view)
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if sources.any(func(s): return s is LocalInput and s.kind == "mouse") else Input.MOUSE_MODE_HIDDEN

## A class picked in the firing range stays picked.
func _keep_class(dev: LocalInput, class_id: String) -> void:
	if _saved.is_empty(): return
	for s in _saved[0]:
		if s != null and s.device == dev: Lobby.change_class(s, Content.classes().keys().find(class_id))

## Practice against dummies, everyone together. Changing class starts it again with the same patches.
## crew: {dev, class_id, colour, skin, cards} for each player.
func start_sandbox(crew: Array, motion := Dummy.Motion.WALK, menu := -1) -> void:
	var jumps: int = lobby.opts.jumps if lobby != null else match_view.sim.config.jumps
	if lobby != null: _saved = [lobby.slots, lobby.opts]
	_clear()
	_ranked = false
	var players := []
	var sources := []
	var colours := []
	var ids := []                # where each of the crew sits among the fighters: 0, then after the dummies
	for k in crew.size():
		ids.append(0 if k == 0 else k + 3)
	for i in 3 + crew.size():
		var k := ids.find(i)
		if k < 0:
			# Cosy has the plain 100 health, so readouts are easy to compare.
			players.append({"name": "Target" if i == 3 else "Dummy", "class_id": "cosy", "team": i, "handicap": 100})
			sources.append(Dummy.new(i))
			colours.append(Color("c6b6ff"))
		else:
			var p: Dictionary = crew[k]
			players.append({"name": "You" if crew.size() == 1 else "P%d" % (k + 1), "class_id": p.class_id, "team": i, "handicap": 100, "skin": p.get("skin", "")})
			sources.append(p.dev)
			colours.append(p.colour)
	# The other players start beside the first.
	var arena: Dictionary = Content.sandbox_arena().duplicate()
	var spots: Array = arena.spawns.duplicate()
	for k in range(1, crew.size()): spots.append(spots[0] + Vector2(75 * k, 0))
	arena.spawns = spots
	match_view = MatchView.new()
	match_view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": jumps, "tweaks": Tweaks.values(),
		"healers": ids, "arenas": [arena]}), sources, colours)
	add_child(match_view)
	sandbox = Sandbox.new()
	_ui.add_child(sandbox)
	sandbox.setup(match_view, crew, ids, motion)
	sandbox.change_class.connect(func(k, c):
		_keep_class(crew[k].dev, c)
		var next := []
		for i in crew.size():
			var p: Dictionary = crew[i].duplicate()
			p.cards = match_view.sim.fighters[ids[i]].cards.duplicate()
			if i == k:
				p.class_id = c
				for s in _saved[0] if _saved.size() else []: if s != null and s.device == p.dev: p.skin = s.skin if Achievements.unlocked(s.skin, Achievements.load_stats()) else ""
			next.append(p)
		start_sandbox.call_deferred(next, sandbox.motion, k))
	var mouse: bool = crew.any(func(p): return p.dev.kind == "mouse")
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if mouse else Input.MOUSE_MODE_HIDDEN
	if menu >= 0:
		sandbox.pick(menu)
		sandbox._toggle()

func _on_finished(sim: Sim) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _draft.is_empty():
		_leave_match()
		return
	if match_view.tally != null: match_view.tally.bank()
	var r := Results.new()
	_ui.add_child(r)
	r.setup(sim, match_view.names, match_view.colours, match_view.sources, _ranked, match_view.achievements.fresh if match_view.achievements != null else [])
	r.closed.connect(_leave_match)

func _input(ev: InputEvent) -> void: Prompts.note(ev)

func _unhandled_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo(): return
	if ev is InputEventKey and ev.keycode == KEY_F2 and editor == null and _can_edit():
		edit_level(_draft.get("path", match_view.sim.arena().path if match_view != null and sandbox == null else ""))
		return
	if editor != null: return
	if ev is InputEventKey and ev.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if ev is InputEventKey and ev.keycode == KEY_F10:
		var want := not get_window().hdr_output_requested
		get_window().hdr_output_requested = want
		_say_hdr(want)
	if ev is InputEventKey and ev.keycode == KEY_F3: Hud.dev = not Hud.dev
	if _classic and lobby != null and _pause == null and ((ev is InputEventKey and ev.keycode == KEY_TAB) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_Y)):
		_classic = false
		_saved = [lobby.slots, lobby.opts]
		open_lobby()
		return
	if lobby != null:
		_lobby_input(ev)
		return
	if match_view == null or match_view.sim.phase == Sim.Phase.MATCH_END: return
	if match_view.replaying:
		if ev.is_action_pressed("ui_cancel") or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START): match_view.skip_replay()
		return
	var toggle: bool = (ev is InputEventKey and ev.keycode == KEY_ESCAPE) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START)
	var leave: bool = (ev is InputEventKey and ev.keycode == KEY_Q) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_BACK)
	if toggle:
		match_view.running = not match_view.running
		if match_view.running:
			Input.mouse_mode = _mouse
			_pause.get_parent().queue_free()
			_pause = null
		else:
			_notice("Paused\n\n%s: carry on\n%s: %s\nF2: edit this level" % [Prompts.btn("start"), Prompts.btn("back"), "leave the match" if _draft.is_empty() else "back to the editor"])
			_pause_sliders()
	elif leave and not match_view.running:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_leave_match()

## Esc or Back asks before quitting, so a stray press in the lobby loses nothing.
func _lobby_input(ev: InputEvent) -> void:
	var key: int = ev.keycode if ev is InputEventKey else KEY_NONE
	var btn: int = ev.button_index if ev is InputEventJoypadButton else JOY_BUTTON_INVALID
	if _pause == null:
		if key == KEY_ESCAPE and lobby.close_options(): return
		if key != KEY_ESCAPE and btn != JOY_BUTTON_BACK: return
		lobby.set_process(false)
		_notice("Quit Fray?\n\n%s: stay\n%s: quit" % [Prompts.btn("block") if Prompts.is_pad() else "Esc", Prompts.btn("back")])
	elif key == KEY_Q or btn == JOY_BUTTON_BACK: quit.call()
	elif key == KEY_ESCAPE or btn == JOY_BUTTON_B or btn == JOY_BUTTON_START:
		_pause.get_parent().queue_free()
		_pause = null
		lobby.resume()

## The same sliders as in the lobby's settings, working on the match behind.
func _pause_sliders() -> void:
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause.offset_bottom = -550.0
	var low := CenterContainer.new()
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	low.offset_top = -530.0
	low.offset_bottom = -30.0
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.get_parent().add_child(low)
	var panel := TweakPanel.new()
	panel.music = true
	panel.row = -1
	panel.changed.connect(func():
		Tweaks.apply(match_view.sim)
		if match_view._tape != null: match_view._tape.forget())
	low.add_child(panel)

## A line at the top for a few seconds. The screen takes a moment to change over, so it waits before it looks.
func _say_hdr(wanted: bool) -> void:
	if _hdr_note != null: _hdr_note.queue_free()
	_hdr_note = CanvasLayer.new()
	_hdr_note.layer = 60
	add_child(_hdr_note)
	var l := Label.new()
	l.theme = load(Content.asset("res://content/ui/theme.tres"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = 90.0
	_hdr_note.add_child(l)
	var t := _hdr_note.create_tween()
	t.tween_interval(0.4)
	t.tween_callback(func(): l.text = Hdr.status(get_window(), wanted))
	t.tween_interval(4.0)
	t.tween_callback(_hdr_note.queue_free)

func _notice(text: String) -> void:
	var dim := ColorRect.new()
	dim.color = Hdr.veil(Color("1d1226d8"))
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(dim)
	_pause = Label.new()
	_pause.theme = load(Content.asset("res://content/ui/theme.tres"))
	_pause.theme_type_variation = "Heading"
	_pause.text = text
	_pause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(_pause)

## The screen effects glow and fringe small text, so they rest while upgrades are being read.
func _process(_dt: float) -> void:
	music.place = "match" if match_view != null else "lobby"
	if _post != null:
		_post.visible = not (is_instance_valid(match_view) and match_view.sim.phase == Sim.Phase.PICK) and editor == null and not (lobby is Hall and lobby.reading())

# --- Level editor ------------------------------------------------------------

## From the garden or the panel menu, or from a match while it is paused.
func _can_edit() -> bool:
	if sandbox != null: return false
	return lobby != null and _pause == null or match_view != null and (not match_view.running or not _draft.is_empty())

func edit_level(path := "", title := "") -> void:
	if lobby != null:
		lobby.remember()
		_saved = [lobby.slots, lobby.opts]
	var back := _draft
	_draft = {}
	_clear()
	editor = LevelEditor.new()
	add_child(editor)
	editor.closed.connect(func(): if _below: open_lair.call_deferred(true) else: open_lobby.call_deferred())
	editor.play.connect(_play_draft)
	if not back.is_empty(): editor.resume(back.path, back.scene, back.dirty)
	elif title != "": editor._new_map(title)
	else: editor.open(path if path in Content.arena_paths() else Content.arena_paths()[0])

## A quick match on the map as it stands: you, every controller plugged in, and a bot if you are alone.
func _play_draft(data: Dictionary) -> void:
	var by_pad := editor.pad.on
	_draft = {"path": editor.path, "scene": editor.pack(), "dirty": editor.dirty}
	# Building with a controller, nobody is at the keyboard.
	var devices: Array = [] if by_pad and not Input.get_connected_joypads().is_empty() else [LocalInput.new("mouse")]
	for pad in Input.get_connected_joypads(): if devices.size() < mini(4, data.spawns.size()): devices.append(LocalInput.new("pad", pad))
	if devices.size() < 2: devices.append(Bot.new(1, 0.5, randi()))
	var ids := Content.classes().keys()
	var players := range(devices.size()).map(func(i): return {"name": "Bot" if devices[i] is Bot else "P%d" % (i + 1), "class_id": ids[i % ids.size()], "team": i, "handicap": 100})
	start_match(players, {"arenas": [data], "arena": 0, "opening_pick": false, "rounds_to_win": 5}, devices, Content.COLOURS)
	match_view.achievements = null      # trying out a map earns nothing
	match_view.tally = null
	match_view.replays = false

func _leave_match() -> void:
	if _draft.is_empty(): open_lobby()
	else: edit_level()
