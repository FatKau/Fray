class_name Main extends Node
var lobby: Lobby
var match_view: MatchView
var sandbox: Sandbox
var _ui := CanvasLayer.new()
var _pause: Label
var _saved := []
var _ranked := false
var _skin := ""               # worn in the firing range
var quit := func(): get_tree().quit()
## False opens straight into the panel menu.
static var use_garden := true
var _classic := false
var _post: CanvasLayer

func _ready() -> void:
	_ui.layer = 10
	add_child(_ui)
	_screen_effects()
	open_lobby()

func open_lobby() -> void:
	_clear()
	lobby = Hub.new() if use_garden and not _classic else Lobby.new()
	if lobby is Hub:
		lobby.home = self
		lobby.classic.connect(func():
			_classic = true
			open_lobby.call_deferred())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _saved.size():
		lobby.slots = _saved[0]
		lobby.opts = _saved[1]
	_ui.add_child(lobby)
	lobby.start.connect(start_match)
	lobby.practice.connect(func(d, c, colour, extra):
		_skin = extra
		start_sandbox(d, c, colour))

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
	if match_view != null: match_view.queue_free()
	match_view = null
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
	match_view = MatchView.new()
	match_view.setup(Content.match_config(players, options), sources, colours)
	match_view.finished.connect(_on_finished)
	add_child(match_view)
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if sources.any(func(s): return s is LocalInput and s.kind == "mouse") else Input.MOUSE_MODE_HIDDEN

## A class picked in the firing range stays picked.
func _keep_class(dev: LocalInput, class_id: String) -> void:
	if _saved.is_empty(): return
	for s in _saved[0]:
		if s != null and s.device == dev: s["class"] = Content.classes().keys().find(class_id)

## Practice against dummies. Changing class starts it again with the same patches.
func start_sandbox(dev: LocalInput, class_id: String, colour: Color, cards := [], motion := Dummy.Motion.WALK, menu := false) -> void:
	var jumps: int = lobby.opts.jumps if lobby != null else match_view.sim.config.jumps
	if lobby != null: _saved = [lobby.slots, lobby.opts]
	_clear()
	_ranked = false
	var players := [{"name": "You", "class_id": class_id, "team": 0, "handicap": 100, "skin": _skin}]
	var sources: Array = [dev]
	for i in range(1, 4):
		# Cosy has the plain 100 health, so readouts are easy to compare.
		players.append({"name": "Target" if i == 3 else "Dummy", "class_id": "cosy", "team": i, "handicap": 100})
		sources.append(Dummy.new(i))
	match_view = MatchView.new()
	match_view.setup(Content.match_config(players, {"sandbox": true, "opening_pick": false, "powerups": "off", "jumps": jumps,
		"arenas": [Content.sandbox_arena()]}), sources, [colour] + Content.COLOURS.filter(func(c): return c != colour))
	add_child(match_view)
	sandbox = Sandbox.new()
	_ui.add_child(sandbox)
	sandbox.setup(match_view, dev, cards, motion)
	sandbox.change_class.connect(func(c):
		_keep_class(dev, c)
		start_sandbox.call_deferred(dev, c, colour, sandbox.me().cards, sandbox.motion, true))
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if dev.kind == "mouse" else Input.MOUSE_MODE_HIDDEN
	if menu: sandbox._toggle()

func _on_finished(sim: Sim) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var r := Results.new()
	_ui.add_child(r)
	r.setup(sim, match_view.names, match_view.colours, match_view.sources, _ranked, match_view.achievements.fresh if match_view.achievements != null else [])
	r.closed.connect(open_lobby)

func _unhandled_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo(): return
	if ev is InputEventKey and ev.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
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
	var toggle: bool = (ev is InputEventKey and ev.keycode == KEY_ESCAPE) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START)
	var leave: bool = (ev is InputEventKey and ev.keycode == KEY_Q) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_BACK)
	if toggle:
		match_view.running = not match_view.running
		if match_view.running:
			_pause.get_parent().queue_free()
			_pause = null
		else:
			_notice("Paused\n\nEsc or Start: carry on\nQ or Back: leave the match")
	elif leave and not match_view.running:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		open_lobby()

## Esc or Back asks before quitting, so a stray press in the lobby loses nothing.
func _lobby_input(ev: InputEvent) -> void:
	var key: int = ev.keycode if ev is InputEventKey else KEY_NONE
	var btn: int = ev.button_index if ev is InputEventJoypadButton else JOY_BUTTON_INVALID
	if _pause == null:
		if key == KEY_ESCAPE and lobby.close_options(): return
		if key != KEY_ESCAPE and btn != JOY_BUTTON_BACK: return
		lobby.set_process(false)
		_notice("Quit Fray?\n\nEsc or B: stay\nQ or Back: quit")
	elif key == KEY_Q or btn == JOY_BUTTON_BACK: quit.call()
	elif key == KEY_ESCAPE or btn == JOY_BUTTON_B or btn == JOY_BUTTON_START:
		_pause.get_parent().queue_free()
		_pause = null
		lobby.resume()

func _notice(text: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color("1d1226d8")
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
	if _post != null:
		_post.visible = not (is_instance_valid(match_view) and match_view.sim.phase == Sim.Phase.PICK)
