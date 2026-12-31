class_name Bot extends RefCounted
## Reads the simulation and returns an ordinary input frame, like any other player.
var id: int
var skill: float               # 0 easy .. 1 sharp
var _rng := RandomNumberGenerator.new()
var _err := 0.0
var _shy := false             # holding fire for a moment; weak bots do it often
var _strafe := 1.0
var _jump_held := 0
var _wait := 0
var _next := Vector2.INF
var _berth := Vector2.INF     # the same on board a ship, measured from the ship
# When a while passes with nobody getting hurt, stop holding position and go and find them.
const PATIENCE := 360           # ticks
const LEEWAY := 0.4            # seconds to spare when running from spikes
const CLEAR := 90.0            # how far past their end it waits, or one hit knocks it back under
var _calm := 0
var _health := 0.0
var _was := Vector2.ZERO
var _unstick := 0
var _bubble := {}               # the bubble it is making for
var _gasping := false          # going for air, until there is plenty again
var _taps: Array = []          # sideways input still to play out for a double tap

func _init(fighter_id: int, skill_ := 0.6, seed_ := 1) -> void:
	id = fighter_id
	skill = skill_
	_rng.seed = seed_ * 7919 + fighter_id

func frame(sim: Sim) -> SimInput:
	var f := sim.fighters[id]
	if sim.phase == Sim.Phase.PICK: return _pick(sim, f)
	if not f.alive or sim.phase == Sim.Phase.MATCH_END: return SimInput.new()
	if sim.tick % 24 == 0:
		_err = _rng.randfn(0.0, lerpf(0.35, 0.03, skill))
		_shy = _rng.randf() < (1.0 - skill) * 0.5
		if _rng.randf() < 0.15: _strafe = -_strafe

	var target := sim._nearest(f.pos, sim.rivals(f.team), INF, [])
	if sim.top_down(): return _roam(sim, f, target)
	var move := Vector2.ZERO
	var aim := f.aim
	var btn := 0
	var jump := false
	if target != null:
		var to := target.pos - f.pos
		var dist := to.length()
		var see := _clear(sim, f.pos, target.pos)
		# Damage either way means the fight is on.
		var health := f.hp + target.hp
		_calm = 0 if health < _health - 0.5 or sim.phase != Sim.Phase.FIGHT else _calm + 1
		_health = health
		var hunt := _calm > PATIENCE
		var jumps := int(f.stats.jumps) + (1 if f.buffs.jump > 0 else 0)
		move.x = signf(to.x) if dist > 560.0 or not see else (-signf(to.x) if dist < 240.0 else _strafe * 0.8)
		var goal := target.pos
		for p in sim.pickups:
			if not hunt and p.pos.distance_to(f.pos) < 500.0:
				goal = p.pos
				move.x = signf(p.pos.x - f.pos.x) if absf(p.pos.x - f.pos.x) > 12.0 else 0.0
		# Short of breath: to the nearest bubble, and stay in it while it lasts.
		var sea: bool = sim.arena().get("underwater", false)
		if f.breath < Tuning.BREATH * lerpf(0.45, 0.65, skill): _gasping = true
		elif f.breath > Tuning.BREATH * 0.95:
			_gasping = false
			_bubble = {}
		if sea and (_gasping or hunt):
			# Only ones with a floor to stand on, and none about to pop. Climbing takes longer than sinking.
			var air: Array = sim.bubbles.filter(func(b): return b[1] > Tuning.BUBBLE_WARN).map(func(b): return sim.arena().bubbles[b[0]])
			air = air.filter(func(b): return sim._fixed.any(func(o): return o.rect.position.x < b.pos.x and o.rect.end.x > b.pos.x and o.rect.position.y > b.pos.y and o.rect.position.y < b.pos.y + 200.0))
			var far := func(b: Dictionary) -> float: return absf(b.pos.x - f.pos.x) + absf(b.pos.y - f.pos.y) * (1.6 if b.pos.y < f.pos.y else 0.8)
			air.sort_custom(func(a, b): return far.call(a) < far.call(b))
			if not air.is_empty():
				# Having picked one, stick to it while it lasts.
				if _bubble in air: air[0] = _bubble
				_bubble = air[0]
				var off: float = air[0].pos.x - f.pos.x
				if not sim.in_air(f.pos): goal = air[0].pos
				if goal == air[0].pos or absf(off) > 70.0: move.x = signf(off) if absf(off) > 15.0 else 0.0
		# Nothing down in the shark's water is worth going after.
		var deep: float = sim.arena().get("shark_depth", 0.0)
		if deep != 0.0: goal.y = minf(goal.y, deep - 320.0)
		# Find a way round walls when the goal is out of sight or far off.
		if sim.arena().get("shifting", false):
			# Where the ground itself moves there is no fixed route: just head there.
			goal = _keep_up(sim, f, goal)
			_next = _on_board(sim, f, goal, jumps)
		elif (sim.tick + id * 5) % 20 == 0 or _next == Vector2.INF: _next = Nav.of(sim.arena(), jumps).step(f.pos, goal)
		var way_to := _next - f.pos
		if hunt or not see or dist > 560.0 or goal != target.pos:
			if absf(way_to.x) > 20.0: move.x = signf(way_to.x)
			var rising := f.vel.y < -100.0
			if way_to.y < -70.0 and not rising and _rng.randf() < 0.35: jump = true
			if sea and f.grounded and way_to.y > 40.0 and not sim._on_one_way(f):
				# Solid underfoot: on over the end, and sink.
				if absf(way_to.x) > 4.0: move.x = signf(way_to.x)
			elif way_to.y > 70.0 and f.grounded and absf(way_to.x) < 90.0 and _floor(sim, f.pos + Vector2(0, 110)):
				move.y = 1.0
				jump = true
		elif goal.y < f.pos.y - 110.0 and _rng.randf() < 0.08: jump = true
		# A spring beats jumping when the goal is well above.
		var lift := _spring(sim, f, goal)
		if lift != Vector2.INF and (absf(lift.x - f.pos.x) < 45.0 or _clear(sim, f.pos, lift + Vector2(0, -30))): move.x = signf(lift.x - f.pos.x)
		if hunt:
			# Still no nearer after a second and a half: try something else for a moment.
			if sim.tick % 90 == 0:
				if f.pos.distance_to(_was) < 60.0 and (dist > 300.0 or not see):
					_unstick = 35
					_strafe = -1.0 if _rng.randf() < 0.5 else 1.0
				_was = f.pos
			if _unstick > 0:
				_unstick -= 1
				move.x = _strafe
				jump = jump or f.grounded
		var speed: float = f.stats.shot_speed
		var pull: float = sim.feel().shot_pull / f.stats.range
		var t := dist / speed
		var at := target.pos + target.vel * t * skill * 0.8
		at.y -= 0.5 * pull * t * t
		aim = (at - f.pos).normalized().rotated(_err)
		if see and not _shy and dist < minf(1300.0, speed * speed / pull * 0.8) and sim.phase == Sim.Phase.FIGHT: btn |= SimInput.SHOOT

	# Hop whatever is in the way.
	if f.grounded and move.x != 0.0 and _calm > 90:
		var ahead := f.pos + Vector2(signf(move.x) * 60.0, 0)
		if sim.crates.any(func(c): return c.rect().has_point(ahead)) \
				or (sim._fixed + sim._curves).any(func(b): return not b.one_way and b.rect.has_point(ahead)):
			jump = true
	# Stay on the map.
	if f.grounded:
		var way := signf(move.x)
		if way != 0.0 and not _floor(sim, f.pos + Vector2(way * 80.0, 0)) and not (_going_down(f) and _sinks_onto(sim, f.pos + Vector2(way * 80.0, 0))):
			# Falling off is deadly: only leap a gap with something to land on.
			if [200.0, 300.0, 400.0].any(func(d): return _floor(sim, f.pos + Vector2(way * d, -60))): jump = true
			else: move.x = -way * 0.4
	elif not _floor(sim, f.pos + Vector2(f.vel.x * 0.15, 0)) and not _sinks_onto(sim, f.pos):
		var safe := _nearest_floor(sim, f.pos)
		move = Vector2(signf(safe.x - f.pos.x), 0)
		if f.vel.y > 150.0 and safe.y < f.pos.y + 260.0: jump = true
	if f.grounded and f.round_ >= 0 and f.carry != 0.0:
		# Run against a rolling log to stay put.
		move.x = clampf(move.x - f.carry / f.stats.speed, -1.0, 1.0)
	# Not into the blades.
	if sim.arena().get("razors", []).any(func(w): return w.pos.distance_to(f.pos + Vector2(f.vel.x * 0.3, -200.0)) < w.radius + 50.0): jump = false
	if _spikes_low(sim, f):
		move.y = 1.0
		jump = false
	if f.wall != 0 and move.x * f.wall > 0.0 and f.vel.y > -100.0:
		# On the way down past the end of a ledge, let go of it.
		if _going_down(f) and _sinks_onto(sim, f.pos): move.x = 0.0
		else: jump = true

	for s in sim.shots:
		if s.team != f.team and s.pos.distance_to(f.pos) < 190.0 and s.vel.dot(f.pos - s.pos) > 0.0 \
				and _rng.randf() < 0.05 + 0.25 * skill: btn |= SimInput.BLOCK
	if f.block_cd == 0 and sim.phase == Sim.Phase.FIGHT and sim.off_edge(f) and _rng.randf() < 0.02 + 0.12 * skill: btn |= SimInput.BLOCK
	if sim.phase == Sim.Phase.FIGHT and target != null:
		if f.class_id == "pincushion": move = _dash(sim, f, target, move)
		elif f.class_id == "cosy" and _wants_glide(sim, f, target): move.y = -1.0

	# Out from under spikes that come all the way down, and not in under them while they do.
	var out := _way_out(sim, f, f.pos.x)
	if out != 0.0:
		move = Vector2(out, 0)
		jump = f.wall == out and f.grounded
		_jump_held = 0
		_taps.clear()
	elif move.x != 0.0 and _way_out(sim, f, f.pos.x + signf(move.x) * 140.0) == -signf(move.x):
		move.x = 0.0
		_taps.clear()

	if jump and _no_headroom(sim, f): jump = false
	if _jump_held > 0:
		_jump_held -= 1
		if _jump_held > 0: btn |= SimInput.JUMP
	elif jump:
		# A full press, or a single jump would fall short of the ledges.
		_jump_held = _rng.randi_range(18, 26)
		if sim.arena().get("underwater", false): _jump_held *= 2      # slower to rise
		btn |= SimInput.JUMP
	return SimInput.make(move, aim, btn)

## Seen from above: follow the route in all directions, and shoot straight.
func _roam(sim: Sim, f: SimFighter, target: SimFighter) -> SimInput:
	if target == null: return SimInput.make(Vector2.ZERO, f.aim, 0)
	var to := target.pos - f.pos
	var dist := to.length()
	var see := _clear(sim, f.pos, target.pos)
	var goal := target.pos
	for p in sim.pickups:
		if p.pos.distance_to(f.pos) < 500.0: goal = p.pos
	if (sim.tick + id * 5) % 12 == 0 or _next == Vector2.INF: _next = Nav.of(sim.arena()).step(f.pos, goal)
	var move := (_next - f.pos).normalized()
	if see and dist < 520.0 and goal == target.pos:
		move = to.normalized().rotated(PI * 0.5 * _strafe) * 0.8 - to.normalized() * (0.7 if dist < 260.0 else 0.0)
	var btn := 0
	var danger := sim.shots.any(func(s): return s.team != f.team and s.pos.distance_to(f.pos) < 190.0 and s.vel.dot(f.pos - s.pos) > 0.0)
	if danger and _rng.randf() < 0.05 + 0.25 * skill: btn |= SimInput.BLOCK if _rng.randf() < 0.5 else SimInput.JUMP
	if see and not _shy and dist < 1300.0 and sim.phase == Sim.Phase.FIGHT: btn |= SimInput.SHOOT
	var at: Vector2 = target.pos + target.vel * dist / f.stats.shot_speed * skill * 0.8
	return SimInput.make(move, (at - f.pos).normalized().rotated(_err), btn)

## A ship with several decks moves as one piece, so on board there is a route after all: hatches, steps and all.
func _on_board(sim: Sim, f: SimFighter, goal: Vector2, jumps: int) -> Vector2:
	var ship := Nav.ship(sim.arena(), jumps)
	if ship.is_empty(): return goal
	var lead: Dictionary = sim.arena().blocks[ship.lead]
	var shift: Vector2 = Ground.block_at(lead, sim.ground_t).position - lead.rect.position
	var here := f.pos - shift
	if not ship.box.has_point(here): return goal
	var to := goal - shift
	# Off the ship: leave by the broken end of the lowest deck.
	if not ship.box.has_point(to):
		if here.distance_to(ship.exit) < 160.0: return goal
		to = ship.exit
	if (sim.tick + id * 5) % 20 == 0 or _berth == Vector2.INF: _berth = ship.nav.step(here, to)
	return _berth + shift

## On ground that drifts off the map, move on to the next piece in good time.
func _keep_up(sim: Sim, f: SimFighter, goal: Vector2) -> Vector2:
	var drift := 0.0
	if not sim.arena().blocks.all(func(b): return b.has("move")): return goal
	for b in sim.arena().blocks:
		if b.has("move") and b.move.kind == "drift": drift = b.move.speed
	var box: Rect2 = sim.arena().bounds
	if drift == 0.0: return goal
	var way := -signf(drift)
	var edge := box.position.x if drift < 0.0 else box.end.x
	if (f.pos.x - edge) * way > 900.0: return Vector2(edge + way * maxf((goal.x - edge) * way, 700.0), goal.y)
	var best := goal
	var d := INF
	for b in sim._fixed:
		var p := Vector2(b.rect.get_center().x, b.rect.position.y - 40.0)
		if (p.x - f.pos.x) * way < 200.0 or p.y < f.pos.y - 450.0: continue
		if f.pos.distance_to(p) < d:
			d = f.pos.distance_to(p)
			best = p
	return best

## Which way to run from spikes on their way down, or 0 while there is time. Squatting will do if they stop high enough.
func _way_out(sim: Sim, f: SimFighter, x: float) -> float:
	for b in sim._fixed:
		if not b.has("mover") or b.rect.end.y > f.pos.y or x < b.rect.position.x - CLEAR or x > b.rect.end.x + CLEAR: continue
		var m: Dictionary = sim.arena().blocks[b.mover]
		if m.spikes <= 0.0 or m.spike_side != "bottom" or m.move.kind != "lift": continue
		# The floor it comes down to, and how much of someone squatting there is in the way.
		var ground := INF
		for o in sim._fixed:
			if o.rect.position.x < x and o.rect.end.x > x and o.rect.position.y > f.pos.y: ground = minf(ground, o.rect.position.y)
		if ground == INF: continue
		var tall := f.half.y * 2.0
		if maxf(m.rect.end.y, m.rect.end.y + m.move.travel.y) + m.spikes < ground - tall * (1.0 - Tuning.CROUCH_DUCK): continue
		var left: float = x - b.rect.position.x + CLEAR
		var right: float = b.rect.end.x + CLEAR - x
		var way := -1.0 if left < right else 1.0
		if not _floor(sim, Vector2(x + way * (minf(left, right) + 40.0), f.pos.y)): way = -way
		var need := ceili(((left if way < 0.0 else right) / f.stats.speed + LEEWAY) / Tuning.TICK)
		for t in range(0, need + 6, 6):
			if Ground.block_at(m, sim.ground_t + t, sim.cuts[b.mover]).end.y + m.spikes > ground - tall: return way
	return 0.0

## Whether a jump now would end on the spikes overhead.
func _no_headroom(sim: Sim, f: SimFighter) -> bool:
	return sim._fixed.any(func(b):
		if not b.has("mover") or b.rect.end.y > f.pos.y or absf(f.pos.x - b.rect.get_center().x) > b.rect.size.x * 0.5 + CLEAR: return false
		var m: Dictionary = sim.arena().blocks[b.mover]
		if m.spikes <= 0.0 or m.spike_side != "bottom": return false
		return Ground.block_at(m, sim.ground_t + 20, sim.cuts[b.mover]).end.y + m.spikes > f.pos.y - f.half.y - 250.0)

func _spikes_low(sim: Sim, f: SimFighter) -> bool:
	if not f.grounded: return false
	for b in sim._fixed:
		if not b.has("mover") or absf(f.pos.x - b.rect.get_center().x) > b.rect.size.x * 0.5: continue
		if sim.arena().blocks[b.mover].spike_side != "bottom": continue
		var teeth: float = sim.arena().blocks[b.mover].spikes
		var gap: float = f.pos.y - f.half.y - b.rect.end.y - teeth
		if teeth > 0.0 and gap > -90.0 and gap < 40.0: return true
	return false

## The Shinobi dashes to get out of a fall, to slip past a shot, to close a long gap or to break away.
func _dash(sim: Sim, f: SimFighter, target: SimFighter, move: Vector2) -> Vector2:
	if _taps.is_empty() and f.dash_cd == 0:
		var to := target.pos - f.pos
		var way := 0.0
		if not f.grounded and f.vel.y > 0.0 and not _floor(sim, f.pos):
			var safe := _nearest_floor(sim, f.pos)
			if absf(safe.x - f.pos.x) > 40.0 and safe.y > f.pos.y - 20.0: way = signf(safe.x - f.pos.x)
		elif _incoming(sim, f, 260.0) and _rng.randf() < 0.05 + 0.2 * skill: way = signf(to.x)
		elif absf(to.x) < 220.0 and f.hp < f.stats.max_hp * 0.4 and _rng.randf() < 0.1: way = -signf(to.x)
		elif absf(to.x) > 480.0 and absf(to.y) < 250.0 and _rng.randf() < 0.04: way = signf(to.x)
		# Never dash off into the sky.
		if way != 0.0 and _floor(sim, f.pos + Vector2(way * 220.0, -20.0)): _taps = [0.0, way, 0.0, way]
	if not _taps.is_empty(): return Vector2(_taps.pop_front(), 0.0)
	return move

## The Kitsune glides to stay over the void, and to hang above a rival while shooting.
func _wants_glide(sim: Sim, f: SimFighter, target: SimFighter) -> bool:
	if f.grounded or f.vel.y <= 0.0: return false
	if not _floor(sim, f.pos): return true
	# Under fire, fall fast rather than hang there.
	if _incoming(sim, f, 320.0): return false
	return target.pos.y > f.pos.y + 80.0 and f.pos.distance_to(target.pos) < 800.0 and _clear(sim, f.pos, target.pos)

func _incoming(sim: Sim, f: SimFighter, near: float) -> bool:
	return sim.shots.any(func(s): return s.team != f.team and s.pos.distance_to(f.pos) < near and s.vel.dot(f.pos - s.pos) > 0.0)

func _pick(sim: Sim, f: SimFighter) -> SimInput:
	_wait += 1
	if not f.stage in [1, 2] or _wait % 20 != 0: return SimInput.new()
	# Take the patch that fits the build best.
	if f.stage == 1:
		var fit := f.hand.map(func(c): return sim.links(c, f).size())
		if fit[f.cursor] < fit.max(): return SimInput.make(Vector2(0, 1), Vector2.RIGHT, 0)
	elif _rng.randf() < 0.5: return SimInput.make(Vector2(0, 1), Vector2.RIGHT, 0)
	return SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP if sim.phase_t > 60 else 0)

func _spring(sim: Sim, f: SimFighter, goal: Vector2) -> Vector2:
	if f.grounded and goal.y < f.pos.y - (280.0 if f.stats.jumps > 1 else 200.0):
		for s in sim.arena().get("springs", []):
			if absf(s.pos.y - f.pos.y) < 90.0 and absf(s.pos.x - f.pos.x) < 420.0: return s.pos
	return Vector2.INF

func _floor(sim: Sim, at: Vector2) -> bool:
	for b in sim._blocks + sim._curves:
		var r: Rect2 = b.rect
		if at.x > r.position.x and at.x < r.end.x and r.end.y > at.y: return true
	return false

## Whether the way on is somewhere below.
func _going_down(f: SimFighter) -> bool: return _next.y > f.pos.y + 40.0

## In the sea you drift a long way as you sink: is there a ledge below that you would easily reach?
func _sinks_onto(sim: Sim, at: Vector2) -> bool:
	if not sim.arena().get("underwater", false): return false
	return sim._blocks.any(func(b):
		var down: float = b.rect.position.y - at.y
		return down > 60.0 and maxf(b.rect.position.x - at.x, at.x - b.rect.end.x) + 40.0 < down * 0.55)

func _nearest_floor(sim: Sim, at: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var d := INF
	for b in sim._blocks + sim._curves:
		var r: Rect2 = b.rect
		if r.size.x < 90.0: continue
		var p := Vector2(clampf(at.x, r.position.x + 40.0, r.end.x - 40.0), r.position.y)
		# Prefer floors below; higher ones cost a jump.
		var c := at.distance_to(p) + (300.0 if p.y < at.y else 0.0)
		if c < d:
			d = c
			best = p
	return best

func _clear(sim: Sim, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 40.0)
	for k in range(1, n):
		var p := a.lerp(b, k / float(n))
		for w in sim._fixed + sim._curves:
			if not w.one_way and w.rect.has_point(p): return false
		for c in sim.crates:
			# Furniture is no cover for long: shoot it to bits.
			if c.hp <= 0.0 and c.rect().has_point(p): return false
	return true
