extends SceneTree
## Plays through lobby, match, results and back using real key events. Uses its own records file.
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		printerr("FAIL: ", what)

func _init() -> void: run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func key(k: Key, uni := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.unicode = uni
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)

func type_name(n: String) -> void:
	for c in n: await key(OS.find_keycode_from_string(c.to_upper()), c.unicode_at(0))
	await key(KEY_ENTER)

## Readies everyone up with real keys and checks a new match starts.
func replay(m: Main, keys: Array, what: String, people := 2) -> void:
	if m.lobby == null: return
	for k in keys: await key(k)
	ok(m.lobby.humans().size() == people, "no extra players join " + what)
	ok(m.lobby.humans().all(func(s): return s.ready), "everyone can ready up " + what)
	await create_timer(1.6).timeout
	ok(m.match_view != null and m.lobby == null, "a new match starts " + what)

func finish(m: Main) -> void:
	var v := m.match_view
	while v.sim.phase != Sim.Phase.MATCH_END:
		if v.sim.phase == Sim.Phase.FIGHT: v.sim._hurt(v.sim.fighters[1], 9999.0, 0, "shot")
		v.advance()
	await create_timer(1.8).timeout

func run() -> void:
	Main.use_garden = false
	Records.path_ = "user://test_ui.json"
	Lobby.prefs_path = "user://test_ui_characters.json"
	if FileAccess.file_exists(Lobby.prefs_path): DirAccess.remove_absolute(Lobby.prefs_path)
	Achievements.path_ = "user://test_achievements.json"
	Ratings.path_ = "user://test_ratings.json"
	DirAccess.remove_absolute(Records.path_)
	var m: Main = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await frames(5)
	# Backing out of the lobby asks first.
	var quits := [0]
	m.quit = func(): quits[0] += 1
	await key(KEY_Q)
	ok(quits[0] == 0, "Q alone does not quit")
	await key(KEY_ESCAPE)
	await key(KEY_SPACE)
	ok(m.lobby.humans().is_empty(), "the lobby waits while asking to quit")
	await key(KEY_ESCAPE)
	await key(KEY_Q)
	ok(quits[0] == 0, "Esc again stays")
	await key(KEY_ESCAPE)
	await key(KEY_Q)
	ok(quits[0] == 1, "Esc then Q quits")
	await key(KEY_ESCAPE)
	await key(KEY_SPACE)
	ok(m.lobby.slots[0] != null, "space joins")
	# Class, outfit, then the name.
	for i in 2: await key(KEY_S)
	await key(KEY_SPACE)
	await type_name("wasd")
	ok(m.lobby.slots[0].name == "wasd", "typed a name, got " + str(m.lobby.slots[0].name))
	await key(KEY_SLASH)
	for i in 2: await key(KEY_DOWN)
	await key(KEY_SLASH)
	await type_name("sew")
	ok(m.lobby.slots[1] != null and m.lobby.slots[1].name == "sew", "second keyboard player named")
	ok(m.lobby.slots[0].row == 2, "typing leaves the other player's menu alone")
	m.lobby.opts.merge({"bots": 0, "rounds": 1, "opening": false}, true)
	ok(m.lobby.is_ranked(), "two named players are ranked")
	for i in 3: await key(KEY_W)
	await key(KEY_SPACE)
	for i in 3: await key(KEY_UP)
	await key(KEY_SLASH)
	ok(m.lobby.slots.slice(0, 2).all(func(s): return s.ready), "both ready")
	await create_timer(1.6).timeout
	ok(m.match_view != null, "match starts")
	if m.match_view != null:
		var v := m.match_view
		v.replays = false
		await key(KEY_ESCAPE)
		ok(not v.running, "pauses")
		await key(KEY_ESCAPE)
		ok(v.running, "resumes")
		while v.sim.phase == Sim.Phase.COUNTDOWN: v.advance()
		# A real shot, so that everything that watches the match sees it land.
		var shot := SimShot.new()
		shot.owner = 0
		shot.team = v.sim.fighters[0].team
		shot.pos = v.sim.fighters[1].pos
		shot.vel = Vector2(200, 0)
		shot.life = 60
		shot.damage = 9999.0
		shot.radius = 8.0
		v.sim.fighters[1].block_t = 0
		v.sim.fighters[1].safe_t = 0      # open maps begin with a moment when nobody can be shot
		v.sim.shots.append(shot)
		while v.sim.phase != Sim.Phase.MATCH_END: v.advance()
		await create_timer(1.8).timeout
		var d := Records.load_all()
		ok(d.wasd.wins == 1 and d.sew.vs.wasd.l == 1 and roundi(d.wasd.elo) == 1362 and roundi(d.sew.elo) == 1038, "result saved, both new: 162 up and down")
		ok(d.wasd.stats.kills == 1 and d.wasd.stats.won == 1 and d.sew.stats.deaths == 1 and d.sew.stats.lost == 1 and d.wasd.stats.rounds_won >= 1, "and what they did")
		ok(v.sim.config.fair, "with the same skill odds for both")
		await key(KEY_SPACE)
		await frames(5)
		ok(m.lobby != null and m.lobby.slots[0].name == "wasd", "back to lobby with the same players")
		await replay(m, [KEY_SPACE, KEY_SLASH], "after the results")
		# Leaving from the pause menu goes back to the lobby too.
		await key(KEY_ESCAPE)
		await key(KEY_Q)
		await frames(5)
		ok(m.lobby != null, "Q leaves a paused match")
		await replay(m, [KEY_SPACE, KEY_SLASH], "after leaving a match")
		await key(KEY_ESCAPE)
		await key(KEY_Q)
		await frames(5)
		if m.lobby != null:
			# Block leaves the seat; then one guest plays a bot, and again.
			await key(KEY_SHIFT)
			await key(KEY_COMMA)
			ok(m.lobby.humans().is_empty(), "both can leave their seats")
			m.lobby.opts.bots = 1
			await key(KEY_SPACE)
			await key(KEY_W)
			for i in 3:
				await replay(m, [KEY_SPACE], "guest and bot, match %d" % (i + 1), 1)
				if m.match_view == null: break
				await finish(m)
				await key(KEY_SPACE)
				await frames(5)
				ok(m.lobby != null, "back to lobby after guest match %d" % (i + 1))
			# A seat whose controller is gone must not block the start.
			if m.lobby != null:
				var seat := m.lobby.join(LocalInput.new("pad", 7))
				await frames(3)
				ok(not m.lobby.slots.has(seat), "unplugged controller frees its seat")
	# Firing range: open it from the lobby with real keys, shoot, add a patch, leave.
	if m.lobby != null:
		m.lobby.slots = [null, null, null, null]
		await key(KEY_SPACE)
		await key(KEY_W)
		await key(KEY_W)
		await key(KEY_SPACE)
		await frames(5)
		ok(m.sandbox != null and m.match_view != null, "firing range opens")
	if m.sandbox != null:
		var b := m.sandbox
		var v := m.match_view
		v.sources[0] = Dummy.new(0)
		var shoot := SimInput.make(Vector2.ZERO, Vector2.from_angle(PI + 0.19), SimInput.SHOOT)
		for i in 100:
			var fr := [shoot if i == 40 else SimInput.new()]
			for k in range(1, 4): fr.append(SimInput.new())
			v.sim.step(fr)
			v.stepped.emit(v.sim.events)
		ok(b.tally.has(1) and b.tally[1].total > 10.0, "dummy shows damage: " + b.readout(1))
		# Standing in a toxic cloud: one number counting up, however long it lasts, and it lets go afterwards.
		b._floats.clear()
		var t: SimFighter = v.sim.fighters[1]
		t.hp = 100.0
		var haze := Powers.zone(v.sim, v.sim.fighters[0], "toxic", t.pos, 125.0, 1.0, 25.0)
		await frames(3)
		ok(v._world.find_children("*", "ToxicCloud", true, false).size() == 1, "a toxic cloud is drawn")
		var most := 0
		for i in 60:
			v.sim.step([SimInput.new(), SimInput.new(), SimInput.new(), SimInput.new()])
			v.stepped.emit(v.sim.events)
			most = maxi(most, b._floats.size())
		ok(most == 1 and absf(b._floats[0].text.to_float() - 25.0) <= 1.0 and haze.life <= 0, "its damage is one number: %d shown, %s" % [most, b._floats[0].text])
		for i in 90:
			v.sim.step([SimInput.new(), SimInput.new(), SimInput.new(), SimInput.new()])
			v.stepped.emit(v.sim.events)
		ok(b._floats.is_empty(), "the number floats off when the cloud is gone")
		v.sources[0] = b.dev
		v.sim._hurt(v.sim.fighters[1], 999.0, 0, "shot")
		for i in Tuning.RESPAWN + 10: v.advance()
		ok(v.sim.fighters[1].alive and v.sim.phase == Sim.Phase.FIGHT, "dummies come back and practice goes on")
		await key(KEY_TAB)
		ok(b.open and not v.running, "menu opens and pauses")
		await key(KEY_S)
		await key(KEY_SPACE)
		ok(b.me().cards.size() == 1, "adds a patch")
		var got: Array = b.me().cards.duplicate()
		await key(KEY_W)
		await key(KEY_SPACE)
		await frames(5)
		ok(m.sandbox != null and m.sandbox != b and m.sandbox.open and m.sandbox.me().cards == got, "changing class keeps the patches")
		await key(KEY_TAB)
		await key(KEY_ESCAPE)
		await key(KEY_Q)
		await frames(5)
		ok(m.lobby != null and m.lobby.humans().size() == 1, "back to the lobby from the range")
	DirAccess.remove_absolute(Records.path_)
	print("ui: %d failed" % fails)
	quit(1 if fails else 0)
