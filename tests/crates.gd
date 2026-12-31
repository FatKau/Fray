extends SceneTree
## Falling-object physics: pillars by walls, over edges, in mid-air and in each other's way, then every map's own loose
## blocks shot at random. Nothing may jump, sink into a wall, hang in the air or trap a fighter.
## godot --headless --path . -s tests/crates.gd            (hand-made cases)
## godot --headless --path . -s tests/crates.gd -- 0 8     (maps 0 to 7, shaken)
const FLOOR := {"rect": Rect2(-1600, 500, 3200, 160), "one_way": false, "fades": false}
var fails := 0
var seen := {}

func ok(c: bool, what: String) -> void:
	if c or seen.has(what): return
	seen[what] = true
	fails += 1
	printerr("FAIL: ", what)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() == 2:
		var maps := Content.arena_data() + Content.graveyard()
		for i in range(int(a[0]), mini(int(a[1]), maps.size())): shake(maps[i], i)
	else: cases()
	print("crates %s: %d failed" % [" ".join(a), fails])
	quit(1 if fails else 0)

func world(m: Dictionary) -> Sim:
	var players := []
	for i in 4: players.append({"name": str(i), "class_id": ["duffel", "pincushion", "mitten", "cosy"][i], "team": i})
	var s := Sim.new(Content.match_config(players, {"arenas": [m], "arena": 0, "opening_pick": false, "powerups": "off", "seed": 5}))
	for t in 400:
		if s.phase == Sim.Phase.FIGHT: break
		s.step(idle())
	return s

func idle() -> Array: return range(4).map(func(_i): return SimInput.new())

func room(blocks: Array, crates: Array) -> Sim:
	return world({"title": "case", "bounds": Rect2(-1600, -800, 3200, 1600), "blocks": [FLOOR] + blocks, "springs": [], "portals": [], "powerups": [],
		"spawns": [Vector2(-1500, 500), Vector2(-1400, 500), Vector2(1500, 500), Vector2(1400, 500)], "crates": crates, "path": "case"})

func solid(x: float, y: float, w: float, h: float) -> Dictionary: return {"rect": Rect2(x, y, w, h), "one_way": false, "fades": false}
func crate(x: float, y: float, w: float, h: float, hung := false) -> Dictionary: return {"rect": Rect2(x, y, w, h), "hung": hung}

## Where the middle of the thing really is, whether upright, swinging or flat.
func middle(c: SimCrate) -> Vector2:
	if c.tip == 0: return c.pos
	var pivot := c.pos + Vector2(c.tip_dir * c.half.x, c.half.y)
	return pivot + (c.pos - pivot).rotated(c.tip_dir * c.angle)

## Steps the world, checking each tick. Returns false if something never came to rest.
func watch(s: Sim, ticks: int, name: String, busy := Callable()) -> void:
	for t in ticks:
		var was := {}
		for c in s.crates:
			if c.gone == 0: was[c.id] = middle(c)
		s.phase_t = mini(s.phase_t, 600)              # keep the closing storm away
		for f in s.fighters: f.hp = f.stats.max_hp
		if busy.is_valid(): busy.call(s, t)
		s.step(idle())
		if s.phase != Sim.Phase.FIGHT: return
		for c in s.crates:
			# Falling tops out near 1450 px a second, and a swing adds some more.
			if was.has(c.id) and c.gone == 0: ok(middle(c).distance_to(was[c.id]) < 48.0, "%s: a block jumped" % name)
			if c.tip > 0 or c.hung or c.gone > 0: continue
			for b in s.arena().blocks:
				if b.one_way: continue
				var cut: Rect2 = c.rect().intersection(b.rect)
				ok(minf(cut.size.x, cut.size.y) < 6.0 or s.fades[s.arena().blocks.find(b)] > Tuning.FADE_WARN, "%s: a block sank into a wall" % name)
		for f in s.fighters:
			if not f.alive: continue
			for b in s.arena().blocks:
				if b.one_way or s.fades[s.arena().blocks.find(b)] > 0: continue
				var cut: Rect2 = f.rect().intersection(b.rect)
				ok(minf(cut.size.x, cut.size.y) < 8.0, "%s: a fighter was pushed into a wall" % name)

func settled(s: Sim, name: String) -> void:
	for c in s.crates: ok(c.hung or (c.tip == 0 and c.grounded and c.vel.length() < 30.0), "%s: a block never came to rest" % name)

func cases() -> void:
	for dir in [1.0, -1.0]:
		var side := "right" if dir > 0.0 else "left"
		var tip := func(s: Sim) -> void: s._topple(s.crates[0], dir, 1.4)
		var s := room([], [crate(-20, 300, 40, 200)])
		tip.call(s)
		watch(s, 240, "open floor " + side)
		settled(s, "open floor " + side)
		ok(s.crates[0].half.x > s.crates[0].half.y, "open floor %s: it ends up lying down" % side)
		for gap in [0, 30, 100, 170]:
			var n := "wall %d away, %s" % [gap, side]
			var x: float = 20.0 + gap if dir > 0.0 else -20.0 - gap - 100.0
			s = room([solid(x, 100, 100, 400)], [crate(-20, 300, 40, 200)])
			tip.call(s)
			watch(s, 300, n)
			settled(s, n)
			n = "low step %d away, %s" % [gap, side]
			s = room([solid(x, 420, 100, 80)], [crate(-20, 300, 40, 200)])
			tip.call(s)
			watch(s, 300, n)
			settled(s, n)
		s = room([solid(60, 100, 80, 400), solid(-140, 100, 80, 400)], [crate(-20, 300, 40, 200)])
		tip.call(s)
		watch(s, 400, "tight shaft " + side)
		settled(s, "tight shaft " + side)
		s = room([solid(-60, 200, 120, 40)], [crate(-20, 0, 40, 200)])
		tip.call(s)
		watch(s, 400, "off an edge " + side)
		settled(s, "off an edge " + side)
		s = room([], [crate(-20, -300, 40, 200)])
		tip.call(s)
		watch(s, 400, "in mid-air " + side)
		settled(s, "in mid-air " + side)
		s = room([], [crate(-20, 300, 40, 200), crate(dir * 110 - 40, 420, 80, 80), crate(dir * 110 - 40, 340, 80, 80)])
		tip.call(s)
		watch(s, 400, "onto a stack " + side)
		settled(s, "onto a stack " + side)
		var row := []
		for i in 6: row.append(crate(dir * i * 120 - 20, 300, 40, 200))
		s = room([], row)
		tip.call(s)
		watch(s, 700, "dominoes " + side)
		settled(s, "dominoes " + side)
		ok(s.crates.all(func(c): return c.half.x > c.half.y), "dominoes %s: all of them go over" % side)
		# Someone standing in the way, with a wall at their back.
		s = room([solid(150 if dir > 0.0 else -250, 100, 100, 400)], [crate(-20, 300, 40, 200)])
		s.fighters[0].pos = Vector2(dir * 110, 460)
		tip.call(s)
		watch(s, 300, "fighter by a wall " + side)
	# The floor under a falling pillar goes away.
	var s := room([{"rect": Rect2(-150, 200, 300, 28), "one_way": true, "fades": true}], [crate(-20, 0, 40, 200)])
	s.fades[1] = Tuning.FADE_WARN - 5
	s._topple(s.crates[0], 1.0, 0.5)
	watch(s, 500, "vanishing floor")
	settled(s, "vanishing floor")
	s = room([], [crate(-60, -300, 120, 60, true)])
	s._unhang(s.crates[0])
	s.fighters[0].pos = Vector2(0, 460)
	watch(s, 300, "dropped on a head")
	settled(s, "dropped on a head")

## Every loose block on a map gets hit from random sides while the fighters stand about.
func shake(m: Dictionary, n: int) -> void:
	if m.crates.is_empty(): return
	var rng := RandomNumberGenerator.new()
	for round_ in 3:
		rng.seed = n * 31 + round_
		var s := world(m)
		watch(s, 700, m.title, func(w: Sim, t: int):
			if t % 9 == 0 and t < 500 and w.crates.size() > 0:
				var c: SimCrate = w.crates[rng.randi() % w.crates.size()]
				if c.hung: w._unhang(c)
				w._strike(c, rng.randf_range(35, 90), Vector2.from_angle(rng.randf() * TAU)))
