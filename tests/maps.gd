extends SceneTree
## Checks every map: safe starts, paired teleporters, springs and starts on solid ground, room to stand.
## godot --headless --path . -s tests/maps.gd -- 0 2   (map numbers, all if left out)
var fails := 0
## Drawn open: from the start everyone can be shot at, and all alike.
const OPEN := ["Log Roll", "Sky Swings", "Pendulum Works", "Storm Clouds", "Asteroid Belt", "Broken Ship", "Spike Line", "Razor Dune", "Coral Reef", "Office Hours"]

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		printerr("FAIL: ", what)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var maps := Content.arena_data() + Content.graveyard()
	for i in maps.size():
		if a.is_empty() or str(i) in a: check(maps[i])
	print("maps: %d failed" % fails)
	quit(1 if fails else 0)

func on_block(m: Dictionary, at: Vector2) -> bool:
	return Ground.holds(m, at)

func clear(m: Dictionary, r: Rect2) -> bool:
	return not m.blocks.any(func(b): return not b.one_way and b.rect.intersects(r))

func check(m: Dictionary) -> void:
	ok(m.spawns.size() >= 4, m.title + " has 4 starts")
	for s in m.spawns:
		ok(on_block(m, s), "%s start %s on the ground" % [m.title, s])
		# On a slope, just the width of a fighter: a wider box would touch the ground uphill.
		var wide := 30.0 if m.rounds.any(func(r): return r.has("slope")) else 40.0
		ok(clear(m, Rect2(s + Vector2(-wide, -100), Vector2(wide * 2.0, 99))), "%s start %s has room" % [m.title, s])
	for s in m.springs: ok(on_block(m, s.pos), "%s spring %s on the ground" % [m.title, s.pos])
	for p in m.portals:
		ok(p.to >= 0 and m.portals.filter(func(o): return o.link == p.link).size() == 2, "%s portal %s has one partner" % [m.title, p.link])
		ok(clear(m, Rect2(p.pos - Vector2(40, 55), Vector2(80, 110))), "%s portal at %s has room" % [m.title, p.pos])
	for p in m.powerups: ok(clear(m, Rect2(p - Vector2(20, 20), Vector2(40, 40))), "%s power-up %s is not in a wall" % [m.title, p])
	if m.title in OPEN:
		print(m.title, ": open map, starts can see each other")
		return
	# Fire from every start at every angle, with the normal gun and the fastest class's gun.
	var best := [0, INF]
	for i in m.spawns.size():
		var hit := {}
		for speed in [Tuning.FEELS.default.shot_speed, Tuning.FEELS.default.shot_speed * 1.1]:
			for deg in range(0, 360, 1):
				var j := trace(m, i, Vector2.from_angle(deg_to_rad(deg)) * speed)
				if j >= 0: hit[j] = hit.get(j, []) + [deg]
		for j in hit: ok(false, "%s: start %s can hit start %s, angles %s" % [m.title, m.spawns[i], m.spawns[j], hit[j]])
	print(m.title, ": starts checked")

## Follows a shot from one start. Returns the start it hits, or -1.
func trace(m: Dictionary, from: int, vel: Vector2) -> int:
	var at: Vector2 = m.spawns[from] - Vector2(0, 36)
	var solid: Array = m.blocks.filter(func(b): return not b.one_way).map(func(b): return b.rect.grow(5.4))
	var dt := 1.0 / 120.0
	var ported := false
	for t in 600:
		if not m.top_down: vel.y += Tuning.FEELS.default.shot_pull * dt
		at += vel * dt
		if at.y > m.bounds.end.y: return -1
		for r in solid: if r.has_point(at): return -1
		var gate := -1
		for n in m.portals.size():
			if absf(at.x - m.portals[n].pos.x) < 40 and absf(at.y - m.portals[n].pos.y) < 60: gate = n
		if gate < 0: ported = false
		elif not ported:
			at += m.portals[m.portals[gate].to].pos - m.portals[gate].pos
			ported = true
		for j in m.spawns.size():
			if j != from and Rect2(m.spawns[j] - Vector2(30, 72), Vector2(60, 72)).grow(9).has_point(at): return j
	return -1
