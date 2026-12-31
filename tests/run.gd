extends SceneTree
## godot --headless --path . -s tests/run.gd
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", what)

func players(n: int, teams := false) -> Array:
	var ids := Content.classes().keys()
	var out := []
	for i in n: out.append({"name": "P%d" % i, "class_id": ids[i], "team": i / 2 if teams else i, "handicap": 100})
	return out

func flat(opts := {}, n := 2) -> Sim:
	# One wide floor, no pick, straight into the fight.
	var a := {"title": "t", "bounds": Rect2(-1300, -750, 2600, 1500), "powerups": [],
		"blocks": [{"rect": Rect2(-1000, 0, 2000, 100), "one_way": false}, {"rect": Rect2(-200, -200, 400, 28), "one_way": true},
			{"rect": Rect2(900, -600, 100, 600), "one_way": false}],
		"spawns": [Vector2(-600, 0), Vector2(-300, 0), Vector2(0, 0), Vector2(300, 0)]}
	var o := {"opening_pick": false, "arenas": [a], "powerups": "off"}
	o.merge(opts, true)
	var ps := players(n, o.get("mode", "ffa") == "2v2")
	for p in ps: p.class_id = opts.get("class_id", "pincushion")
	var s := Sim.new(Content.match_config(ps, o))
	while s.phase != Sim.Phase.FIGHT: s.step(idle(n))
	return s

func idle(n: int) -> Array:
	var out := []
	for i in n: out.append(SimInput.new())
	return out

func run(s: Sim, ticks: int, who := 0, i: SimInput = null) -> Array:
	var ev := []
	for t in ticks:
		var fr := idle(s.fighters.size())
		if i != null: fr[who] = i
		s.step(fr)
		ev.append_array(s.events.duplicate(true))
	return ev

func give(s: Sim, who: int, card: String) -> void:
	s.fighters[who].cards.append(card)
	s._recompute(s.fighters[who])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty() or a[0] == "unit": unit()
	if a.is_empty(): test_matches(0, 12)
	elif a[0] == "matches": test_matches(int(a[1]), int(a[2]))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)

func unit() -> void:
	test_movement()
	test_walls()
	test_edge_save()
	test_range()
	test_combat()
	test_synergy()
	test_gadgets()
	test_pick()
	test_records()
	test_content()

func test_movement() -> void:
	for size_class in ["pincushion", "duffel", "mitten"]:
		var s := flat({"class_id": size_class})
		var f := s.fighters[0]
		run(s, 10)
		ok(f.grounded, "stands on floor")
		var x := f.pos.x
		run(s, 30, 0, SimInput.make(Vector2.RIGHT, Vector2.RIGHT, 0))
		ok(f.pos.x > x + 180 and f.pos.x < x + 400, size_class + " walks smoothly, moved %f" % (f.pos.x - x))
	var heights := []
	for hold in [2, 30]:
		var s := flat()
		var f := s.fighters[0]
		f.pos = Vector2(-600, -36)
		run(s, 2)
		var top := 0.0
		for t in 60:
			run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP if t < hold else 0))
			top = minf(top, f.pos.y)
		heights.append(-top - 36)
	ok(heights[0] < heights[1] * 0.6, "short press jumps lower %s" % [heights])
	print("jump heights short/full: ", heights)
	var s := flat()
	var f := s.fighters[0]
	f.pos = Vector2(-600, -36)
	run(s, 2)
	var jumps := 0
	for t in 4:   # a fifth press would land inside the jump buffer and start again from the floor
		for e in run(s, 5, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP)) + run(s, 3):
			if e.type in ["jump", "air_jump"]: jumps += 1
	ok(jumps == 2, "double jump gives exactly 2, got %d" % jumps)
	f.pos = Vector2(0, -400); f.vel = Vector2.ZERO
	run(s, 60)
	ok(absf(f.pos.y + 236) < 1.0, "lands on ledge")
	run(s, 1, 0, SimInput.make(Vector2.DOWN, Vector2.RIGHT, SimInput.JUMP))
	run(s, 60)
	ok(absf(f.pos.y + 36) < 1.0, "drops through ledge")
	f.shield = 40.0
	f.pos = Vector2(-1500, 1000)
	run(s, 1)
	ok(not f.alive and s.phase == Sim.Phase.ROUND_END and s.fighters[1].wins == 1, "falling off kills, even with a shield")
	for recent in [true, false]:
		s = flat({}, 3)
		s._hurt(s.fighters[0], 5.0, 1, "shot")
		if not recent: run(s, Tuning.CREDIT + 1)
		s.fighters[0].pos = Vector2(-1500, 1000)
		run(s, 1)
		ok(s.fighters[1].kills == (1 if recent else 0), "fall credit goes to a recent attacker only")


	# Jumps keep their height but come down quickly.
	s = flat(); f = s.fighters[0]
	f.pos = Vector2(-600, -36)
	run(s, 2)
	var air := 0
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP))
	while not f.grounded and air < 100:
		run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP))
		air += 1
	print("full jump: %d ticks in the air" % air)
	ok(air < 42 and heights[1] > 200.0, "jump is high but not floaty, %d ticks" % air)

## Puts player 1 in the air, holding on to the side of a 600 px high block.
func on_wall(cls := "pincushion", y := -300.0) -> Sim:
	var s := flat({"class_id": cls})
	var f := s.fighters[0]
	f.pos = Vector2(899.9 - f.half.x, y)
	f.vel = Vector2(0, 500)
	run(s, 12, 0, SimInput.make(Vector2.RIGHT, Vector2.RIGHT, 0))
	return s

## Off the edge of every map, from the sides and down every gap: block brings you back unhurt, once.
func test_edge_save() -> void:
	var block := SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.BLOCK)
	var tried := 0
	var maps := Content.arena_data()
	for n in maps.size():
		var a: Dictionary = maps[n]
		if a.top_down: continue      # nowhere to fall
		var box: Rect2 = a.bounds
		var low := Sim.new(Content.match_config(players(2), {"opening_pick": false, "arena": n, "powerups": "off"})).edge_floor() - 60.0
		var from := [Vector2(box.position.x - 60, 0), Vector2(box.end.x + 60, 0), Vector2(box.position.x - 200, low), Vector2(box.end.x + 200, low)]
		for k in 9: from.append(Vector2(lerpf(box.position.x + 40, box.end.x - 40, k / 8.0), minf(low + 100, box.end.y + 20)))
		for at in from:
			var s := Sim.new(Content.match_config(players(2), {"opening_pick": false, "arena": n, "powerups": "off"}))
			while s.phase != Sim.Phase.FIGHT: s.step(idle(2))
			var f := s.fighters[0]
			f.pos = at
			f.vel = Vector2(0, 900)
			if s._blocks.any(func(b): return b.rect.intersects(f.rect())): continue
			if a.rounds.any(func(r): return f.pos.y + f.half.y > Ground.top_at(r, clampf(at.x, r.pos.x - r.span, r.pos.x + r.span)) and absf(at.x - r.pos.x) < r.radius): continue
			tried += 1
			s.step([block, SimInput.new()])
			var saved := false
			for t in Tuning.SAVE_TIME + 6:
				s.step([SimInput.new(), SimInput.new()])
				saved = saved or s.events.any(func(e): return e.type == "save")
				if f.back_t > 0: s._hurt(f, 30.0, 1, "shot")
			ok(saved and f.alive and f.hp == f.stats.max_hp and box.has_point(f.pos) and f.back_t == 0, "%s: block saves from %s, now at %s" % [a.title, at, f.pos])
			ok(f.grounded, "%s: saved from %s onto solid footing, at %s" % [a.title, at, f.pos])
	print("edge saves tried: ", tried)
	var s := flat()
	var f := s.fighters[0]
	f.block_cd = 100
	f.pos = Vector2(-1350, 700)
	run(s, 60, 0, block)
	ok(not f.alive, "no save while block recharges")
	s = flat(); f = s.fighters[0]
	run(s, 10, 0, block)
	ok(f.back_t == 0 and f.grounded, "an ordinary block stays put")

func test_walls() -> void:
	var right := SimInput.make(Vector2.RIGHT, Vector2.RIGHT, 0)
	var right_jump := SimInput.make(Vector2.RIGHT, Vector2.RIGHT, SimInput.JUMP)
	var s := on_wall()
	var f := s.fighters[0]
	var y := f.pos.y
	ok(f.wall == 1 and f.hanging, "grabs wall")
	run(s, 60, 0, right)
	ok(absf(f.pos.y - y) < 1.0, "hangs still on the wall for a second")
	run(s, 60, 0, right)
	ok(f.pos.y > y + 20 and f.vel.y <= Tuning.WALL_SLIDE + 0.1, "slips slowly once the grip runs out")

	s = on_wall(); f = s.fighters[0]; y = f.pos.y; f.jumps_left = 0
	var ev := run(s, 1, 0, right_jump)
	ok(ev.any(func(e): return e.type == "wall_jump") and f.jumps_left == mini(1, s.config.jumps - 1), "hop gives an air jump back")
	run(s, 18, 0, right_jump)
	ok(f.pos.y < y - 150 and f.pos.x > 860, "hop goes up the wall, moved %s" % (f.pos.y - y))

	s = on_wall(); f = s.fighters[0]
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP))
	ok(f.vel.x < -500 and f.vel.y < -900, "jumps away without holding on")
	s = on_wall(); f = s.fighters[0]
	run(s, 6, 0, SimInput.make(Vector2.LEFT, Vector2.RIGHT, 0))
	ev = run(s, 1, 0, SimInput.make(Vector2.LEFT, Vector2.RIGHT, SimInput.JUMP))
	ok(ev.any(func(e): return e.type == "wall_jump"), "can jump just after pushing off")
	s = on_wall(); f = s.fighters[0]; y = f.pos.y
	run(s, 15, 0, SimInput.make(Vector2(1, 1), Vector2.RIGHT, 0))
	ok(f.pos.y > y + 60, "holding down lets go")

	# Hang near the top, then one hop has to clear the edge and land on top, for every class.
	for cls in Content.classes().keys():
		s = on_wall(cls, -560.0); f = s.fighters[0]
		s.arena().blocks[2].rect = Rect2(900, -600, 400, 600)
		run(s, 30, 0, right)
		run(s, 20, 0, right_jump)
		run(s, 6, 0, right)
		run(s, 30)
		ok(f.grounded and f.pos.x > 900 and f.pos.y < -600, cls + " hops over the edge, at %s" % f.pos)
		# From the floor up the whole wall: jump, hop, hop, with no other tricks.
		s = flat({"class_id": cls}); f = s.fighters[0]
		f.pos = Vector2(860, -f.half.y); f.vel = Vector2.ZERO
		run(s, 3)
		var over := false
		for n in 6:
			run(s, 20, 0, right_jump); run(s, 3, 0, right)
			if f.pos.y < -600 - f.half.y + 1.0 and f.pos.x > 890:
				over = true
				break
		ok(over, cls + " climbs a 600 px wall")

## How far a shot lobbed at 45 degrees lands from the shooter.
func flown(cards: Array) -> float:
	var s := flat({"class_id": "duffel"})
	for c in cards: give(s, 0, c)
	var f := s.fighters[0]
	f.pos = Vector2(-900, -f.half.y)
	s.fighters[1].pos = Vector2(-960, -500)
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2(1, -1).normalized(), SimInput.SHOOT))
	for t in 300:
		for e in run(s, 1):
			if e.type == "shot_wall": return e.pos.x + 900.0
	return INF

func test_range() -> void:
	var near := flown([])
	var far := flown(["long_thread"])
	print("shot range: %d, with Long Thread %d" % [near, far])
	ok(near > 1200 and near < 1700, "starting range is short, got %f" % near)
	ok(far > near + 250 and far < INF, "Long Thread extends it, got %f" % far)

func duel(s: Sim) -> void:
	for i in s.fighters.size():
		s.fighters[i].pos = Vector2(-800 + i * 200, -36)
		s.fighters[i].vel = Vector2.ZERO

func test_combat() -> void:
	var fire := SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.SHOOT)
	var s := flat()
	duel(s)
	var hp := s.fighters[1].hp
	run(s, 1, 0, fire); run(s, 20)
	ok(is_equal_approx(hp - s.fighters[1].hp, s.fighters[0].stats.damage), "shot deals its damage")
	s = flat(); duel(s)
	s.fighters[1].pos.x = s.fighters[0].pos.x + 40
	run(s, 1, 0, fire); run(s, 5)
	ok(s.fighters[1].hp < s.fighters[1].stats.max_hp, "point-blank shot hits")
	s = flat(); duel(s)
	run(s, 1, 0, fire)
	run(s, 1, 1, SimInput.make(Vector2.ZERO, Vector2.LEFT, SimInput.BLOCK))
	run(s, 30)
	ok(s.fighters[1].hp == s.fighters[1].stats.max_hp and s.fighters[0].hp < s.fighters[0].stats.max_hp, "block reflects")
	s = flat({}, 4); duel(s)
	give(s, 0, "static_cling")
	var ev := run(s, 1, 0, fire) + run(s, 20)
	ok(ev.filter(func(e): return e.type == "chain").size() == 2, "chain hits two more rivals")
	ok(s.fighters[2].hp < s.fighters[2].stats.max_hp and s.fighters[3].hp < s.fighters[3].stats.max_hp, "chain hurts them")
	s = flat({"mode": "2v2"}, 4); duel(s)
	ev = run(s, 1, 0, fire) + run(s, 20)
	ok(s.fighters[1].hp == s.fighters[1].stats.max_hp, "no friendly fire")
	give(s, 3, "big_quilt")
	s.fighters[3].block_t = 60
	ok(s._cover(s.fighters[2]) == s.fighters[3], "quilt covers ally")
	s = flat(); s.fighters[0].vel = Vector2.ZERO
	run(s, 61 * 60)
	ok(s.fighters[0].hp < s.fighters[0].stats.max_hp or s.round_no > 1, "fray starts")
	run(s, 40 * 60)
	ok(s.round_no > 1 or s.phase != Sim.Phase.FIGHT, "fray ends idle rounds")

## Two fighters 200 px apart, the first with these patches. Returns the sim.
func armed(cards: Array, n := 2) -> Sim:
	var s := flat({"class_id": "pincushion"}, n)
	for c in cards: give(s, 0, c)
	duel(s)
	s.fighters[0].ammo = int(s.fighters[0].stats.ammo)
	return s

func test_synergy() -> void:
	var fire := SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.SHOOT)
	var s := armed(["hot_iron", "static_cling"], 3)
	run(s, 1, 0, fire); run(s, 20)
	ok(s.fighters[1].burn_t > 0 and s.fighters[2].burn_t > 0, "chains carry scorch")
	s = armed(["sticky_tape", "live_wire"])
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.BLOCK))
	ok(s.fighters[1].slow_t > 0, "zaps carry slow")
	s = armed(["hot_iron", "dry_lint"])
	var t := s.fighters[1]
	t.burn_t = 60
	var hp := t.hp
	s._hurt(t, 10.0, 0, "shot")
	ok(is_equal_approx(hp - t.hp, 14.0), "Dry Lint adds 40% to scorched rivals")
	s = armed(["hot_iron", "tinderbox"], 3)
	s._afflict(s.fighters[1], 7.0, 0.0, 0)
	hp = s.fighters[2].hp
	s._hurt(s.fighters[1], 999.0, 0, "shot")
	ok(s.fighters[2].hp < hp and s.fighters[2].burn_t > 0, "Tinderbox spreads the fire")
	s = armed(["last_button"])
	for k in 3:
		run(s, 1, 0, fire)
		s.fighters[0].fire_t = 0
	ok(s.shots.size() > 0 and is_equal_approx(s.shots[-1].damage, s.fighters[0].stats.damage * 2.0), "Last Button doubles the last shot")
	s = armed(["press_stud"])
	s.fighters[0].ammo = 0; s.fighters[0].reload_t = 50
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.BLOCK))
	ok(s.fighters[0].ammo == int(s.fighters[0].stats.ammo) and s.fighters[0].charged, "Press Stud reloads and charges")
	s = armed(["overstuffed"])
	s._heal(s.fighters[0], 30.0)
	ok(is_equal_approx(s.fighters[0].shield, 30.0), "healing past full becomes shield")
	s = armed(["rubber_button", "trick_shot"])
	s.fighters[0].pos = Vector2(-700, -36)
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.DOWN, SimInput.SHOOT))
	var first: float = s.shots[0].damage if s.shots.size() else 0.0
	var plain: float = s.fighters[0].stats.damage
	if is_equal_approx(first, plain): run(s, 3)
	ok(s.shots.size() > 0 and is_equal_approx(s.shots[0].damage, plain * 1.6), "bounces add damage")
	s = armed(["spring_loaded"])
	var f := s.fighters[0]
	f.ammo = 0; f.pos.y = -400; f.jumps_left = 1; f.vel = Vector2.ZERO
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP))
	ok(f.ammo == 1, "air jump gives a shot back")
	# Dealing
	s = armed(["hot_iron"], 3)
	f = s.fighters[0]
	var hits := 0
	var fed := true
	for k in 200:
		var hand := s._deal(f)
		if hand.any(func(c): return s.links(c, f).size() > 0): hits += 1
		if hand.any(func(c): return c in ["trick_shot", "pinned_down"]): fed = false
	ok(hits == 200, "every hand has something that fits, %d of 200" % hits)
	ok(fed, "payoffs with nothing to work with are not dealt")
	ok(s.links("dry_lint", f) == ["hot_iron"], "links name the partner")
	var given := {}
	for o in Content.classes().values() + Content.patches().values():
		for g in o.get("gives", []): given[g] = true
	for id in Content.patches():
		for w in Content.patches()[id].get("wants", []): ok(given.has(w), "%s wants %s, which something gives" % [id, w])

func test_gadgets() -> void:
	var s := flat()
	var a: Dictionary = s.arena()
	a.springs = [{"pos": Vector2(-600, 0), "launch": Vector2(0, -2000)}]
	a.portals = [{"pos": Vector2(300, -60), "link": "a", "to": 1}, {"pos": Vector2(600, -400), "link": "a", "to": 0}]
	var f := s.fighters[0]
	f.pos = Vector2(-600, -36); f.vel = Vector2.ZERO
	var top := 0.0
	for t in 40:
		run(s, 1)
		top = minf(top, f.pos.y)
	ok(top < -500 and top > -650 and f.jumps_left == s.config.jumps - 1, "spring throws high and leaves an air jump, top %f" % top)
	s.fighters[1].pos = Vector2(-900, -36)
	f.pos = Vector2(150, -36); f.vel = Vector2.ZERO
	var trips := 0
	for t in 60:
		for e in run(s, 1, 0, SimInput.make(Vector2.RIGHT if trips == 0 else Vector2.ZERO, Vector2.RIGHT, 0)):
			if e.type == "teleport": trips += 1
	ok(trips == 1 and f.pos.x > 500, "teleports once without bouncing back, %d trips" % trips)
	f.pos = Vector2(150, -56); f.vel = Vector2.ZERO; f.ammo = 3; f.fire_t = 0
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.SHOOT))
	run(s, 9)
	ok(s.shots.size() == 1 and s.shots[0].pos.y < -300, "shots go through teleporters")

func test_pick() -> void:
	var s := Sim.new(Content.match_config(players(4, true), {"mode": "2v2"}))
	ok(s.phase == Sim.Phase.PICK, "opening pick")
	run(s, 25)
	var f := s.fighters[0]
	var card: String = f.hand[1]
	run(s, 1, 0, SimInput.make(Vector2.DOWN, Vector2.RIGHT, 0)); run(s, 1)
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP)); run(s, 1)
	ok(f.stage == 2, "asks who gets it")
	run(s, 1, 0, SimInput.make(Vector2.RIGHT, Vector2.RIGHT, 0)); run(s, 1)
	run(s, 1, 0, SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP))
	ok(s.fighters[1].cards == [card] and f.cards.is_empty(), "teammate received it")
	run(s, 3000)
	ok(s.phase == Sim.Phase.PICK, "nothing is chosen for a slow picker")

func test_records() -> void:
	var d := {}
	# The worked example in Glickman's paper on Glicko: 1500 with RD 200 beats 1400, loses to 1550 and 1700.
	var g := Records.glicko(1500.0, 200.0, [[1400.0, 30.0, 1.0], [1550.0, 100.0, 0.0], [1700.0, 300.0, 0.0]])
	ok(absf(1500.0 + g[0] - 1464.1) < 0.2 and absf(g[1] - 151.4) < 0.1, "Glicko matches the paper: %.1f, RD %.1f" % [1500.0 + g[0], g[1]])
	var now := 1.8e9
	var duel := [{"name": "A", "team": 0, "place": 1}, {"name": "B", "team": 1, "place": 2}]
	var c := Records.apply(d, duel, false, now)
	ok(roundi(c.A) == 162 and is_equal_approx(c.A, -c.B) and d.A.rd < 300.0, "two new players: 162 each way, got %.1f" % c.A)
	ok(d.A.vs.B.w == 1 and d.B.vs.A.l == 1, "head to head")
	# Settled players of the same strength move about 8 a game, less for beating someone weaker, more for beating someone stronger.
	var settled := func(a: float, b: float, first := 1) -> float:
		var p := {"A": Records.fresh(), "B": Records.fresh()}
		p.A.merge({"elo": a, "rd": 55.0, "played": now}, true)
		p.B.merge({"elo": b, "rd": 55.0, "played": now}, true)
		return Records.apply(p, [{"name": "A", "team": 0, "place": first}, {"name": "B", "team": 1, "place": 3 - first}], false, now).A
	print("settled: even %+.1f, 200 weaker %+.1f, 200 stronger %+.1f, loss %+.1f" % [settled.call(1500.0, 1500.0), settled.call(1500.0, 1300.0), settled.call(1500.0, 1700.0), settled.call(1500.0, 1500.0, 2)])
	ok(settled.call(1500.0, 1500.0) > 7.0 and settled.call(1500.0, 1500.0) < 10.0, "settled players move a little")
	ok(settled.call(1500.0, 1300.0) < settled.call(1500.0, 1500.0) and settled.call(1500.0, 1700.0) > settled.call(1500.0, 1500.0), "by who they beat")
	var away := Records.fresh()
	away.merge({"rd": 50.0, "played": now}, true)
	ok(is_equal_approx(Records.rd_now(away, now), 50.0) and absf(Records.rd_now(away, now + 365.0 * 86400.0) - 350.0) < 1.0, "a year away and the rating is unsure again")
	Records.apply(d, duel, false, now)
	var four := []
	for i in 4: four.append({"name": "N%d" % i, "team": i, "place": i + 1})
	c = Records.apply({}, four, false, now)
	ok(absf(c.N0 + c.N1 + c.N2 + c.N3) < 0.01 and c.N0 > c.N1 and c.N1 > 0.0, "4p elo sums to 0")
	for i in 4: four[i].team = i / 2; four[i].place = i / 2 + 1
	c = Records.apply(d, four, true, now)
	ok(is_equal_approx(c.N0, c.N1) and is_equal_approx(c.N0, -c.N2) and not d.N0.vs.has("N1"), "2v2 shares elo")
	Records.save_all(d, "user://test_records.json")
	ok(Records.load_all("user://test_records.json").A.wins == 2, "records reload")
	DirAccess.remove_absolute("user://test_records.json")

	# A profile from before deviations: kept if it has played, moved to the new start if not.
	var old := FileAccess.open("user://test_records.json", FileAccess.WRITE)
	old.store_string(JSON.stringify({"P": {"elo": 1080.0, "matches": 3, "wins": 3, "losses": 0, "vs": {}}, "Q": {"elo": 1000.0, "matches": 0, "wins": 0, "losses": 0, "vs": {}}}))
	old.close()
	d = Records.load_all("user://test_records.json")
	ok(d.P.elo == 1080.0 and d.P.wins == 3 and d.P.rd == 350.0 and d.Q.elo == 1200.0, "old profiles carry over")
	DirAccess.remove_absolute("user://test_records.json")
	test_fair_deal()

## Ranked deals everyone the same odds: whatever their class, build, rating or score, their offers are as strong on average.
func test_fair_deal() -> void:
	var worth := func(fair: bool, behind: int) -> Array:
		var s := flat({"fair": fair, "skill_handicap": "score"})
		s.fighters[0].cards.assign(["popper"])
		s.fighters[0].class_id = "duffel"
		s.fighters[1].class_id = "mitten"
		s.fighters[1 - behind].wins = 4
		var out := [0.0, 0.0]
		for i in 4000:
			for f in s.fighters:
				var hand := s._deal(f)
				for id in hand: out[f.id] += s.config.strength.get(id, 0.0) / hand.size() / 4000.0
		return out
	var a: Array = worth.call(true, 0)
	var b: Array = worth.call(true, 1)
	var c: Array = worth.call(false, 0)
	print("average strength offered: ranked %s and %s, casual with the score handicap %s" % [a, b, c])
	ok(absf(a[0] - a[1]) < 0.04 and absf(b[0] - b[1]) < 0.04, "ranked offers are equally strong for both")
	ok(c[0] - c[1] > 0.1, "casual ones can still help whoever is behind")

func test_content() -> void:
	var types := {}
	for id in Content.patches():
		var c: Dictionary = Content.patches()[id]
		types[c.type] = true
		for k in c.get("add", {}).keys() + c.get("mul", {}).keys(): ok(Tuning.BASE.has(k), "%s stat %s exists" % [id, k])
	for a in Content.arena_data():
		ok(a.spawns.size() >= 4, a.title + " has 4 spawns")
		for sp in a.spawns:
			ok(Ground.holds(a, sp), "%s spawn %s on a block" % [a.title, sp])
	print("%d patches, %d arenas" % [Content.patches().size(), Content.arena_data().size()])

func play(cfg: Dictionary, log_frames := []) -> Sim:
	var s := Sim.new(cfg)
	var bots := []
	for i in s.fighters.size(): bots.append(Bot.new(i, 0.6, cfg.seed))
	while s.phase != Sim.Phase.MATCH_END and s.tick < 60 * 60 * 30:
		var fr := bots.map(func(b): return SimInput.from_array(b.frame(s).to_array()))
		log_frames.append(fr)
		s.step(fr)
	return s

func test_matches(from: int, to: int) -> void:
	var t0 := Time.get_ticks_msec()
	var ticks := 0
	var wins := {}
	for n in range(from, to):
		var teams := n % 3 == 2
		var cfg := Content.match_config(players(4 if teams else 2 + n % 3, teams),
			{"seed": 100 + n, "mode": "2v2" if teams else "ffa", "rounds_to_win": 3, "powerups": "lots", "arena": -1})
		cfg.players.shuffle()
		if teams:
			for i in 4: cfg.players[i].team = i / 2
		var log := []
		var s := play(cfg, log)
		ticks += s.tick
		ok(s.phase == Sim.Phase.MATCH_END, "match %d finishes" % n)
		for f in s.fighters:
			ok(f.pos.is_finite() and is_finite(f.hp), "state is finite")
			if f.team == s.match_winner: wins[f.class_id] = wins.get(f.class_id, 0) + 1
		print("match %d: %d fighters, %d rounds, %ds" % [n, s.fighters.size(), s.round_no, s.tick / 60])
		if n < 3:
			# Replay from inputs, restoring a snapshot into a brand new sim half way.
			var r := Sim.new(cfg)
			for i in log.size():
				r.step(log[i])
				if i == log.size() / 2:
					var data := var_to_bytes(r.snapshot())
					r = Sim.new(cfg)
					r.load_snapshot(bytes_to_var(data))
			ok(r.checksum() == s.checksum(), "replay with mid-match restore matches %d" % n)
	print("class wins ", wins, "  speed: %.3f ms per tick" % [(Time.get_ticks_msec() - t0) / float(ticks)])
