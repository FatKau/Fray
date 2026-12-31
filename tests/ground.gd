extends SceneTree
## Maps with moving parts: riding, ropes, spikes, closing hedges, rolling logs, wet ground, cannon, razors, the view from above.
## godot --headless --path . -s tests/ground.gd
var fails := 0
var maps := {}

func ok(c: bool, what: String) -> void:
	if c: return
	fails += 1
	printerr("FAIL: ", what)

func still() -> SimInput: return SimInput.make(Vector2.ZERO, Vector2.UP, 0)
func press(x: float, y := 0.0, btn := 0) -> SimInput: return SimInput.make(Vector2(x, y), Vector2.UP, btn)

## A duel on the named map, at the start of the fight. The second player is parked out of the way.
func world(title: String) -> Sim:
	var ps := range(2).map(func(i): return {"name": str(i), "class_id": "duffel", "team": i})
	var s := Sim.new(Content.match_config(ps, {"arenas": [maps[title]], "arena": 0, "opening_pick": false, "powerups": "off", "seed": 5}))
	while s.phase != Sim.Phase.FIGHT: s.step([still(), still()])
	return s

func put(s: Sim, x: float, feet: float) -> SimFighter:
	var f := s.fighters[0]
	f.pos = Vector2(x, feet - f.half.y)
	f.vel = Vector2.ZERO
	return f

func run(s: Sim, ticks: int, i: SimInput = null) -> void:
	for t in ticks:
		s.fighters[1].hp = s.fighters[1].stats.max_hp
		s.phase_t = mini(s.phase_t, 600)
		s.step([i if i != null else still(), still()])

func _init() -> void:
	for d in Content.arena_data() + Content.graveyard(): maps[d.title] = d
	var playing: Array = Content.arena_data().map(func(d): return d.title)
	ok("Phase Grid" in playing and "Log Roll" in playing and not "Conveyor Works" in playing and not "Denim Yard" in playing, "only the kept maps are played: %s" % [playing])
	ok(Content.graveyard().size() == 23, "the others are in the graveyard")
	swings()
	lift()
	log_()
	wet()
	drift()
	ship()
	hedges()
	above()
	belts()
	razors()
	safe()
	sea()
	office()
	same_again()
	print("ground: %d failed" % fails)
	quit(1 if fails else 0)

func swings() -> void:
	var s := world("Sky Swings")
	var f := s.fighters[0]
	var i: int = range(s.cuts.size()).filter(func(n): return absf(s._fixed[n].rect.position.y - f.pos.y - f.half.y) < 3.0 and s._fixed[n].rect.grow(5.0).has_point(f.pos + Vector2(0, f.half.y)))[0]
	var off: float = f.pos.x - s._fixed[i].rect.position.x
	var from := f.pos.x
	run(s, 70)
	ok(f.grounded and absf(f.pos.x - s._fixed[i].rect.position.x - off) < 5.0 and absf(f.pos.x - from) > 30.0, "a swing carries its rider: %s, %s to %s" % [off, f.pos, s._fixed[i].rect])
	s._wear(i, Tuning.ROPE_HP - 1.0)
	ok(s.cuts[i] == 0, "ropes hold until worn through")
	s._wear(i, 2.0)
	var y := f.pos.y
	run(s, 40)
	ok(s.cuts[i] > 0 and f.pos.y > y + 60.0, "then it drops, with its rider")

func lift() -> void:
	var s := world("Pendulum Works")
	var f := put(s, 420, 30.0)
	f.pos.y = s._fixed.filter(func(b): return b.has("mover"))[0].rect.position.y - f.half.y
	f.hazard_t = 9999
	run(s, 100)
	ok(f.grounded and absf(f.pos.y + f.half.y - s._fixed.filter(func(b): return b.has("mover"))[0].rect.position.y) < 6.0, "a lift carries its rider down")
	for squat in [false, true]:
		s = world("Pendulum Works")
		f = put(s, 420, 500.0)
		run(s, 240, press(0.0, 1.0) if squat else null)
		ok((f.hp == f.stats.max_hp) == squat, "spikes reach people standing under them, not squatting: %s %s" % [squat, f.hp])
	s = world("Pendulum Works")
	f = s.fighters[0]
	f.pos = Ground.ball_at(s.arena().pendulums[0], s.ground_t + 20)
	run(s, 22)
	ok(f.hp < f.stats.max_hp, "the pendulum hits")

func log_() -> void:
	var s := world("Log Roll")
	var f := put(s, 0, -400.0)
	run(s, 60)
	ok(f.grounded and f.pos.x > 40.0, "the log carries you right, to %s" % f.pos)
	var x := f.pos.x
	run(s, 60, press(-1.0))
	ok(f.pos.x < x, "running beats it")
	s = world("Log Roll")
	var fell := false
	for t in 900:
		run(s, 1)
		fell = fell or s.events.any(func(e): return e.type == "fall")
	ok(fell, "standing still ends in the water")

func wet() -> void:
	var slid := []
	for title in ["Storm Clouds", "Pendulum Works"]:
		var s := world(title)
		var f := put(s, -300, 480.0 if title == "Storm Clouds" else 500.0)
		f.hazard_t = 9999
		run(s, 10)
		f.vel.x = 480.0
		var x := f.pos.x
		run(s, 60)
		slid.append(f.pos.x - x)
	ok(slid[0] > slid[1] * 3.0, "rain makes you slide: %s" % [slid])

func drift() -> void:
	var s := world("Asteroid Belt")
	var f := s.fighters[0]
	var x := f.pos.x
	run(s, 60)
	ok(f.grounded and f.pos.x < x - 80.0, "asteroids carry you left")

func ship() -> void:
	var s := world("Broken Ship")
	var f := put(s, -1400, Ground.top_at(s._rounds[0], -1400))
	var on := func() -> bool: return f.grounded and f.round_ == 0 and absf(f.pos.y + f.half.y - Ground.top_at(s._rounds[0], f.pos.x)) < 1.5
	f.hazard_t = 9999
	run(s, 30)
	ok(on.call(), "the bow can be stood on")
	run(s, 40, press(1.0))
	ok(on.call() and f.pos.x > -1250.0, "and walked down")
	run(s, 40, press(-1.0))
	ok(on.call() and f.pos.x < -1250.0, "and up")
	var lost := 0
	var low := -INF
	var high := INF
	var floating := 0
	for t in 700:
		f.hazard_t = 9999
		run(s, 1)
		if not on.call(): lost += 1
		low = maxf(low, f.pos.y)
		high = minf(high, f.pos.y)
		if absf(s.cannon_at(1).y - Ground.top_at(s._rounds[0], s.cannon_at(1).x)) > 1.0 or absf(s.cannon_at(0).y - s._fixed[0].rect.position.y) > 1.0: floating += 1
	ok(lost == 0 and low - high > 280.0, "it sinks and comes up with whoever is on it: off it for %d ticks, over %.0f px" % [lost, low - high])
	ok(floating == 0, "both cannons stay on deck: off it for %d ticks" % floating)
	var sea := 510.0
	ok(s.arena().blocks[0].rect.end.y > sea + 100.0 and s.arena().blocks.filter(func(b): return b.get("hull", false)).all(func(b): return b.rect.end.y > sea + 100.0), "both halves are in the water even at their highest")
	s = world("Broken Ship")
	f = put(s, 0, s._fixed[0].rect.position.y)
	var fired := [0, 0]
	var landed := 0
	var hurt := false
	for t in 1500:
		f.hp = f.stats.max_hp
		s.phase_t = t % 600
		s.fighters[1].hp = s.fighters[1].stats.max_hp
		s.step([still(), still()])
		for e in s.events:
			if e.type == "cannon": fired[0 if e.pos.x > -800.0 else 1] += 1
			if e.type == "explode": landed += 1
			hurt = hurt or e.type == "map_hit"
	ok(fired.min() >= 4 and hurt, "both cannons fire, and hit people who stand still: %s" % [fired])
	ok(landed + s.balls.size() == fired[0] + fired[1], "one ball comes down for each shot: %s, %d" % [fired, landed])
	ok(f.alive and f.grounded, "the stern goes down and up with whoever is on it")

## In every closing gap, on both mazes: scratched at worst, and free again afterwards.
func hedges() -> void:
	for title in ["Hedge Maze", "Hedge Maze From Above"]:
		var m: Dictionary = maps[title]
		var movers: Array = m.blocks.filter(func(b): return b.has("move"))
		for n in range(0, movers.size(), 2):
			var s := world(title)
			var a: Rect2 = movers[n].rect
			var b: Rect2 = movers[n + 1].rect
			a.position += movers[n].move.travel
			b.position += movers[n + 1].move.travel
			var f := s.fighters[0]
			f.pos = a.merge(b).get_center()
			var snagged := false
			var worst := 0.0
			for t in int((21.0 - movers[n].move.delay) * 60.0):
				# Held in the gap for the first closing, then left alone until it has opened.
				run(s, 1)
				if t < 800 and s.top_down(): f.pos = f.pos.lerp(a.merge(b).get_center(), 0.2)
				snagged = snagged or f.snag_t > 0
				worst = maxf(worst, f.stats.max_hp - f.hp)
			ok(f.alive and worst < f.stats.max_hp * 0.5, "%s gap %d: nobody is killed, lost %.0f" % [title, n / 2, worst])
			ok(f.snag_t == 0, "%s gap %d: free again" % [title, n / 2])
			ok(not s._fixed.any(func(o): return not o.one_way and o.rect.grow(-4.0).intersects(f.rect())), "%s gap %d: not left inside a hedge, at %s" % [title, n / 2, f.pos])
			if title.ends_with("Above"): ok(snagged, "gap %d: caught when it shuts" % (n / 2))

func above() -> void:
	var s := world("Hedge Maze From Above")
	var f := s.fighters[0]
	var at := f.pos
	run(s, 30)
	ok(f.pos == at, "nothing falls")
	run(s, 15, press(0.0, -1.0))
	ok(f.pos.y < at.y - 40.0 and absf(f.pos.x - at.x) < 1.0, "walks up")
	at = f.pos
	run(s, 10, press(1.0, 0.0, SimInput.JUMP))
	ok(f.pos.x - at.x > 110.0, "jump lunges, %.0f" % (f.pos.x - at.x))
	run(s, 200, press(1.0))
	ok(not s._blocks.any(func(b): return b.rect.grow(-1.0).intersects(f.rect())), "hedges stop people")
	s.step([SimInput.make(Vector2.ZERO, Vector2.LEFT, SimInput.SHOOT), still()])
	run(s, 6)
	ok(s.shots.all(func(o): return absf(o.vel.y) < 1.0), "shots fly straight")

func belts() -> void:
	var s := world("Spike Line")
	var f := put(s, 300, 480.0)
	var x := f.pos.x
	run(s, 60)
	ok(f.pos.x < x - 100.0, "the long belt runs left")
	var p := SimPickup.new()
	p.pos = Vector2(300, -700)
	p.life = 9999
	s.pickups.append(p)
	f.pos = Vector2(-800, 0)
	run(s, 150)
	ok(absf(p.pos.y - 450.0) < 2.0 or absf(p.pos.y - 195.0) < 2.0, "power-ups drop on to a belt, at %s" % p.pos)
	x = p.pos.x
	run(s, 20)
	ok(absf(p.pos.x - x) > 30.0, "and ride along")
	for side in ["top", "left"]:
		s = world("Spike Line")
		var i: int = range(s.arena().blocks.size()).filter(func(n): return s.arena().blocks[n].get("spike_side", "") == side)[0]
		var r: Rect2 = s._fixed.filter(func(b): return b.get("mover", -1) == i)[0].rect
		f = put(s, r.get_center().x if side == "top" else r.position.x - 50.0, r.position.y - 40.0 if side == "top" else 480.0)
		run(s, 30, null if side == "top" else press(1.0))
		ok(not f.alive, "spikes on the %s kill in one hit" % side)
		s = world("Spike Line")
		r = s._fixed.filter(func(b): return b.get("mover", -1) == i)[0].rect
		f = put(s, r.get_center().x + 60.0 if side == "top" else r.position.x - 50.0, r.position.y - 40.0 if side == "top" else 480.0)
		f.hp = 500.0
		var from := f.pos
		var high := f.pos.y
		for t in 40:
			run(s, 1, null if side == "top" or t > 10 else press(1.0))
			high = minf(high, f.pos.y)
		ok(f.alive and high < from.y - 120.0 and absf(f.pos.x - from.x) > 300.0, "and throw anyone tougher: %.0f across, %.0f up" % [f.pos.x - from.x, from.y - high])

func razors() -> void:
	var s := world("Razor Dune")
	var f := put(s, 0, -420.0)
	run(s, 60)
	ok(f.hp == f.stats.max_hp and f.grounded, "there is room to stand on the top")
	run(s, 30, press(0.0, 0.0, SimInput.JUMP))
	ok(f.hp < f.stats.max_hp and f.alive, "but not to jump")
	put(s, -300, -227.0)
	for t in 80:
		f.hazard_t = 60
		run(s, 1, press(1.0))
	ok(f.grounded and f.pos.x > 200.0, "walks over the top, to %s" % f.pos)

## Nobody is protected as a round starts.
func safe() -> void:
	for title in maps:
		var s := world(title)
		s._hurt(s.fighters[0], 5.0, 1, "shot")
		ok(s.fighters[0].hp < s.fighters[0].stats.max_hp, title + ": can be shot from the first moment")
		var ps := range(4).map(func(i): return {"name": str(i), "class_id": "duffel", "team": i})
		s = Sim.new(Content.match_config(ps, {"arenas": [maps[title]], "arena": 0, "opening_pick": false, "powerups": "off"}))
		var early := []
		while s.phase != Sim.Phase.FIGHT or s.phase_t < 90:
			s.step(range(4).map(func(_i): return still()))
			for e in s.events: if e.type == "map_hit": early.append(e.pos)
		ok(early.is_empty(), "%s: nobody starts on something deadly: %s" % [title, early])

## Coral Reef: air only in the bubbles, which move about, and slow floaty jumps.
func sea() -> void:
	var s := world("Coral Reef")
	var f := s.fighters[0]
	ok(s.air().size() == 3, "three bubbles from the start")
	put(s, 0, 630.0)
	s.bubbles = [[4, 9999, 0]]
	run(s, 60)
	var lost: float = f.stats.max_hp - f.hp
	ok(lost > 2.0 and lost < 4.0, "health goes down slowly in the water: %.1f in a second" % lost)
	f.shield = 40.0
	run(s, 30)
	ok(f.shield == 40.0 and f.stats.max_hp - f.hp > lost, "a shield is no help")
	put(s, s.air()[0].pos.x, 10.0)
	var hp := f.hp
	run(s, 60)
	ok(f.grounded and f.hp == hp, "but not in a bubble")
	var top := f.pos.y
	var ticks := 0
	run(s, 1, press(0, 0, SimInput.JUMP))
	while f.vel.y < 0.0 and ticks < 200:
		run(s, 1, press(0, 0, SimInput.JUMP))
		ticks += 1
	ok(ticks > 35 and top - f.pos.y > 340.0, "a jump is slow and high: %d ticks, %.0f px" % [ticks, top - f.pos.y])
	run(s, 60)
	ok(f.vel.y <= Tuning.WATER_FALL, "and so is coming down")
	s = world("Coral Reef")
	var spots := {}
	var least := 9
	for t in 3600:
		run(s, 1)
		s.fighters[0].hp = s.fighters[0].stats.max_hp
		least = mini(least, s.air().size())
		for b in s.bubbles: if b[1] > 0: spots[b[0]] = true
		var at: Array = s.bubbles.filter(func(b): return b[1] > 0).map(func(b): return b[0])
		if at.size() == 2 and at[0] == at[1]: ok(false, "two bubbles in one place")
	ok(spots.size() > 8, "they come up all over: %d places" % spots.size())

## Office Hours: everything breaks, chairs roll, lamps come down.
func office() -> void:
	var s := world("Office Hours")
	run(s, 60)
	var many := s.crates.size()
	ok(many > 30 and s.crates.all(func(c): return c.hp > 0.0 and (c.hung or c.grounded)), "plenty of furniture, all of it standing: %d" % many)
	ok(s.crates.all(func(c): return c.hung or c.pos.distance_to(c.home) < 3.0), "and where it was put: %s" % [s.crates.filter(func(c): return not c.hung and c.pos.distance_to(c.home) >= 3.0).map(func(c): return c.kind)])
	var chair: SimCrate = s.crates.filter(func(c): return c.kind == "chair" and c.pos.x > 1000.0)[0]
	var desk: SimCrate = s.crates.filter(func(c): return c.kind == "desk" and c.pos.x > 800.0)[0]
	var pc: SimCrate = s.crates.filter(func(c): return c.kind == "computer" and c.pos.x > 800.0)[0]
	var x := chair.pos.x
	s._strike(chair, 35.0, Vector2.RIGHT)
	run(s, 60)
	ok(chair.pos.x > x + 15.0, "a shot sends a chair rolling, %.0f px" % (chair.pos.x - x))
	var y := pc.pos.y
	for i in 3: s._strike(desk, 35.0, Vector2.RIGHT)
	ok(s.events.any(func(e): return e.type == "smash" and e.kind == "desk"), "three shots break a desk")
	run(s, 40)
	ok(not desk in s.crates and pc.pos.y > y + 60.0, "it is gone, and what stood on it drops")
	var lamp: SimCrate = s.crates.filter(func(c): return c.kind == "lamp")[0]
	s._unhang(lamp)
	run(s, 90)
	ok(not lamp in s.crates, "a lamp shot down shatters")
	for c in s.crates.duplicate(): for i in 6: s._strike(c, 35.0, Vector2.RIGHT)
	run(s, 2)
	ok(s.crates.is_empty(), "nothing is unbreakable")

## A match put back to an earlier moment plays out the same.
func same_again() -> void:
	for title in maps:
		if maps[title].path.begins_with(Content.GRAVEYARD): continue
		var s := world(title)
		var bots := range(2).map(func(n): return Bot.new(n, 0.7, 3))
		for t in 120: s.step(bots.map(func(b): return b.frame(s)))
		var back: Variant = s.snapshot()
		var ends := []
		for go in 2:
			if go: s.load_snapshot(back)
			for t in 200: s.step([press(1.0 if t % 90 < 45 else -1.0, 0.0, SimInput.JUMP if t % 40 == 0 else 0), press(-0.5)])
			ends.append(var_to_str(s.snapshot()).hash())
		ok(ends[0] == ends[1], title + " replays the same")
