extends SceneTree
## The sliders for movement and bullets: what they do in a game, and working them by key, pad and in both menus.
## godot --headless --path . -s tests/tweaks.gd
class Hand extends LocalInput:
	var press := SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	func connected() -> bool: return true
	func frame(_m := false, _f := Vector2.ZERO, _o := Vector2.ZERO) -> SimInput: return press

var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame

## [top speed, jump height, bullet speed, how far a 45 degree shot goes before it is level again]
func measure(tweaks: Dictionary) -> Array:
	var ps := [{"name": "", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "", "class_id": "cosy", "team": 1, "handicap": 100}]
	var s := Sim.new(Content.match_config(ps, {"opening_pick": false, "sandbox": true, "tweaks": tweaks}))
	var f: SimFighter = s.fighters[0]
	var st: Dictionary = f.stats
	return [st.speed, st.jump * st.jump, st.shot_speed, st.shot_speed * st.shot_speed / (Tuning.FEELS.default.shot_pull / st.range)]

## Plays the recording's moves in the simulation, in its own pixels: 1.24 times smaller.
func feels() -> void:
	var ps := [{"name": "", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "", "class_id": "cosy", "team": 1, "handicap": 100}]
	var s := Sim.new(Content.match_config(ps, {"opening_pick": false, "powerups": "off", "tweaks": {"feel": "default"}, "arenas": [{"title": "", "bounds": Rect2(-4000, -2000, 8000, 3000),
		"blocks": [{"rect": Rect2(-4000, 0, 8000, 100), "one_way": false}], "spawns": [Vector2(-3000, 0), Vector2(3000, 0)], "powerups": []}]}))
	var f: SimFighter = s.fighters[0]
	s._set_phase(Sim.Phase.FIGHT)
	var idle := SimInput.make(Vector2.ZERO, Vector2.UP, 0)
	for i in 20: s.step([idle, idle])
	for c in [[60, 202.0, 0.30, "full jump"], [5, 142.0, 0.23, "tapped jump"]]:
		for i in 20: s.step([idle, idle])
		var from := f.pos.y
		var top := 0.0
		var when := 0
		for i in 60:
			s.step([SimInput.make(Vector2.ZERO, Vector2.UP, SimInput.JUMP if i < c[0] else 0), idle])
			if from - f.pos.y > top:
				top = from - f.pos.y
				when = i + 1
		ok(absf(top / 1.24 / c[1] - 1.0) < 0.08 and absf(when / 60.0 - c[2]) < 0.04, "ROUNDS %s: %.0f px in %.2f s (recording %.0f in %.2f)" % [c[3], top / 1.24, when / 60.0, c[1], c[2]])
	for i in 60: s.step([SimInput.make(Vector2.RIGHT, Vector2.UP, 0), idle])
	ok(absf(f.vel.x / 1.24 / 395.0 - 1.0) < 0.03, "ROUNDS run: %.0f px/s (recording 395)" % (f.vel.x / 1.24))
	s.step([SimInput.make(Vector2.ZERO, Vector2.UP, SimInput.SHOOT), idle])
	var start: float = s.shots[0].pos.y - s.shots[0].vel.y / 60.0      # the muzzle
	var high := 0.0
	var t := 0
	for i in 60:
		s.step([idle, idle])
		if s.shots.is_empty(): break
		if start - s.shots[0].pos.y > high:
			high = start - s.shots[0].pos.y
			t = i + 1
	ok(absf(high / 1.24 / 485.0 - 1.0) < 0.05 and absf(t / 60.0 - 0.6) < 0.05, "ROUNDS shot straight up: %.0f px in %.2f s (recording 485 in 0.60)" % [high / 1.24, t / 60.0])

func near(a: float, b: float) -> bool: return absf(a / b - 1.0) < 0.001

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	Achievements.path_ = "user://test_achievements.json"
	if FileAccess.file_exists(Tweaks.file()): DirAccess.remove_absolute(Tweaks.file())
	if FileAccess.file_exists(Music.file()): DirAccess.remove_absolute(Music.file())
	ok(Tweaks.file() == "user://test_tweaks.json" and Tweaks.ROWS.all(func(r): return Tweaks.values()[r[0]] == 1.0) and Tweaks.values().feel == "default", "normal to begin with")
	var plain := measure({})
	ok(measure(Tweaks.values()) == plain, "all at 100% changes nothing")
	var m := measure({"speed": 1.5, "jump": 1.2, "shot_speed": 1.4, "shot_far": 0.8})
	ok(near(m[0] / plain[0], 1.5) and near(m[1] / plain[1], 1.2) and near(m[2] / plain[2], 1.4) and near(m[3] / plain[3], 0.8), "each slider moves its own number and no other")
	feels()
	var main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hub = main.lobby
	var h := Hand.new("mouse")
	hub._devices.append(h)
	hub.join(h)
	hub._build()
	var seat: Dictionary = hub.humans()[0]
	var was: float = hub.view.sim.fighters[0].stats.speed
	seat.in_opts = true
	seat.opt = hub.SETTINGS.find(hub.TWEAKS_ROW)
	await process_frame
	h.press = SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP)
	await process_frame
	await process_frame
	h.press = SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	ok(hub._tweaks != null and not hub._sheet.visible, "the lobby's settings open them")
	for i in 4: await key(KEY_RIGHT)
	ok(near(hub.view.sim.fighters[0].stats.speed / was, 1.2), "four presses right: 20% faster at once, in the lobby")
	await key(KEY_S)
	await key(KEY_A)
	ok(near(Tweaks.values().jump, 0.95), "down and left: jumps 5% lower")
	await key(KEY_ESCAPE)
	await process_frame
	await process_frame
	ok(hub._tweaks == null and seat.in_opts and hub._sheet.visible and main._pause == null, "Esc goes back to the settings, no further")
	seat.in_opts = false
	Tweaks._file = ""
	ok(near(Tweaks.values().speed, 1.2), "kept for next time")
	# Music: its own volume here and in matches, remembered.
	ok(main.music.stream != null and main.music.playing and main.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and main.music.stream.loop_end == 6702545, "the lobby has looping music")
	ok(Music.volume("lobby") == 0.5 and near(Music.volume("match"), 0.3), "half volume here and less in matches to begin with")
	for old in [['{"lobby": 0.2, "match": 0.0}', 0.3], ['{"lobby": 0.2, "match": 0.6}', 0.6], ['{"lobby": 0.2, "match": 0.0, "edition": 2}', 0.0]]:
		FileAccess.open(Music.file(), FileAccess.WRITE).store_string(old[0])
		Music._file = ""
		ok(absf(Music.volume("match") - old[1]) < 0.001 and near(Music.volume("lobby"), 0.2), "kept as %s: %s" % [old[0], Music.volume("match")])
	Music.put("match", 0.0)
	Music._file = ""
	ok(Music.volume("match") == 0.0, "switched off, it stays off")
	Music.put("lobby", 0.5)
	Music.put("match", 0.3)
	seat.in_opts = true
	seat.opt = hub.SETTINGS.find(hub.LOBBY_MUSIC_ROW)
	for n in 5:
		h.press = SimInput.make(Vector2.LEFT, Vector2.RIGHT, 0)
		await process_frame
		await process_frame
		h.press = SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
		await process_frame
		await process_frame
	ok(Music.shown("lobby") == "Off" and "Lobby music     ◀ Off ▶" in hub._sheet_text.text, "the settings turn it down to off")
	await create_timer(1.6).timeout
	ok(main.music.stream_paused, "and it goes quiet")
	Music.put("lobby", 0.3)
	await create_timer(1.6).timeout
	ok(main.music.playing and absf(main.music.volume_db - Music.level(0.3)) < 0.1, "and comes back")
	Music._file = ""
	ok(near(Music.volume("lobby"), 0.3), "kept for next time too")
	seat.in_opts = false
	# In a match, from the pause screen.
	main.start_match([{"name": "a", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "b", "class_id": "duffel", "team": 1, "handicap": 100}], {"opening_pick": false}, [h, Bot.new(1, 0.3, 1)], Content.COLOURS)
	await process_frame
	var sim: Sim = main.match_view.sim
	ok(near(sim.fighters[0].stats.speed / plain[0], 1.2), "a match starts with them")
	var played: float = main.music.get_playback_position()
	for i in 90: await physics_frame
	ok(main.music.playing and not main.music.stream_paused and main.music.get_playback_position() >= played and played > 0.0 and absf(main.music.volume_db - Music.level(0.3)) < 0.1, "the music carries on into it: %.1f to %.1f s" % [played, main.music.get_playback_position()])
	await key(KEY_ESCAPE)
	var panel: Array = main._ui.find_children("*", "TweakPanel", true, false)
	if panel.is_empty(): panel = main._pause.get_parent().find_children("*", "PanelContainer", true, false)
	ok(not main.match_view.running and panel.size() == 1, "the pause screen has them")
	var held := InputEventKey.new()      # still running left as the game stops
	held.keycode = KEY_A
	held.physical_keycode = KEY_A
	held.pressed = true
	held.echo = true
	for i in 5: Input.parse_input_event(held)
	Input.flush_buffered_events()
	await key(KEY_LEFT)
	ok(near(Tweaks.values().speed, 1.2), "nothing moves until one is picked")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	for i in 3: await key(KEY_RIGHT)
	ok(near(sim.fighters[1].stats.shot_speed / plain[2], 1.15), "and they change the match behind, for everyone")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	for i in 4: await key(KEY_RIGHT)
	ok(near(Music.volume("match"), 0.7) and main.music.place == "match", "with a slider for the music in matches")
	Music.put("match", 0.0)
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	ok(near(sim.fighters[0].stats.speed / plain[0], 1.2 * Tuning.BASE.speed / 490.0) and Tweaks.values().feel == "classic", "the classic feel switches in mid-match")
	await key(KEY_ENTER)
	ok(Tweaks.values().feel == "default", "and back again")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	ok(near(sim.fighters[0].stats.speed / plain[0], 1.0) and Tweaks.ROWS.all(func(r): return Tweaks.values()[r[0]] == 1.0), "back to normal in one press")
	await key(KEY_ESCAPE)
	await process_frame
	ok(main.match_view.running and main._pause == null, "Esc carries on")
	for i in 60: await physics_frame
	DirAccess.remove_absolute(Tweaks.file())
	# Everyone runs at the default rate give or take their class's own percentage.
	var pace := {}
	for id in Content.classes():
		var one := [{"name": "", "class_id": id, "team": 0, "handicap": 100}, {"name": "", "class_id": "cosy", "team": 1, "handicap": 100}]
		pace[id] = Sim.new(Content.match_config(one, {"opening_pick": false, "tweaks": {}})).fighters[0].stats.speed
	print(pace)
	ok(near(pace.cosy, 490.0) and near(pace.pincushion, 490.0) and near(pace.duffel, 441.0) and near(pace.mitten, 563.5), "each class's percentage sits on top")
	print("tweaks: %d failed" % fails)
	quit(1 if fails else 0)
