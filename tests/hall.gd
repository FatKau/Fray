extends SceneTree
## The Hall of Records: what matches leave in the profiles, the way in and out, and every page of the book.
## godot --headless --path . -s tests/hall.gd   (with a window, add -- <folder for pictures>)
class Hand extends LocalInput:
	var press := SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	func connected() -> bool: return true
	func frame(_m := false, _f := Vector2.ZERO, _o := Vector2.ZERO) -> SimInput: return press
var fails := 0
var hand := Hand.new("pad", 0)

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func tap(move: Vector2, buttons := 0) -> void:
	hand.press = SimInput.make(move, Vector2.RIGHT, buttons)
	for i in 2: await process_frame
	hand.press = SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	for i in 2: await process_frame

func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty(): return
	# Nothing is drawn while things settle, which is what takes the time. Run with --fixed-fps 60.
	RenderingServer.render_loop_enabled = false
	await create_timer(0.8).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/h_%s.png" % n)

## One real match between bots, tallied for two names, with the rating worked out as the results screen does.
func play(seed_: int, names: Array, classes: Array) -> Sim:
	var ps := range(names.size()).map(func(i): return {"name": names[i], "class_id": classes[i], "team": i, "handicap": 100})
	var s := Sim.new(Content.match_config(ps, {"seed": seed_, "rounds_to_win": 2}))
	var bots := range(names.size()).map(func(i): return Bot.new(i, 0.95 if i == 0 else 0.4, seed_ + i))
	var who := {}
	for i in names.size(): if not names[i].begins_with("Bot"): who[i] = names[i]
	var t := Tally.new(who)
	for k in 40000:
		if s.phase == Sim.Phase.MATCH_END: break
		s.step(bots.map(func(b): return b.frame(s)))
		t.step(s, s.events)
	t.bank()
	return s

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	Achievements.path_ = "user://test_achievements.json"
	Records.path_ = "user://test_hall_records.json"
	DirAccess.remove_absolute(Records.path_)
	# A profile from before any of this was kept.
	Records.save_all({"Ada": {"elo": 1250.0, "rd": 120.0, "peak": 1290.0, "played": 1.0e9, "matches": 3, "wins": 2, "losses": 1, "vs": {}, "stats": {"matches": 3.0, "as_cosy": 3.0}}})
	var ids := Content.classes().keys()
	var kills := 0
	for i in 3:
		var s := play(i + 1, ["Ada", "Ben"], [ids[i % 4], ids[(i + 1) % 4]])
		ok(s.phase == Sim.Phase.MATCH_END, "match %d finishes" % (i + 1))
		var d := Records.load_all()
		Records.apply(d, s.standings().map(func(r): return {"name": ["Ada", "Ben"][r.id], "team": r.team, "place": r.place}), false)
		Records.save_all(d)
		kills += d.Ada.history[-1].kills
	play(9, ["Ada", "Bot 2", "Bot 3"], [ids[0], ids[1], ids[2]])
	var d := Records.load_all()
	var a: Dictionary = d.Ada
	ok(a.log.size() == 4 and a.log[0][1] == 1250.0 and is_equal_approx(a.log[-1][1], a.elo), "the rating graph starts where the old profile stood")
	ok(d.Ben.log[0][1] == Records.START and is_equal_approx(d.Ben.log[1][1] - d.Ben.log[0][1], d.Ben.log[1][3]), "and at 1200 for a new one")
	ok(a.history.size() == 4 and a.history[-1].of == 3, "every match is kept, ranked or not")
	ok(a.stats.matches == 7.0 and a.stats.kills == a.history.reduce(func(n, h): return n + h.kills, 0), "and adds up to the totals")
	ok(a.foes.Ben.get("kills", 0) == kills and a.foes.Ben.get("kills", 0) == d.Ben.foes.Ada.get("deaths", 0), "kills are kept by rival: %s" % a.foes)
	ok(a.maps.values().reduce(func(n, m): return n + m.n, 0) == a.stats.rounds and a.maps.values().all(func(m): return m.title != "" and m.won <= m.n), "rounds by map")
	ok(a.classes.values().reduce(func(n, c): return n + c.n, 0) == 4, "matches by character")
	ok(not a.cards.is_empty() and a.cards.values().all(func(c): return c.n <= 4), "upgrades held at the end")
	ok(a.stats.get("hits", 0.0) > 0.0, "bullets landed")
	ok(is_equal_approx(Records.chance(d.Ada, d.Ben) + Records.chance(d.Ben, d.Ada), 1.0) and (Records.chance(d.Ada, d.Ben) > 0.5) == (d.Ada.elo > d.Ben.elo), "chances of winning add to one")
	d["New"] = Records.fresh()
	ok(Records.ranking(d)[-1] == "New", "whoever has not played ranked comes last")
	ok(HallArt.feats({}).is_empty() and HallArt.feats(d)[0][0] == "Highest Elo", "the records board")
	Records.save_all(d)
	if not OS.get_cmdline_user_args().is_empty(): _sample()

	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.lobby._devices.append(hand)
	m.lobby.join(hand).name = "Ada"
	m.lobby._build()
	await process_frame
	var hub: Hub = m.lobby
	hub.view.sim.fighters[0].pos = Vector2(1350, 598.0 - hub.view.sim.fighters[0].half.y)
	hub.view._cam.position = Vector2(1350, 350)
	for i in 12: await physics_frame
	ok(hub._venue_at(hub.view.sim.fighters[0]).get("id", "") == "hall", "the observatory is a place in the garden")
	await shot("garden")
	await tap(Vector2.DOWN)
	ok(m.lobby is Hall and m.lobby.humans().size() == 1, "down goes in, with the same player")
	if not m.lobby is Hall: return quit(1)
	await create_timer(0.8).timeout
	var f: SimFighter = m.lobby.view.sim.fighters[0]
	ok(m.lobby._art != null and f.grounded and absf(f.pos.x - HallArt.DOOR.x) < 80.0, "just inside the door")
	var whirr: AudioStreamPlayer2D = m.lobby._whirr._p
	var heard := []
	var sides := []
	for x in [-1000.0, 0.0, 1000.0]:
		f.pos.x = x
		await create_timer(1.5).timeout
		heard.append(whirr.volume_db if whirr.playing else Cascade.HUSH)
		sides.append(whirr.get_global_transform_with_canvas().origin.x - root.get_visible_rect().size.x * 0.5)
	ok(heard.min() > -26.0 and heard[1] > heard[0] and heard[1] > heard[2] and heard[1] <= -16.0, "the motor is heard all over the room: %s dB" % [heard.map(func(v): return roundi(v))])
	ok(sides[0] > 50.0 and sides[2] < -50.0, "from under the dome: %s" % [sides.map(func(v): return roundi(v))])
	f.pos.x = -400.0
	await shot("podium")
	f.pos.x = HallArt.SCREEN.x
	await shot("room")
	await tap(Vector2.DOWN)
	var book: StatBook = m.lobby._book
	ok(book != null and book.names[book.who] == "Ada", "the book opens on the player who opened it")
	for i in StatBook.PAGES.size():
		ok(book.page == i, "page: " + StatBook.PAGES[i])
		await shot("page%d" % i)
		await tap(Vector2.RIGHT)
	ok(book.page == 0, "and round to the first")
	await tap(Vector2.ZERO, SimInput.JUMP)
	ok(book.span == 1, "jump looks further back")
	for i in book.names.size() - 1 - book.who: await tap(Vector2.DOWN)
	ok(book.names[book.who] == "New", "down goes through the players")
	# Nothing to draw yet on any page.
	for i in StatBook.PAGES.size():
		if i in [0, 1]: await shot("empty%d" % i)
		await tap(Vector2.RIGHT)
	await tap(Vector2.ZERO, SimInput.BLOCK)
	ok(m.lobby._book == null, "block closes it")
	f.pos.x = HallArt.DOOR.x
	await physics_frame
	await tap(Vector2.DOWN)
	for i in 4: await process_frame
	ok(m.lobby is Hub and m.lobby.humans().size() == 1 and m.lobby.humans()[0].name == "Ada", "the door goes back out")
	ok(m.lobby is Hub and absf(m.lobby.view.sim.fighters[0].pos.x - 1350.0) < 80.0, "in front of the observatory")
	# The end of a ranked match, with everyone's graph along the bottom.
	var four := ["Ada", "Ben", "Cleo", "Dev"]
	var end := Sim.new(Content.match_config(range(4).map(func(i): return {"name": four[i], "class_id": ids[i], "team": i, "handicap": 100})))
	for i in 4: end.fighters[i].wins = 3 - i
	end.match_winner = 0
	var before := Records.load_all()
	var r := Results.new()
	m._ui.add_child(r)
	r.setup(end, four, Content.COLOURS, [hand], true)
	var after := Records.load_all()
	ok(after.Ada.log.size() == before.Ada.log.size() + 1 and after.Ada.elo > before.Ada.elo, "a ranked result goes on the graph")
	await shot("results")
	r.queue_free()
	# With no profiles at all.
	Records.save_all({})
	var bare := StatBook.new()
	root.add_child(bare)
	for i in 3:
		bare.nav(1, 1, true, false)
		await process_frame
	ok(bare.names.is_empty(), "an empty book opens too")
	DirAccess.remove_absolute(Records.path_)
	print("hall: %d failed" % fails)
	quit(1 if fails else 0)

## Made-up players for the pictures only: a season of random results.
func _sample() -> void:
	seed(7)
	var d := {}
	var strong := {"Ada": 0.9, "Ben": 0.6, "Cleo": 0.5, "Dev": 0.3, "Elle": 0.45}
	var ids := Content.classes().keys()
	var maps := Content.arena_data()
	var cards := Content.patches().keys()
	for n in strong: d[n] = Records.fresh()
	for i in 70:
		var who := strong.keys()
		who.shuffle()
		who = who.slice(0, 2 + randi() % 3)
		var t := 1.79e9 + i * 86400.0 * 0.8
		var order := who.duplicate()
		order.sort_custom(func(a, b): return strong[a] * 10.0 + hash(a + str(i)) % 7 > strong[b] * 10.0 + hash(b + str(i)) % 7)
		Records.apply(d, order.map(func(n): return {"name": n, "team": who.find(n), "place": order.find(n) + 1}), false, t)
		for n in who:
			var p: Dictionary = d[n]
			var won: bool = order[0] == n
			var id: String = ids[(hash(n) + (i % 5) / 3) % 4]
			var h := {"t": t, "won": won, "place": order.find(n) + 1, "of": who.size(), "teams": false, "class": id, "kills": randi_range(2, 9) + 3 * int(won), "deaths": randi_range(2, 8) + 2 * int(not won), "damage": randi_range(500, 1500) + 400 * int(won), "taken": randi_range(500, 1400)}
			p.history.append(h)
			for k in {"matches": 1, "won" if won else "lost": 1, "kills": h.kills, "deaths": h.deaths, "damage": h.damage, "taken": h.taken, "shots": h.damage / 19, "hits": h.damage / 34, "seconds": randi_range(150, 400), "rounds": 8, "rounds_won": 5 if won else 2, "falls": randi() % 2, "reflects": randi() % 3, "as_" + id: 1}.keys():
				p.stats[k] = p.stats.get(k, 0.0) + float({"matches": 1, "won": 1, "lost": 1, "kills": h.kills, "deaths": h.deaths, "damage": h.damage, "taken": h.taken, "shots": h.damage / 19, "hits": h.damage / 34, "seconds": 260, "rounds": 8, "rounds_won": 5 if won else 2, "falls": 1, "reflects": 2, "as_" + id: 1}[k])
			p.stats.best_hit = maxf(p.stats.get("best_hit", 0.0), randi_range(40, 160))
			p.stats.best_round = maxf(p.stats.get("best_round", 0.0), randi_range(1, 3))
			p.stats.streak = p.stats.get("streak", 0.0) + 1.0 if won else 0.0
			p.stats.best_streak = maxf(p.stats.get("best_streak", 0.0), p.stats.streak)
			var c: Dictionary = p.classes.get_or_add(id, {"kills": 0, "deaths": 0})
			Tally._count(c, won)
			c.kills += h.kills
			c.deaths += h.deaths
			for k in 8:
				var a: Dictionary = maps[absi(randi() % 5 + randi() % (maps.size() - 5))]
				var e: Dictionary = p.maps.get_or_add(Ratings.key(a.path), {})
				e.title = a.title
				Tally._count(e, k < (5 if won else 2))
			for k in 4: Tally._count(p.cards.get_or_add(cards[randi() % 24], {}), won)
			for o in who:
				if o == n: continue
				var v: Dictionary = p.foes.get_or_add(o, {"kills": 0, "deaths": 0})
				v.kills += randi_range(1, 4) + int(won)
				v.deaths += randi_range(1, 4)
	d["New"] = Records.fresh()
	Records.save_all(d)
