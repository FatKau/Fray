extends SceneTree
## The way down from the lobby, the level computer, and building, naming and keeping a level with a controller;
## also BO2 maps, fraying cables and the edge. godot --headless --path . -s tests/lair.gd
class Hand extends LocalInput:
	var press := SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	func connected() -> bool: return true
	func frame(_m := false, _f := Vector2.ZERO, _o := Vector2.ZERO) -> SimInput: return press
var fails := 0
var hand := Hand.new("pad", 0)
var pad: PadEditor

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func tap(move: Vector2, buttons := 0) -> void:
	hand.press = SimInput.make(move, Vector2.RIGHT, buttons)
	await process_frame
	await process_frame
	hand.press = SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	await process_frame
	await process_frame

func push(b: String, times := 1) -> void:
	for i in times:
		pad.fake = {b: true}
		await process_frame
		await process_frame
		if not is_instance_valid(pad): return
		pad.fake = {}
		await process_frame
		await process_frame

func choose(text: String) -> void:
	for i in 40:
		if pad.menu.rows[pad.menu.at].text.begins_with(text): break
		await push("down")
	await push("ok")

func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/l_%s.png" % n)

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	Achievements.path_ = "user://test_achievements.json"
	DirAccess.remove_absolute(Achievements.path_)
	Records.path_ = "user://test_lair_records.json"
	var before := Content.my_levels()
	Lovers.women = 1
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.lobby._devices.append(hand)
	m.lobby.join(hand)
	m.lobby._build()
	await process_frame
	m.lobby.view.sim.fighters[0].pos = Vector2(4140, 478.0 - m.lobby.view.sim.fighters[0].half.y)
	for i in 12: await physics_frame
	ok(m.lobby._venue_at(m.lobby.view.sim.fighters[0]).get("id", "") == "lair", "there is something under the firing range")
	m.lobby.view._cam.position = Vector2(4140, 250)
	await shot("hatch")
	await tap(Vector2.DOWN)
	ok(m.lobby is Lair and m.lobby.humans().size() == 1, "down goes to the lair, with the same player")
	if not m.lobby is Lair: return quit(1)
	await create_timer(0.8).timeout
	var f: SimFighter = m.lobby.view.sim.fighters[0]
	ok(f.grounded and absf(f.pos.x - LairArt.LIFT.x) < 80.0, "out of the lift, on its floor")
	var heard := []
	var sides := []
	for x in [-900.0, -430.0, LairArt.DESK.x, 1000.0]:
		f.pos.x = x
		await create_timer(1.5).timeout
		heard.append(m.lobby._bleeps.map(func(b): return roundi(b._p.volume_db) if b._p.playing else -60))
		sides.append(m.lobby._bleeps.map(func(b): return roundi(b._p.get_global_transform_with_canvas().origin.x - root.get_visible_rect().size.x * 0.5)))
	ok(heard[1][0] > heard[1][1] and heard[2][1] > heard[2][0] and heard.all(func(h): return h.max() > -40 and h.max() <= -20), "the servers and the computer bleep, each louder close by: %s dB" % [heard])
	ok(sides[0].min() > 50 and sides[3].max() < -50, "from the side they are on: %s" % [sides])
	ok(m.lobby._bleeps[0]._p.pitch_scale != m.lobby._bleeps[1]._p.pitch_scale, "and never in step")
	f.pos.x = LairArt.DESK.x
	await shot("room")
	await tap(Vector2.DOWN)
	ok(m.lobby._menu != null, "down at the computer opens the list")
	await shot("list")
	await tap(Vector2.ZERO, SimInput.JUMP)
	ok(m.lobby._keys != null, "a new level asks for a name")
	for i in 3: await tap(Vector2.RIGHT)
	await tap(Vector2.ZERO, SimInput.JUMP)
	await tap(Vector2.LEFT)
	await tap(Vector2.ZERO, SimInput.JUMP)
	ok(m.lobby._keys.text == "Dc", "spelled on the grid: " + m.lobby._keys.text)
	await shot("name")
	m.lobby._keys.text = "Zz Test Level"
	m.lobby._keys.at = Vector2i(9, 3)
	await tap(Vector2.ZERO, SimInput.JUMP)
	await process_frame
	var e: LevelEditor = m.editor
	ok(e != null and e.map.title == "Zz Test Level" and e.path.begins_with("user://levels/"), "and the editor opens on it")
	pad = e.pad
	await push("up")
	ok(pad.on and not e._frame.visible, "touching the controller puts the mouse panel away")
	pad.at = Vector2(0, 100)
	await push("add")
	ok(pad.menu != null, "square lists the pieces")
	await shot("pieces")
	await choose("Loose block")
	ok(e.picked is ArenaCrate and pad.holding, "the piece is in hand")
	pad.fake = {"stick": Vector2(0, -1)}
	for i in 20: await process_frame
	pad.fake = {}
	await push("ok")
	var at: Vector2 = e.picked.position
	ok(not pad.holding and at.y < 60.0, "carried up and put down at %s" % at)
	pad.fake = {"right_stick": Vector2(1, 0)}
	for i in 30: await process_frame
	pad.fake = {}
	await process_frame
	ok(e.picked.size.x > 80.0 and fmod(e.picked.size.x, 10.0) == 0.0, "the right stick makes it %.0f wide" % e.picked.size.x)
	await push("right")
	ok(e.picked.position.x == at.x + 10.0, "the pad arrows nudge")
	var n := e.map.get_child_count()
	await push("piece")
	await choose("Copy to the other side")
	ok(e.map.get_child_count() == n + 1, "copied across")
	await push("undo")
	ok(e.map.get_child_count() == n, "undone")
	await shot("build")
	await push("start")
	await shot("menu")
	await choose("Save")
	ok(FileAccess.file_exists(e.path) and not e.dirty and Content.my_levels().size() == before.size() + 1, "saved")
	# As after closing the game: nothing kept in memory.
	Content.forget_arenas()
	var read: Arena = ResourceLoader.load(e.path, "", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	ok(read.title == "Zz Test Level" and read.find_children("*", "Node2D", true, false).any(func(c): return c is ArenaCrate and c.position == e.map.get_child(n - 1).position), "read back from disk with its name and pieces")
	read.free()
	ok(Content.arena_data().any(func(d): return d.title == "Zz Test Level"), "in the map rotation")
	await push("start")
	await choose("Play it")
	await process_frame
	ok(m.match_view != null, "plays")
	for i in 100: m.match_view.advance()
	m._leave_match()
	await process_frame
	pad = m.editor.pad
	ok(m.editor.map.title == "Zz Test Level", "and back to building")
	await push("up")
	await push("start")
	await choose("Leave")
	for i in 4: await process_frame
	ok(m.lobby is Lair, "leaving goes back to the lair")
	f = m.lobby.view.sim.fighters[0]
	ok(absf(f.pos.x - LairArt.DESK.x) < 100.0, "beside the computer")
	await create_timer(0.8).timeout
	await tap(Vector2.DOWN)
	await tap(Vector2.ZERO, SimInput.BLOCK)
	await couple(m.lobby, f)
	f = m.lobby.view.sim.fighters[0]
	f.pos.x = LairArt.DESK.x
	await physics_frame
	await tap(Vector2.DOWN)
	ok(m.lobby._menu != null and m.lobby._menu.rows.any(func(r): return r.text.begins_with("Zz Test Level")), "the level is in its list")
	await tap(Vector2.ZERO, SimInput.BLOCK)
	f.pos.x = LairArt.LIFT.x
	await physics_frame
	await tap(Vector2.DOWN)
	ok(m.lobby is Lair, "down does nothing at the lift")
	await tap(Vector2.UP)
	for i in 4: await process_frame
	ok(m.lobby is Hub and m.lobby.humans().size() == 1, "the lift goes back up")
	var wore := Lovers._worn
	ok(not Achievements.unlocked("rebel", Achievements.load_stats()) and Achievements.load_stats().get("scandals", 0.0) == 0.0, "finding him with one woman opens nothing")
	Lovers.women = 2
	m.open_lair()
	await process_frame
	ok(m.lobby._lovers.both() and not m.lobby._lovers.dresses[0] in wore, "the couple are back on the next visit, and her dress is not the same")
	ok(m.lobby._lovers.hp.size() == 3, "this time there are two of her")
	await couple(m.lobby, m.lobby.view.sim.fighters[0])
	m.open_lobby("lair")
	await process_frame
	var seat: Dictionary = m.lobby.humans()[0]
	for i in 5: if not Achievements.skins().get(seat.skin, {}).has("hint"): m.lobby._next_outfit(seat)
	ok(Achievements.skins().get(seat.skin, {}).has("hint") and m.lobby.worn(seat) == seat.skin, "back up, the jacket can be put on straight away: %s" % seat.skin)
	await shot("jacket")
	visits()
	for p in Content.my_levels(): if not p in before: DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(LevelEditor.KEEP + "zz_test_level.tscn")
	Content.forget_arenas()
	rules()
	DirAccess.remove_absolute(Achievements.path_)
	print("lair: %d failed" % fails)
	quit(1 if fails else 0)

## Many visits: her dress, how often there are two of her, and each of them dying first.
func visits() -> void:
	Lovers.women = 0
	var last := []
	var worn := {}
	var pairs := 0
	var fresh := true
	var apart := true
	for i in 1000:
		var l := Lovers.new()
		root.add_child(l)
		for d in l.dresses:
			worn[d] = true
			if d in last: fresh = false
		if l.dresses.size() == 2:
			pairs += 1
			if l.dresses[0] == l.dresses[1]: apart = false
		last = l.dresses
		l.free()
	ok(fresh and worn.size() == Lovers.DRESSES.size(), "over 1000 visits she wears all %d dresses, never one from the time before" % worn.size())
	ok(pairs > 140 and pairs < 260, "two of her on about one visit in five: %d in 1000" % pairs)
	ok(apart, "and those two never dress the same")
	for n in [1, 2]:
		Lovers.women = n
		for i in n + 1:
			var l := Lovers.new()
			root.add_child(l)
			l.hurt(i, 999.0, Vector2.RIGHT)
			var from := l.position.x
			var ran := 0.0
			var quiet := true
			for k in 300:
				l._process(1.0 / 30.0)
				ran = maxf(ran, absf(l.position.x - from))
				if l.doing != Lovers.STROLL or l.words != "": quiet = false
			ok(quiet and ran > 100.0 and range(n + 1).all(func(o): return l.alive(o) == (o != i) and l._all[o].visible == (o != i)), "with %d of her, number %d dies and the rest run off" % [n, i])
			l.free()
	Lovers.women = 0

## Those who are down there: wandering, kissing when found, caught, and off again.
func couple(lair: Lair, f: SimFighter) -> void:
	var l: Lovers = lair._lovers
	var women := l.hp.size() - 1
	var tag := "" if women == 1 else "_two"
	var said := l._chatter.chirps      # they may have been walked in on already
	f.pos.x = -1000.0
	await physics_frame
	await process_frame
	l.position.x = 600.0
	l._shy = 0.0
	l._left = 0.0
	l.kiss()
	l._left = 0.0
	var low := INF
	var high := -INF
	var kissed := false
	for i in 1500:                 # 50 seconds of theirs
		l._process(1.0 / 30.0)
		low = minf(low, l.position.x)
		high = maxf(high, l.position.x)
		if i > 5 and l.doing == Lovers.KISS: kissed = true
	ok(high - low > 200.0 and low >= Lovers.FROM and high <= Lovers.TO, "the couple wander about the room, %.0f to %.0f" % [low, high])
	ok(kissed and l.words == "", "stopping to kiss, and nobody has caught them")
	l.position.x = 500.0
	l.stroll()
	l._goal = 200.0
	await shot("stroll" + tag)
	l.position.x = 500.0
	l._goal = 200.0
	f.pos.x = 100.0
	for i in 5: await process_frame
	ok(l.doing == Lovers.KISS, "whoever comes across them finds them kissing")
	f.pos.x = l.position.x - 100.0
	for i in 5: await process_frame
	ok(l.doing == Lovers.KISS, "still kissing with someone right there")
	ok(l._chatter.chirps == said, "and too busy to chirp")
	await shot("kiss" + tag)
	var given := {}
	var end := Time.get_ticks_msec() + 5000
	while l.doing == Lovers.KISS and Time.get_ticks_msec() < end:
		if absf(l._lean) == 1.0: given[l._turn] = l._him.flip_h
		await process_frame
	ok(given == ({1: false} if women == 1 else {1: false, 2: true}), "he turns to each of them, %s" % given)
	ok(l.doing == Lovers.CAUGHT and l.words == "How did you find us down here???", "then they notice")
	var jackets := Achievements.skins().keys().filter(func(k): return Achievements.skins()[k].stat == "scandals")
	ok(jackets.size() == 4 and jackets.all(func(k): return Achievements.unlocked(k, Achievements.load_stats()) == (women == 2)), "the leather jackets are %s" % ("open and saved" if women == 2 else "still locked"))
	ok((lair._news_left > 0.0) == (women == 2), "announced: '%s'" % lair._news)
	var at := l.position.x
	lair._build()
	await process_frame
	ok(lair._lovers == l and l.is_inside_tree() and l.position.x == at and l.doing == Lovers.CAUGHT, "someone joining does not disturb them")
	await shot("found" + tag)
	var chirps := l._chatter.chirps
	if women == 2:
		lair._news_left = 0.0
		l._caught(1.0)
		ok(lair._news_left <= 0.0, "finding them again says nothing new")
	for i in 150: l._process(1.0 / 30.0)
	ok(l.doing == Lovers.STROLL and l.words == "", "and they wander off")
	ok(l._chatter.chirps > chirps + 4 and l._chatter.chirps - said < 16, "chirping while they talk, %d times" % (l._chatter.chirps - said))
	chirps = l._chatter.chirps
	for i in 60: l._process(1.0 / 30.0)
	ok(l._chatter.chirps == chirps, "and not afterwards")
	l.position.x = 300.0
	l.stroll()
	f.pos.x = 100.0
	var shoot := func(i: int) -> void:
		var s := SimShot.new()
		s.pos = l.body(i).get_center() - Vector2(110, 0)
		s.vel = Vector2(1900, 0)
		s.life = 60
		s.damage = 60.0
		s.radius = 8.0
		s.hit = range(100, 101 + women).filter(func(t): return t != 100 + i)
		lair.view.sim.shots.append(s)
	shoot.call(1)
	for i in 10: await physics_frame
	ok(l.both() and l.hp[1] < 50.0, "one shot hurts her, %s" % [l.hp])
	shoot.call(1)
	for i in 10: await physics_frame
	ok(not l.alive(1) and l.alive(0) and not l._her.visible and l._him.visible and l.doing == Lovers.STROLL, "two kill her, and he runs")
	if women == 2:
		for n in 2:
			shoot.call(2)
			for i in 10: await physics_frame
		ok(not l.alive(2) and not l._all[2].visible and l.alive(0) and l.doing == Lovers.STROLL, "the other woman goes the same way")
	await shot("alone" + tag)
	for i in 300: l._process(1.0 / 30.0)
	ok(l.doing == Lovers.STROLL and l.words == "", "alone, he neither kisses nor speaks")
	ok(l._chatter.chirps == chirps and not l._chatter.playing, "nor chirps")
	shoot.call(0)
	for i in 10: await physics_frame
	shoot.call(0)
	for i in 10: await physics_frame
	ok(not l.alive(0) and not l._him.visible, "and he can go the same way")
	lair._build()
	await process_frame
	ok(not lair._lovers.alive(0), "someone joining does not bring them back")

func rules() -> void:
	var idle := SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	var ps := [{"name": "", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "", "class_id": "duffel", "team": 1, "handicap": 100}]
	for halves in [2, 1]:
		var s := Sim.new(Content.match_config(ps, {"seed": 4, "opening_pick": false, "powerups": "off", "halves": halves, "rounds_to_win": 9}))
		var fights := []           # [map, whether that fight won the point]
		var order := [0, 1, 0, 1, 1, 0, 0]
		for w in order:
			while s.phase != Sim.Phase.FIGHT: s.step([SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP if s.tick % 2 else 0), SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP if s.tick % 2 else 0)])
			var map := s.arena_idx
			s._hurt(s.fighters[1 - w], 9999.0, w, "shot")
			while s.phase == Sim.Phase.FIGHT: s.step([idle, idle])
			fights.append([map, s.full_round])
		var good := true
		for i in range(1, fights.size()): if (fights[i][0] != fights[i - 1][0]) != fights[i - 1][1]: good = false
		ok(good, "BO%d: a new map only when a point is won %s" % [halves, fights])
	var canopy: Array = Content.graveyard().filter(func(d): return d.title == "Lantern Canopy")
	var s := Sim.new(Content.match_config(ps, {"opening_pick": false, "arenas": canopy}))
	var roomy := true
	for m in Content.arena_data() + Content.graveyard():
		var w := Sim.new(Content.match_config(ps, {"opening_pick": false, "arenas": [m]}))
		for c in w.crates:
			if c.hung and (w.arena().blocks.any(func(b): return b.rect.intersects(c.peg_rect())) or w.crates.any(func(o): return o != c and o.rect().intersects(c.peg_rect()))):
				roomy = false
				print("        ", m.title, " ", c.pos)
	ok(roomy, "every hanger is clear of the blocks around it")
	s._set_phase(Sim.Phase.FIGHT)
	var c: SimCrate = s.crates[0]
	s._strike(c, 500.0, Vector2.RIGHT)
	ok(c.hung, "shooting a canopy itself does not drop it")
	var shot := SimShot.new()
	shot.pos = c.pos + c.peg - Vector2(90, 0)
	shot.vel = Vector2(1900, 0)
	shot.life = 100
	shot.damage = 5.0
	shot.radius = 8.0
	s.shots.append(shot)
	for i in 8: s.step([idle, idle])
	ok(not c.hung and not shot.dead, "one weak shot at its hanger does, and flies on")
	var f: SimFighter = s.fighters[0]
	f.pos = Vector2(s.arena().bounds.end.x - 5.0, 0)
	var inside := s.off_edge(f)
	f.pos.x += 10.0
	ok(not inside and s.off_edge(f), "the line drawn is where blocking starts to save you")
