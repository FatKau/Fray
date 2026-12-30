class_name Sim extends SimBase
## The whole game as plain data. No nodes, no engine input, no global randomness.
## Same config and same input frames give the same match.
enum Phase { PICK, COUNTDOWN, FIGHT, ROUND_END, MATCH_END }
const DT := Tuning.TICK

var config: Dictionary
var fighters: Array[SimFighter] = []
var shots: Array[SimShot] = []
var pickups: Array[SimPickup] = []
var crates: Array[SimCrate] = []
var fades: Array = []          # per block: 0 untouched, else ticks since someone landed on it
var _blocks: Array = []        # fixed blocks plus the crates where they are now; rebuilt each tick
var events: Array = []          # what happened this tick, for the view only

var rng := 1
var tick := 0
var phase := Phase.PICK
var phase_t := 0
var round_no := 0
var full_round := false         # the last fight finished a whole round
var arena_idx := -1
var round_winner := -1          # team, or -1 for a draw
var match_winner := -1
var next_id := 1
var pickup_t := 0

func _skip() -> Array:
	return ["config", "fighters", "shots", "pickups", "events", "crates", "_blocks"]

func _init(cfg: Dictionary) -> void:
	config = cfg
	rng = int(cfg.seed) & 0xffffffffffff
	for i in 4: rand()
	for i in cfg.players.size():
		var p: Dictionary = cfg.players[i]
		var f := SimFighter.new()
		f.id = i
		f.team = p.team if is_teams() else i
		f.class_id = p.class_id
		fighters.append(f)
		_recompute(f)
	if cfg.opening_pick:
		_start_pick(-2)
	else:
		_start_round()

# --- Snapshots ---------------------------------------------------------------

func snapshot() -> Array:
	return [snap(), fighters.map(func(o): return o.snap()),
		shots.map(func(o): return o.snap()), pickups.map(func(o): return o.snap()), crates.map(func(o): return o.snap())]

func load_snapshot(s: Array) -> void:
	restore(s[0])
	for i in fighters.size(): fighters[i].restore(s[1][i])
	shots.clear()
	for a in s[2]:
		var o := SimShot.new(); o.restore(a); shots.append(o)
	pickups.clear()
	for a in s[3]:
		var o := SimPickup.new(); o.restore(a); pickups.append(o)
	crates.clear()
	for a in s[4]:
		var o := SimCrate.new(); o.restore(a); crates.append(o)
	_index()
	events.clear()

func checksum() -> int:
	return hash(var_to_bytes(snapshot()))

# --- Helpers -----------------------------------------------------------------

func rand() -> float:
	rng = (rng * 25214903917 + 11) & 0xffffffffffff
	return float(rng >> 16) / 4294967296.0

func randi_to(n: int) -> int:
	return mini(int(rand() * n), n - 1)

func is_teams() -> bool:
	return config.mode == "2v2"

func arena() -> Dictionary:
	return config.arenas[arena_idx]

## One against one, your own shots can come back and hurt you.
func self_hits() -> bool:
	return fighters.size() == 2 and not is_teams() and not config.get("sandbox", false)

func rivals(team: int) -> Array:
	return fighters.filter(func(f): return f.alive and f.team != team)

func team_wins(team: int) -> int:
	for f in fighters:
		if f.team == team: return f.wins
	return 0

func _ev(type: String, pos: Vector2, extra := {}) -> void:
	extra["type"] = type
	extra["pos"] = pos
	events.append(extra)

func _ticks(seconds: float) -> int:
	return maxi(1, roundi(seconds * 60.0))

func _recompute(f: SimFighter) -> void:
	var s := Tuning.BASE.duplicate()
	s.jumps = float(config.jumps)
	var sources: Array = [config.classes[f.class_id]]
	for c in f.cards: sources.append(config.patches[c])
	for src in sources:
		for k in src.get("add", {}):
			s[k] = (1.0 + s[k]) * (1.0 + src.add[k]) - 1.0 if k in Tuning.COMPOUNDING else s[k] + src.add[k]
	for src in sources:
		for k in src.get("mul", {}): s[k] *= src.mul[k]
	var h: float = config.players[f.id].get("handicap", 100) / 100.0
	s.max_hp *= h
	s.damage *= h
	s.ammo = maxf(1.0, s.ammo)
	s.jumps = maxf(1.0, s.jumps)
	s.max_hp = maxf(10.0, s.max_hp)
	s.size = clampf(s.size, 0.6, 1.6)
	s.knock_resist = minf(s.knock_resist, 0.9)
	f.stats = s
	f.half = Tuning.HITBOX * 0.5 * s.size

# --- Main step ---------------------------------------------------------------

func step(frames: Array) -> void:
	tick += 1
	phase_t += 1
	events.clear()
	match phase:
		Phase.PICK:
			_step_pick(frames)
		Phase.COUNTDOWN:
			for f in fighters: f.aim = frames[f.id].aim_dir()
			if phase_t >= Tuning.COUNTDOWN:
				_set_phase(Phase.FIGHT)
				_ev("fight", Vector2.ZERO)
		Phase.FIGHT:
			_step_world(frames)
			_step_pickups()
			if config.get("sandbox", false): _step_sandbox()
			else:
				_step_fray()
				_check_round_end()
		Phase.ROUND_END:
			_step_world(frames)
			if phase_t >= Tuning.ROUND_END: _after_round()
	for f in fighters:
		var i: SimInput = frames[f.id]
		f.prev_buttons = i.buttons
		f.prev_mx = i.mx
		f.prev_my = i.my

func _set_phase(p: Phase) -> void:
	phase = p
	phase_t = 0

func _step_world(frames: Array) -> void:
	_step_fades()
	for c in crates: _step_crate(c)
	crates = crates.filter(func(c): return c.pos.y < arena().bounds.end.y + 300.0)
	_index()
	for f in fighters:
		if f.alive:
			_move(f, frames[f.id])
			_gadgets(f)
	for f in fighters:
		if f.alive: _act(f, frames[f.id])
	for s in shots: _step_shot(s)
	shots = shots.filter(func(s): return not s.dead)
	for f in fighters:
		if f.alive: _step_status(f)

# --- Rounds ------------------------------------------------------------------

func _start_round() -> void:
	round_no += 1
	round_winner = -1
	shots.clear()
	pickups.clear()
	pickup_t = 0
	var n: int = config.arenas.size()
	if config.get("arena", -1) >= 0:
		arena_idx = config.arena
	elif arena_idx < 0 or n == 1:
		arena_idx = randi_to(n)
	else:
		arena_idx = (arena_idx + 1 + randi_to(n - 1)) % n
	_load_crates()
	var spots: Array = arena().spawns.duplicate()
	var order: Array = range(fighters.size())
	if is_teams():
		# Spawns are sorted left to right: one team each side, sides swap at random.
		spots.sort_custom(func(a, b): return a.x < b.x)
		var flip := randi_to(2)
		order.sort_custom(func(a, b):
			return [fighters[a].team ^ flip, a] < [fighters[b].team ^ flip, b])
		if spots.size() > 4: spots = [spots[0], spots[1], spots[-2], spots[-1]]
	elif not config.get("sandbox", false):
		for i in range(spots.size() - 1, 0, -1):
			var j := randi_to(i + 1)
			var t = spots[i]; spots[i] = spots[j]; spots[j] = t
	for k in order.size(): _spawn(fighters[order[k]], spots[k % spots.size()])
	_set_phase(Phase.FIGHT if config.get("sandbox", false) else Phase.COUNTDOWN)
	_ev("round_start", Vector2.ZERO, {"round": round_no})

func _spawn(f: SimFighter, at: Vector2) -> void:
	_recompute(f)
	f.pos = at - Vector2(0, f.half.y)
	f.vel = Vector2.ZERO
	f.aim = Vector2.RIGHT if at.x < arena().bounds.get_center().x else Vector2.LEFT
	f.alive = true
	f.hp = f.stats.max_hp
	f.ammo = int(f.stats.ammo)
	f.jumps_left = int(f.stats.jumps)
	f.stage = 0
	f.last_hit_by = -1
	f.hits = 0
	f.charged = false
	f.burn_src = -1
	f.burn_dps = 0.0
	f.shield = 0.0
	f.poison_dps = 0.0
	f.grounded = false
	f.crouch = false
	f.jump_cut = false
	f.hanging = false
	f.grip = Tuning.GRIP
	for k in ["wall", "wall_side", "wall_t", "coyote", "jump_buf", "wall_lock", "drop_t", "fire_t", "reload_t", "block_t",
			"block_cd", "hurt_t", "safe_t", "burn_t", "slow_t", "port_t", "down_t", "hit_t",
			"poison_t", "tap_way", "tap_last", "tap_t", "dash_t", "dash_cd"]:
		f.set(k, 0)
	f.buffs = {"damage": 0, "rapid": 0, "chain": 0, "jump": 0}

func _check_round_end() -> void:
	var teams := {}
	for f in fighters:
		if f.alive: teams[f.team] = true
	if teams.size() > 1: return
	round_winner = teams.keys()[0] if teams.size() == 1 else -1
	# A round is one fight, or with BO2 on, two: each fight won is then a half.
	full_round = false
	for f in fighters:
		if f.team == round_winner:
			f.halves += 1
			full_round = f.halves >= int(config.get("halves", Tuning.HALVES))
	if full_round:
		for f in fighters:
			if f.team == round_winner: f.wins += 1
			f.halves = 0
	shots.clear()
	_set_phase(Phase.ROUND_END)
	_ev("round_end", Vector2.ZERO, {"team": round_winner, "full": full_round})

func _after_round() -> void:
	# Half way through a round nobody picks: straight back in.
	if not full_round:
		_start_round()
		return
	if team_wins(round_winner) >= config.rounds_to_win:
		match_winner = round_winner
		_set_phase(Phase.MATCH_END)
		_ev("match_end", Vector2.ZERO, {"team": match_winner})
	else:
		_start_pick(round_winner)

# --- Picking patches ---------------------------------------------------------

func _start_pick(winner: int) -> void:
	_set_phase(Phase.PICK)
	for f in fighters:
		f.cursor = 0
		f.give = 0
		f.hand = []
		f.stage = 3
		if f.team != winner:
			f.hand = _deal(f)
			f.stage = 1 if f.hand.size() > 0 else 3
	_ev("pick_start", Vector2.ZERO)

func _deal(f: SimFighter) -> Array:
	var rival_count := fighters.filter(func(o): return o.team != f.team).size()
	var lean: Dictionary = config.classes[f.class_id].get("lean", {})
	var pool := []
	var linked := []
	var weights := []
	var lean_to := _favour(f) * float(config.get("gain", Tuning.SKILL_GAIN))
	for id in config.patches:
		var c: Dictionary = config.patches[id]
		var needs: String = c.get("needs", "")
		if needs == "rivals" and rival_count < 2: continue
		if needs == "team" and not is_teams(): continue
		if f.cards.count(id) >= int(c.get("max", 3)): continue
		# Retired to the graveyard: only the firing range still has it.
		if c.get("grave", false): continue
		# Some patches do nothing on their own: only offer them to a team that can use them.
		if c.get("payoff", false) and not teammates(f).any(func(o): return _fed(c, o)): continue
		pool.append(id)
		var n := links(id, f).size()
		if n > 0: linked.append(id)
		weights.append(float(c.get("weight", 10)) * float(lean.get(c.type, 1.0)) * Tuning.RARITY_WEIGHT.get(c.get("rarity", "common"), 1.0) * (1.0 + Tuning.LINK_WEIGHT * mini(n, 2)))
		weights[-1] *= exp(lean_to * config.get("strength", {}).get(id, 0.0))
	var out := []
	while out.size() < Tuning.HAND and pool.size() > 0:
		var total := 0.0
		for w in weights: total += w
		var r := rand() * total
		var i := 0
		while i < pool.size() - 1 and r >= weights[i]:
			r -= weights[i]
			i += 1
		out.append(pool[i])
		pool.remove_at(i)
		weights.remove_at(i)
	# Once you have a patch, at least one in every hand works with your build.
	if f.cards.size() > 0 and linked.size() > 0 and not out.any(func(id): return id in linked):
		out[randi_to(out.size())] = linked[randi_to(linked.size())]
	return out

## -1 to 1: how much this fighter's hands should lean to strong patches.
func _favour(f: SimFighter) -> float:
	match config.get("skill_handicap", "off"):
		"elo": return clampf(config.players[f.id].get("favour", 0.0), -1.0, 1.0)
		"score":
			var total := 0.0
			for o in fighters: total += o.wins
			return clampf((total / fighters.size() - f.wins) / 2.0, -1.0, 1.0)
	return 0.0

## Whether a fighter has something this patch needs.
func _fed(c: Dictionary, f: SimFighter) -> bool:
	for o in [f.class_id] + f.cards:
		var q: Dictionary = config.classes[o] if o == f.class_id else config.patches[o]
		if c.wants.any(func(t): return t in q.get("gives", [])): return true
	return false

## What this fighter already has that works with a patch: patch ids, or their class id.
func links(id: String, f: SimFighter) -> Array:
	var p: Dictionary = config.patches[id]
	var out := []
	for o in [f.class_id] + f.cards:
		if o == id or o in out: continue
		var q: Dictionary = config.classes[o] if o == f.class_id else config.patches[o]
		if p.get("wants", []).any(func(t): return t in q.get("gives", [])) \
				or q.get("wants", []).any(func(t): return t in p.get("gives", [])): out.append(o)
	return out

func teammates(f: SimFighter) -> Array:
	return [f] + fighters.filter(func(o): return o.team == f.team and o != f)

func _step_pick(frames: Array) -> void:
	var waiting := false
	for f in fighters:
		if f.stage != 1 and f.stage != 2: continue
		waiting = true
		var i: SimInput = frames[f.id]
		var nav := 0
		if (i.my > 64 and f.prev_my <= 64) or (i.mx > 64 and f.prev_mx <= 64): nav = 1
		elif (i.my < -64 and f.prev_my >= -64) or (i.mx < -64 and f.prev_mx >= -64): nav = -1
		var ok := (i.buttons & ~f.prev_buttons & (SimInput.JUMP | SimInput.SHOOT)) != 0 and phase_t > 20
		var back := (i.buttons & ~f.prev_buttons & SimInput.BLOCK) != 0
		if nav != 0: _ev("pick_move", Vector2.ZERO, {"id": f.id})
		if f.stage == 1:
			f.cursor = posmod(f.cursor + nav, f.hand.size())
			if ok:
				if teammates(f).size() > 1: f.stage = 2
				else: _take(f, f)
		else:
			f.give = posmod(f.give + nav, teammates(f).size())
			if ok: _take(f, teammates(f)[f.give])
			elif back: f.stage = 1
	if not waiting: _start_round()

func _take(picker: SimFighter, receiver: SimFighter) -> void:
	var id: String = picker.hand[picker.cursor]
	receiver.cards.append(id)
	picker.stage = 3
	_recompute(receiver)
	_ev("pick", Vector2.ZERO, {"id": picker.id, "to": receiver.id, "card": id})

# --- Movement ----------------------------------------------------------------

func _move(f: SimFighter, i: SimInput) -> void:
	var s := f.stats
	var x := i.mx / 127.0
	if absf(x) < 0.2: x = 0.0
	var pressed := i.buttons & ~f.prev_buttons
	var held := (i.buttons & SimInput.JUMP) != 0
	var jumps := int(s.jumps) + (1 if f.buffs.jump > 0 else 0)
	var down := i.my > 70
	f.crouch = down and f.grounded

	f.jump_buf = Tuning.JUMP_BUFFER if pressed & SimInput.JUMP else maxi(0, f.jump_buf - 1)
	f.coyote = Tuning.COYOTE if f.grounded else maxi(0, f.coyote - 1)
	f.wall_lock = maxi(0, f.wall_lock - 1)
	f.wall_t = maxi(0, f.wall_t - 1)
	if f.wall != 0:
		if f.wall != f.wall_side: f.grip = Tuning.GRIP
		f.wall_side = f.wall
		f.wall_t = Tuning.WALL_COYOTE
	f.drop_t = maxi(0, f.drop_t - 1)

	var top: float = s.speed * (Tuning.SLOW_FACTOR if f.slow_t > 0 else 1.0)
	if f.crouch: top *= Tuning.CROUCH_SPEED
	var accel := Tuning.GROUND_ACCEL if f.grounded else Tuning.AIR_ACCEL
	if f.wall_lock > 0: accel *= 0.15
	var drag := Tuning.GROUND_FRICTION if f.grounded else Tuning.AIR_FRICTION
	# The Dolphin is quick and slithery: slower to get going, turn and stop on the ground.
	if f.class_id == "mitten" and f.grounded:
		accel *= Tuning.SLIP_ACCEL
		drag = Tuning.SLIP_FRICTION
	# Reeling from a hit: feet slide and steering is weak.
	if f.hurt_t > 0:
		accel *= Tuning.HURT_CONTROL
		drag = minf(drag, Tuning.HURT_FRICTION)
	if x != 0.0 and (absf(f.vel.x) <= top or signf(x) != signf(f.vel.x)):
		f.vel.x = move_toward(f.vel.x, x * top, accel * DT)
	else:
		# Coasting, or knocked faster than running speed.
		f.vel.x = move_toward(f.vel.x, x * top, drag * DT)

	if f.jump_buf > 0:
		if f.grounded and down and _on_one_way(f):
			f.drop_t = 10
			f.jump_buf = 0
			f.grounded = false
			f.coyote = 0
			f.jumps_left = jumps - 1
		elif f.coyote > 0:
			_jump(f, -s.jump, "jump")
			f.jumps_left = jumps - 1
		elif f.wall_t > 0:
			var lift: float = s.jump / Tuning.BASE.jump
			if f.grip > 0:
				# A wall held with some grip left always gives one air jump back.
				f.jumps_left = maxi(f.jumps_left, mini(1, jumps - 1))
			if x * f.wall_side > 0.0 and f.grip > 0:
				_jump(f, -Tuning.WALL_HOP * lift, "wall_jump")
				f.grip = maxi(0, f.grip - Tuning.WALL_HOP_COST)
			else:
				_jump(f, -Tuning.WALL_JUMP.y * lift, "wall_jump")
				f.vel.x = -f.wall_side * Tuning.WALL_JUMP.x
				f.wall_lock = Tuning.WALL_LOCK
			f.wall_t = 0
		else:
			f.jumps_left = mini(f.jumps_left, jumps - 1)
			if f.jumps_left > 0:
				f.jumps_left -= 1
				_jump(f, -s.jump * Tuning.AIR_JUMP, "air_jump")
				if s.jump_ammo > 0.0: _give_ammo(f, int(s.jump_ammo))
	if f.jump_cut and not held and f.vel.y < 0.0:
		f.vel.y *= Tuning.JUMP_CUT
		f.jump_cut = false
	if f.vel.y >= 0.0: f.jump_cut = false

	var fast := down and not f.grounded
	# The Kitsune drifts down while holding up or jump.
	var glide: bool = f.class_id == "cosy" and (i.my < -70 or held) and f.vel.y > 0.0 and f.wall == 0
	var pull := Tuning.GLIDE_GRAVITY if glide else Tuning.FAST_FALL_GRAVITY if fast else Tuning.FALL_GRAVITY if f.vel.y > 0.0 else 1.0
	f.vel.y = minf(f.vel.y + Tuning.GRAVITY * pull * DT,
		Tuning.GLIDE_FALL if glide else Tuning.FAST_FALL if fast else Tuning.MAX_FALL)
	if f.class_id == "pincushion": _dash(f, x, top)
	f.hanging = f.wall != 0 and x * f.wall > 0.0 and not fast and f.vel.y >= 0.0
	if f.hanging:
		if f.grip > 0:
			f.grip -= 1
			f.vel.y = move_toward(f.vel.y, 0.0, Tuning.GRIP_CATCH * DT)
		else: f.vel.y = minf(f.vel.y, Tuning.WALL_SLIDE)
	f.vel = f.vel.limit_length(Tuning.MAX_SPEED)
	_collide(f)
	_check_fall(f)

func _jump(f: SimFighter, vy: float, ev: String) -> void:
	f.vel.y = vy
	f.jump_buf = 0
	f.coyote = 0
	f.jump_cut = true
	f.grounded = false
	_ev(ev, f.pos + Vector2(0, f.half.y), {"id": f.id})

func _on_one_way(f: SimFighter) -> bool:
	var r := f.rect()
	r.position.y += 3.0
	var on := false
	for b in _blocks:
		if b.rect.intersects(r):
			if not b.one_way: return false
			on = true
	return on

func _collide(f: SimFighter) -> void:
	var blocks: Array = _blocks
	var was_grounded := f.grounded
	var fall := f.vel.y
	f.pos.x += f.vel.x * DT
	for b in blocks:
		# Shrunk a hair so rounding cannot turn the floor into a wall.
		if b.one_way or not b.rect.intersects(f.rect().grow_individual(0, -0.1, 0, -0.1)): continue
		f.pos.x = b.rect.position.x - f.half.x if f.pos.x < b.rect.get_center().x else b.rect.end.x + f.half.x
		# Walking into a loose block shoves it.
		if b.has("crate") and not b.crate.hung: b.crate.vel.x = f.vel.x * 0.9 / sqrt(b.crate.mass())
		# Running into a pillar sends it over, away from you.
		if b.has("crate") and b.crate.tall() and b.crate.tip == 0 and not b.crate.hung and absf(f.vel.x) >= Tuning.TOPPLE_RUN:
			_topple(b.crate, signf(f.vel.x), Tuning.TOPPLE_SHOVE * absf(f.vel.x) / f.stats.speed)
			b.crate.struck.append(f.id)    # you pushed it, it falls away from you
		f.vel.x = 0.0
	var old_bottom := f.pos.y + f.half.y
	f.pos.y += f.vel.y * DT
	f.grounded = false
	for b in blocks:
		if not b.rect.intersects(f.rect().grow_individual(-0.1, 0, -0.1, 0)): continue
		if b.one_way and (f.vel.y < 0.0 or f.drop_t > 0 or old_bottom > b.rect.position.y + 0.5): continue
		if f.vel.y >= 0.0 and (b.one_way or f.pos.y < b.rect.get_center().y):
			f.pos.y = b.rect.position.y - f.half.y
			f.grounded = true
		else:
			f.pos.y = b.rect.end.y + f.half.y
		f.vel.y = 0.0
	f.wall = 0
	if f.grounded:
		f.jumps_left = int(f.stats.jumps)
		f.grip = Tuning.GRIP
		f.wall_side = 0
		f.wall_t = 0
		if not was_grounded and fall > 300.0:
			_ev("land", f.pos + Vector2(0, f.half.y), {"id": f.id, "speed": fall})
	else:
		for side in [-1, 1]:
			var probe := f.rect()
			probe.position += Vector2(side * 3.0, 8.0)
			probe.size.y -= 16.0
			for b in blocks:
				if not b.one_way and b.rect.intersects(probe): f.wall = side

## Double tap left or right: a short, level burst. It works in the air too.
func _dash(f: SimFighter, x: float, top: float) -> void:
	var way := 0 if absf(x) < 0.5 else int(signf(x))
	f.tap_t = maxi(0, f.tap_t - 1)
	f.dash_cd = maxi(0, f.dash_cd - 1)
	if way != 0 and way != f.tap_way:
		if way == f.tap_last and f.tap_t > 0 and f.dash_cd == 0:
			f.dash_t = Tuning.DASH_TICKS
			f.dash_cd = Tuning.DASH_COOLDOWN
			f.tap_t = 0
			_ev("dash", f.pos, {"id": f.id})
		else:
			f.tap_last = way
			f.tap_t = Tuning.DASH_WINDOW
	f.tap_way = way
	if f.dash_t > 0:
		f.dash_t -= 1
		# The last tick drops back to running speed, so it ends crisply.
		f.vel.x = f.tap_last * (Tuning.DASH_SPEED if f.dash_t > 0 else top)
		f.vel.y = 0.0

## Springs and teleporters.
func _gadgets(f: SimFighter) -> void:
	var r := f.rect()
	for s in arena().get("springs", []):
		if f.vel.y < 0.0 or not r.intersects(Rect2(s.pos + Vector2(-45, -20), Vector2(90, 24))): continue
		f.vel = Vector2(f.vel.x if s.launch.x == 0.0 else s.launch.x, s.launch.y)
		f.grounded = false
		f.coyote = 0
		f.jump_cut = false
		f.jumps_left = int(f.stats.jumps) - 1
		_ev("spring", s.pos, {"id": f.id})
	var gate := _portal_at(f.pos, 46.0)
	if gate < 0: f.port_t = maxi(0, f.port_t - 1)
	elif f.port_t == 0:
		var to: Vector2 = arena().portals[arena().portals[gate].to].pos
		_ev("teleport", f.pos, {"id": f.id, "to": to})
		f.pos = to
		f.wall = 0
		f.wall_t = 0
		# Counts down only once clear of the exit, so nobody bounces back and forth.
		f.port_t = Tuning.PORTAL_WAIT

func _portal_at(at: Vector2, reach: float) -> int:
	var all: Array = arena().get("portals", [])
	for n in all.size():
		if all[n].to >= 0 and absf(at.x - all[n].pos.x) < reach and absf(at.y - all[n].pos.y) < reach + 20.0: return n
	return -1

func _check_fall(f: SimFighter) -> void:
	var b: Rect2 = arena().bounds
	if f.pos.y < b.position.y - 500.0:
		f.pos.y = b.position.y - 500.0
		f.vel.y = maxf(f.vel.y, 0.0)
	if f.pos.y < b.end.y + 160.0 and f.pos.x > b.position.x - 260.0 and f.pos.x < b.end.x + 260.0: return
	f.pos = f.pos.clamp(b.position, b.end)
	_ev("fall", f.pos, {"id": f.id})
	# Falling off is the end of the round for you. Whoever hit you just before gets the credit.
	if f.hit_t == 0: f.last_hit_by = -1
	if phase == Phase.FIGHT: _hurt(f, f.hp + 1.0, -1, "fall")
	else: f.alive = false

# --- Fighting ----------------------------------------------------------------

func _act(f: SimFighter, i: SimInput) -> void:
	var s := f.stats
	f.aim = i.aim_dir()
	if phase != Phase.FIGHT: return
	if f.block_t > 0: f.block_t -= 1
	if f.block_cd > 0: f.block_cd -= 1
	if f.fire_t > 0: f.fire_t -= 1
	if f.reload_t > 0:
		f.reload_t -= 2 if f.buffs.rapid > 0 else 1
		if f.reload_t <= 0:
			f.reload_t = 0
			f.ammo = int(s.ammo)
			_ev("reload", f.pos, {"id": f.id})

	if i.buttons & ~f.prev_buttons & SimInput.BLOCK and f.block_cd == 0:
		_block(f)
	elif i.buttons & SimInput.SHOOT and f.fire_t == 0 and f.ammo > 0 and f.block_t == 0:
		_shoot(f)

func _block(f: SimFighter) -> void:
	var s := f.stats
	f.block_t = _ticks(s.block_time)
	f.block_cd = _ticks(maxf(0.8, s.block_cd))
	_ev("block", f.pos, {"id": f.id})
	if s.block_load > 0.0:
		f.charged = true
		f.reload_t = 0
		_give_ammo(f, int(s.ammo))
	if s.block_heal > 0.0: _heal(f, s.block_heal)
	if s.block_heal_allies > 0.0:
		for o in teammates(f).slice(1):
			if o.alive and o.pos.distance_to(f.pos) < Tuning.ALLY_RANGE: _heal(o, s.block_heal_allies)
	if s.block_zap > 0.0:
		for o in rivals(f.team):
			if o.pos.distance_to(f.pos) < Tuning.ZAP_RANGE and _cover(o) == null:
				_ev("chain", f.pos, {"id": f.id, "to": o.pos})
				_hurt(o, s.block_zap, f.id, "chain", (o.pos - f.pos).normalized() * 300.0)
				_afflict(o, s.burn, s.slow, f.id)

func _give_ammo(f: SimFighter, n: int) -> void:
	if f.ammo >= int(f.stats.ammo): return
	f.ammo = mini(int(f.stats.ammo), f.ammo + n)
	_ev("reload", f.pos, {"id": f.id})

## Whoever's block protects this fighter right now, or null.
func _cover(f: SimFighter) -> SimFighter:
	if f.block_t > 0: return f
	for o in fighters:
		if o.alive and o.team == f.team and o.block_t > 0 and o.stats.block_cover > 0.0 \
				and o.pos.distance_to(f.pos) < o.stats.block_cover: return o
	return null

func _shoot(f: SimFighter) -> void:
	var s := f.stats
	f.ammo -= 1
	var rapid: bool = f.buffs.rapid > 0
	f.fire_t = _ticks(s.fire_gap * (0.5 if rapid else 1.0))
	f.reload_t = _ticks(s.reload)
	var dmg: float = s.damage * (Tuning.BUFF_DAMAGE if f.buffs.damage > 0 else 1.0)
	dmg *= 1.0 + s.outnumbered * maxi(0, rivals(f.team).size() - 1)
	if not f.grounded: dmg *= 1.0 + s.air_dmg
	dmg *= 1.0 + s.bulk * maxf(0.0, s.max_hp - 100.0)
	# Boosted shots are also bigger, so you can see them.
	var boost: float = (1.0 + (s.last_shot if f.ammo == 0 else 0.0)) * (1.0 + (s.block_load if f.charged else 0.0))
	dmg *= boost
	f.charged = false
	var n := int(s.pellets)
	for k in n:
		var off := 0.0 if n == 1 else lerpf(-0.5, 0.5, k / float(n - 1)) * 0.13 * n
		if s.spread > 0.0: off += (rand() - 0.5) * s.spread
		var dir := f.aim.rotated(off)
		var b := SimShot.new()
		b.id = next_id
		next_id += 1
		b.owner = f.id
		b.team = f.team
		b.vel = dir * s.shot_speed
		b.radius = s.shot_size * (1.35 if boost > 1.0 else 1.0)
		# Start inside the shooter, so point-blank shots can't skip over a rival or a wall.
		b.pos = f.pos
		b.damage = dmg
		b.knock = s.knock
		b.bounce = int(s.bounce)
		b.bounce_dmg = s.bounce_dmg
		if s.far_dmg > 0.0:
			b.gain = dmg * s.far_dmg / Tuning.FAR_RANGE
			b.far_left = INF    # no limit: the further it flies, the harder it lands
		b.pierce = int(s.pierce)
		b.explode = s.explode
		b.burn = s.burn
		b.slow = s.slow
		b.homing = s.homing
		b.phase_ = s.ignore_shield > 0.0
		b.bounce_home = s.bounce_home
		b.chain = int(s.chain) + (Tuning.BUFF_CHAIN if f.buffs.chain > 0 else 0)
		b.drop = Tuning.SHOT_GRAVITY / s.range
		b.life = Tuning.SHOT_LIFE
		shots.append(b)
	f.vel -= f.aim * 60.0
	_ev("shoot", f.pos + f.aim * 48.0, {"id": f.id, "class": f.class_id, "dir": f.aim, "power": dmg * sqrt(maxi(1, int(s.pellets)))})

func _step_shot(s: SimShot) -> void:
	if s.dead: return
	s.life -= 1
	if s.life <= 0:
		s.dead = true
		return
	if s.homing > 0.0:
		var t := _nearest(s.pos, rivals(s.team), 750.0, s.hit)
		if t != null:
			var turn := s.homing * DT
			s.vel = s.vel.rotated(clampf(s.vel.angle_to(t.pos - s.pos), -turn, turn))
	s.vel.y += s.drop * DT
	var steps := maxi(1, ceili(s.vel.length() * DT / 12.0))
	for k in steps:
		var d := s.vel * DT / steps
		if s.far_left > 0.0:
			var flown := minf(d.length(), s.far_left)
			s.far_left -= flown
			s.damage += s.gain * flown
		if _shot_wall(s, Vector2(d.x, 0)) or _shot_wall(s, Vector2(0, d.y)): return
		var gate := _portal_at(s.pos, 40.0)
		if gate < 0: s.ported = false
		elif not s.ported:
			var to: Dictionary = arena().portals[arena().portals[gate].to]
			s.pos = to.pos + (s.pos - arena().portals[gate].pos)
			s.ported = true
		if not s.armed and self_hits():
			# A shot starts inside its shooter. It only turns on them once it is clear.
			var body := fighters[s.owner].rect().grow(s.radius + 6.0)
			s.armed = not body.has_point(s.pos)
		for f in fighters:
			var mine: bool = f.id == s.owner and s.armed
			if not f.alive or (f.team == s.team and not mine) or f.id in s.hit: continue
			var r := f.rect()
			# Squatting ducks the top of you under level shots.
			if f.crouch: r = r.grow_side(SIDE_TOP, -r.size.y * Tuning.CROUCH_DUCK)
			if s.pos.distance_squared_to(s.pos.clamp(r.position, r.end)) > s.radius * s.radius: continue
			var guard := null if s.phase_ else _cover(f)
			if guard != null:
				s.owner = guard.id
				s.team = guard.team
				s.vel = -s.vel * Tuning.REFLECT_SPEED
				s.life = Tuning.SHOT_LIFE
				s.hit.clear()
				s.armed = false
				_ev("reflect", s.pos, {"id": guard.id})
				break
			_shot_hit(s, f)
			if s.dead: return
	if s.pos.y > arena().bounds.end.y + 300.0: s.dead = true

func _shot_wall(s: SimShot, d: Vector2) -> bool:
	s.pos += d
	for b in _blocks:
		if b.one_way or not b.rect.grow(s.radius * 0.6).has_point(s.pos): continue
		if b.has("crate"): _strike(b.crate, s.damage, s.vel.normalized())
		if s.bounce > 0:
			s.bounce -= 1
			s.damage *= 1.0 + s.bounce_dmg
			s.pos -= d
			if d.x != 0.0: s.vel.x = -s.vel.x
			else: s.vel.y = -s.vel.y
			# Each bounce loses energy, so the next arc is smaller.
			s.vel *= Tuning.BOUNCE_KEEP
			if s.bounce_home > 0.0: s.homing = maxf(s.homing, s.bounce_home)
			s.hit.clear()
			_ev("bounce", s.pos)
			return true
		s.dead = true
		_ev("shot_wall", s.pos)
		if s.explode > 0.0: _explode(s, -1)
		return true
	return false

func _shot_hit(s: SimShot, f: SimFighter) -> void:
	s.hit.append(f.id)
	var src := fighters[s.owner]
	_ev("hit", s.pos, {"id": f.id, "by": s.owner, "dir": s.vel.normalized(), "damage": s.damage})
	_hurt(f, s.damage, s.owner, "shot", s.vel.normalized() * s.knock * clampf(s.damage / Tuning.BASE.damage, 0.35, 1.6))
	if src.stats.poison > 0.0 and f.alive and f.safe_t <= 0:
		f.poison_t = _ticks(Tuning.POISON_TIME)
		f.poison_dps = minf(f.poison_dps + src.stats.poison, src.stats.poison * Tuning.POISON_STACKS)
		f.poison_src = s.owner
	_afflict(f, s.burn, s.slow, s.owner)
	# Hitting yourself earns nothing.
	if src != f:
		src.hits += 1
		if src.stats.hit_ammo > 0.0 and src.hits % 2 == 0: _give_ammo(src, int(src.stats.hit_ammo))
	if f.stats.thorns > 0.0 and src.alive and src != f:
		_hurt(src, s.damage * f.stats.thorns, f.id, "thorns")
		_afflict(src, f.stats.burn, f.stats.slow, f.id)
	if s.chain > 0: _chain(s, f)
	if s.explode > 0.0: _explode(s, f.id)
	if s.pierce > 0: s.pierce -= 1
	else: s.dead = true

func _chain(s: SimShot, first: SimFighter) -> void:
	var from := first.pos
	var done := [first.id]
	for k in s.chain:
		var t := _nearest(from, rivals(s.team), Tuning.CHAIN_RANGE, done)
		if t == null: return
		done.append(t.id)
		_ev("chain", from, {"id": s.owner, "to": t.pos})
		from = t.pos
		if _cover(t) == null:
			_hurt(t, s.damage * Tuning.CHAIN_SHARE, s.owner, "chain")
			_afflict(t, s.burn, s.slow, s.owner)

func _explode(s: SimShot, skip: int) -> void:
	_blast(s.pos, s.explode, s.damage, s.owner, skip, s.burn, s.slow, self_hits())

func _blast(at: Vector2, radius: float, damage: float, by: int, skip: int, burn: float, slow: float, self_too := false) -> void:
	_ev("explode", at, {"radius": radius})
	for c in crates:
		var near: float = at.distance_to(at.clamp(c.rect().position, c.rect().end))
		if near < radius: _strike(c, damage * 1.5, (c.pos - at).normalized())
	var caught: Array = rivals(fighters[by].team)
	if self_too and fighters[by].alive: caught.append(fighters[by])
	for f in caught:
		var r: Rect2 = f.rect()
		var d: float = at.distance_to(at.clamp(r.position, r.end))
		if f.id == skip or d > radius or _cover(f) != null: continue
		_hurt(f, damage * lerpf(0.7, 0.3, d / radius), by, "explode", (f.pos - at).normalized() * 500.0)
		_afflict(f, burn, slow, by)

## Scorch and slow ride along with every kind of hit: shots, chains, blasts, zaps and thorns.
func _afflict(f: SimFighter, burn: float, slow: float, by: int) -> void:
	if not f.alive or f.safe_t > 0: return
	if burn > 0.0:
		f.burn_t = _ticks(Tuning.BURN_TIME)
		f.burn_dps = maxf(f.burn_dps, burn)
		f.burn_src = by
	if slow > 0.0: f.slow_t = maxi(f.slow_t, _ticks(slow))

func _nearest(from: Vector2, list: Array, reach: float, skip: Array) -> SimFighter:
	var best: SimFighter = null
	for f in list:
		var d: float = f.pos.distance_to(from)
		if d < reach and not (f.id in skip):
			reach = d
			best = f
	return best

func _heal(f: SimFighter, amount: float, quiet := false) -> void:
	var cap: float = f.stats.overheal
	if not f.alive or (f.hp >= f.stats.max_hp and f.shield >= cap): return
	var extra: float = f.hp + amount - f.stats.max_hp
	f.hp = minf(f.stats.max_hp, f.hp + amount)
	if extra > 0.0 and f.shield < cap: f.shield = minf(cap, f.shield + extra)
	if not quiet: _ev("heal", f.pos, {"id": f.id, "amount": amount})

func _hurt(f: SimFighter, amount: float, src: int, kind: String, push := Vector2.ZERO) -> void:
	if not f.alive or phase != Phase.FIGHT: return
	if f.safe_t > 0 and kind in ["shot", "explode", "chain"]: return
	f.vel += push * (1.0 - f.stats.knock_resist)
	if push != Vector2.ZERO and f.grounded and f.stats.knock_resist < 0.5:
		f.vel.y = minf(f.vel.y, -Tuning.HIT_POP)
	if push != Vector2.ZERO: f.vel = f.vel.limit_length(2000.0)
	if src >= 0 and kind in ["shot", "explode", "chain"]:
		var from := fighters[src].stats
		amount *= (1.0 + (from.vs_burn if f.burn_t > 0 else 0.0)) * (1.0 + (from.vs_slow if f.slow_t > 0 else 0.0))
	var soaked := 0.0
	var through: bool = kind == "shot" and src >= 0 and fighters[src].stats.ignore_shield > 0.0
	if f.shield > 0.0 and kind != "fray" and kind != "fall" and not through:
		var soak := minf(f.shield, amount)
		f.shield -= soak
		soaked = soak
		amount -= soak
	var dealt := minf(amount, f.hp)
	_ev("damage", f.pos, {"id": f.id, "by": src, "amount": amount + soaked, "kind": kind})
	f.hp -= amount
	if not kind in ["burn", "poison", "fray"]: f.hurt_t = 12
	if src >= 0 and src != f.id:
		f.last_hit_by = src
		f.hit_t = Tuning.CREDIT
		var by := fighters[src]
		if by.stats.lifesteal > 0.0 and by.alive: _heal(by, dealt * by.stats.lifesteal, true)
	if f.hp > 0.0: return
	f.hp = 0.0
	f.alive = false
	f.block_t = 0
	if f.last_hit_by >= 0 and f.last_hit_by != f.id: fighters[f.last_hit_by].kills += 1
	_ev("burst", f.pos, {"id": f.id, "by": f.last_hit_by, "dir": push.normalized()})
	for o in rivals(f.team):
		if o.stats.scrap_heal > 0.0: _heal(o, o.stats.scrap_heal)
	if f.burn_t > 0 and f.burn_src >= 0:
		var lit := fighters[f.burn_src]
		if lit.stats.burn_burst > 0.0:
			_blast(f.pos, Tuning.BURST_RADIUS, lit.stats.burn_burst, lit.id, f.id, lit.stats.burn, lit.stats.slow)

func _step_status(f: SimFighter) -> void:
	if f.hurt_t > 0: f.hurt_t -= 1
	if f.safe_t > 0: f.safe_t -= 1
	if f.hit_t > 0: f.hit_t -= 1
	if f.slow_t > 0: f.slow_t -= 1
	for k in f.buffs:
		if f.buffs[k] > 0: f.buffs[k] -= 1
	if phase != Phase.FIGHT: return
	if f.stats.regen > 0.0: _heal(f, f.stats.regen * DT, true)
	if f.stats.ally_regen > 0.0:
		for o in teammates(f).slice(1):
			if o.pos.distance_to(f.pos) < Tuning.ALLY_RANGE: _heal(o, f.stats.ally_regen * DT, true)
	if f.burn_t > 0:
		f.burn_t -= 1
		_hurt(f, f.burn_dps * DT, f.burn_src, "burn")
		if f.burn_t == 0: f.burn_dps = 0.0
	if f.poison_t > 0 and f.alive:
		f.poison_t -= 1
		_hurt(f, f.poison_dps * DT, f.poison_src, "poison")
		if f.poison_t == 0: f.poison_dps = 0.0

func _step_fray() -> void:
	var over := phase_t * DT - Tuning.FRAY_AFTER
	if over < 0.0: return
	if phase_t == roundi(Tuning.FRAY_AFTER * 60.0): _ev("fray_start", Vector2.ZERO)
	for f in fighters:
		_hurt(f, f.stats.max_hp * Tuning.FRAY_RATE * (1.0 + over * 0.1) * DT, -1, "fray")

# --- Loose blocks ------------------------------------------------------------

func _load_crates() -> void:
	crates.clear()
	fades = []
	fades.resize(arena().blocks.size())
	fades.fill(0)
	for d in arena().get("crates", []):
		var c := SimCrate.new()
		c.id = next_id
		next_id += 1
		c.half = d.rect.size * 0.5
		c.pos = d.rect.position + c.half
		c.hung = d.hung
		c.anchor = 60.0
		crates.append(c)
	_index()

func _index() -> void:
	if arena_idx < 0: return
	_blocks = []
	var fixed: Array = arena().blocks
	for i in fixed.size():
		# A vanished platform is simply not there.
		if i >= fades.size() or fades[i] <= Tuning.FADE_WARN: _blocks.append(fixed[i])
	for c in crates:
		# One in mid-fall is no longer the upright box it was, so nothing bumps into it.
		if c.tip == 0: _blocks.append({"rect": c.rect(), "one_way": false, "crate": c})

## Landing starts a platform's clock. It flickers, then it is gone for the rest of the fight.
func _step_fades() -> void:
	var fixed: Array = arena().blocks
	for i in fades.size():
		if fades[i] > 0:
			if fades[i] <= Tuning.FADE_WARN: fades[i] += 1
		elif fixed[i].get("fades", false) and phase == Phase.FIGHT and phase_t > Tuning.FADE_GRACE:
			for f in fighters:
				if f.alive and f.grounded and absf(f.pos.y + f.half.y - fixed[i].rect.position.y) < 2.0 and f.pos.x + f.half.x > fixed[i].rect.position.x and f.pos.x - f.half.x < fixed[i].rect.end.x:
					fades[i] = 1
					_ev("crate_drop", fixed[i].rect.get_center())
					break

## A shot or blast shoves a loose block, or wears through a hung one's cable.
func _strike(c: SimCrate, damage: float, dir: Vector2) -> void:
	if c.hung:
		c.anchor -= damage
		if c.anchor > 0.0: return
		c.hung = false
		_ev("crate_drop", c.pos)
	c.vel += dir * damage * Tuning.CRATE_PUSH / c.mass()
	if c.tall() and c.tip == 0:
		c.lean += damage
		if dir.x != 0.0: c.tip_dir = signf(dir.x)
		if c.lean >= Tuning.TOPPLE_DAMAGE: _topple(c, signf(dir.x), Tuning.TOPPLE_SHOT * damage / Tuning.BASE.damage)

func _topple(c: SimCrate, dir: float, push: float) -> void:
	c.tip = 1
	c.angle = 0.02
	c.spin = clampf(push, 0.4, 3.0)
	c.bounced = false
	c.tip_dir = dir if dir != 0.0 else 1.0
	c.struck = []
	_ev("crate_drop", c.pos)

func _step_crate(c: SimCrate) -> void:
	if c.hung: return
	if c.tip > 0:
		_step_topple(c)
		return
	c.vel.y = minf(c.vel.y + Tuning.GRAVITY * DT, Tuning.MAX_FALL)
	c.vel.x = move_toward(c.vel.x, 0.0, (Tuning.CRATE_FRICTION if c.grounded else 60.0) * DT)
	var others: Array = arena().blocks.duplicate()
	for o in crates:
		if o != c and o.tip == 0: others.append({"rect": o.rect(), "one_way": false, "crate": o})
	var moving := c.vel    # before walls and floors stop it
	c.pos.x += c.vel.x * DT
	for b in others:
		if b.one_way or not b.rect.intersects(c.rect().grow_individual(0, -0.5, 0, -0.5)): continue
		c.pos.x = b.rect.position.x - c.half.x if c.pos.x < b.rect.get_center().x else b.rect.end.x + c.half.x
		if b.has("crate") and not b.crate.hung: b.crate.vel.x = c.vel.x * 0.35
		c.vel.x = 0.0
	var bottom := c.pos.y + c.half.y
	var fall := c.vel.y
	c.pos.y += c.vel.y * DT
	c.grounded = false
	for b in others:
		if not b.rect.intersects(c.rect().grow_individual(-0.5, 0, -0.5, 0)): continue
		if b.one_way and (c.vel.y < 0.0 or bottom > b.rect.position.y + 0.5): continue
		if c.vel.y >= 0.0:
			c.pos.y = b.rect.position.y - c.half.y
			c.grounded = true
		else: c.pos.y = b.rect.end.y + c.half.y
		c.vel.y = 0.0
	if c.grounded and fall > 500.0: _ev("crate_land", c.pos + Vector2(0, c.half.y))
	_slip(c, others)
	# A moving block hurts whoever it runs into, harder the faster it goes. Then they are pushed clear.
	for f in fighters:
		if not f.alive or not f.rect().grow(-1.0).intersects(c.rect()): continue
		var into: Vector2 = f.pos - c.pos
		var speed := 0.0
		if moving.y > 0.0 and into.y > 0.0: speed = moving.y
		if signf(moving.x) == signf(into.x): speed = maxf(speed, absf(moving.x))
		if speed > Tuning.CRATE_HURT_SPEED: _hurt(f, minf(Tuning.CRATE_HURT_MAX, speed * Tuning.CRATE_HURT), -1, "crush")
		var side := -1.0 if f.pos.x < c.pos.x else 1.0
		f.pos.x = c.pos.x + side * (c.half.x + f.half.x + 0.5)
		f.vel.x = side * 250.0

## A block whose middle hangs past whatever holds it up slides off the edge.
func _slip(c: SimCrate, others: Array) -> void:
	if not c.grounded: return
	var under := c.pos.y + c.half.y
	var lo := INF
	var hi := -INF
	for b in others:
		if absf(b.rect.position.y - under) > 1.0 or b.rect.end.x <= c.pos.x - c.half.x or b.rect.position.x >= c.pos.x + c.half.x: continue
		lo = minf(lo, b.rect.position.x)
		hi = maxf(hi, b.rect.end.x)
	if c.pos.x < lo: c.vel.x = -Tuning.CRATE_SLIP
	elif c.pos.x > hi: c.vel.x = Tuning.CRATE_SLIP

## A tall block going over, about its bottom corner: slow at first, then faster as its weight
## gets out over the edge. It hits people on the way, knocks the next one down like a domino,
## bounces once if it lands hard, and ends up lying flat.
func _step_topple(c: SimCrate) -> void:
	c.tip += 1
	c.spin += 0.9 * Tuning.GRAVITY / (c.half.y * 2.0) * sin(c.angle + 0.05) * DT
	c.angle = maxf(0.0, c.angle + c.spin * DT)
	var pivot := c.pos + Vector2(c.tip_dir * c.half.x, c.half.y)
	var up := Vector2(c.tip_dir * sin(c.angle), -cos(c.angle))
	for k in range(1, 5):
		var at := pivot + up * c.half.y * 2.0 * k / 4.0 - Vector2(c.tip_dir * c.half.x * cos(c.angle), 0)
		for f in fighters:
			if c.spin > 1.0 and f.alive and not f.id in c.struck and f.rect().grow(c.half.x).has_point(at):
				c.struck.append(f.id)
				# The far end moves fastest, so it hits hardest.
				var force := clampf(c.spin * k / 4.0 / 3.0, 0.3, 1.0)
				_hurt(f, Tuning.TOPPLE_HIT * force, -1, "crush", Vector2(c.tip_dir * 450.0, -150.0) * force)
		for o in crates:
			if o != c and not o.hung and o.tip == 0 and o.rect().has_point(at):
				if o.tall():
					_topple(o, c.tip_dir, c.spin * 0.7)
					c.spin *= 0.6
				elif absf(o.vel.x) < 1.0:
					o.vel = Vector2(c.tip_dir * (90.0 + c.spin * 80.0), -c.spin * 60.0) / sqrt(o.mass())
					c.spin *= 0.85
	if c.angle < PI * 0.5: return
	if not c.bounced and c.spin > 2.5:
		c.bounced = true
		c.angle = PI * 0.5
		c.spin *= -0.22
		_ev("crate_land", pivot + Vector2(c.tip_dir * c.half.y, 0))
		return
	# Lie down, resting on top of anything already there.
	var flat := Vector2(c.half.y, c.half.x)
	var at := Vector2(pivot.x + c.tip_dir * flat.x, pivot.y - flat.y)
	var solids: Array = arena().blocks.filter(func(b): return not b.one_way).map(func(b): return b.rect)
	for o in crates:
		if o != c: solids.append(o.rect())
	for pass_ in 4:
		for r in solids:
			if r.intersects(Rect2(at - flat, flat * 2.0).grow(-1.0)): at.y = r.position.y - flat.y
	c.half = flat
	c.pos = at
	c.tip = 0
	c.lean = 0.0
	c.vel = Vector2.ZERO
	_ev("crate_land", c.pos + Vector2(0, c.half.y))
	for f in fighters:
		if f.alive and f.rect().grow(-1.0).intersects(c.rect()): f.pos.y = c.pos.y - c.half.y - f.half.y - 0.5

# --- Sandbox -----------------------------------------------------------------

## Practice never ends: whoever bursts comes back, and the player (fighter 0) heals up.
func _step_sandbox() -> void:
	for f in fighters:
		if f.alive: continue
		f.down_t += 1
		if f.down_t >= Tuning.RESPAWN: _spawn(f, arena().spawns[f.id])
	_heal(fighters[0], 15.0 * DT, true)

# --- Power-ups ---------------------------------------------------------------

func _step_pickups() -> void:
	var every: int = Tuning.PICKUP_EVERY[config.powerups]
	var spots: Array = arena().powerups
	if every > 0 and spots.size() > 0:
		pickup_t += 1
		if pickup_t >= every:
			pickup_t = 0
			var used := pickups.map(func(p): return p.spot)
			var free: Array = range(spots.size()).filter(func(n): return not (n in used))
			if free.size() > 0:
				var p := SimPickup.new()
				p.id = next_id
				next_id += 1
				p.spot = free[randi_to(free.size())]
				p.pos = spots[p.spot]
				p.kind = Tuning.PICKUP_KINDS[randi_to(Tuning.PICKUP_KINDS.size())]
				pickups.append(p)
				_ev("pickup_spawn", p.pos, {"kind": p.kind})
	for p in pickups:
		p.life -= 1
		for f in fighters:
			if p.life <= 0 or not f.alive or not f.rect().grow(22.0).has_point(p.pos): continue
			p.life = 0
			match p.kind:
				"heal": _heal(f, Tuning.PICKUP_HEAL)
				"shield": f.shield = maxf(f.shield, Tuning.PICKUP_SHIELD)
				"jump":
					f.buffs.jump = Tuning.BUFF_TIME
					f.jumps_left += 1          # usable at once, even in mid-air
				_: f.buffs[p.kind] = Tuning.BUFF_TIME
			_ev("pickup", p.pos, {"id": f.id, "kind": p.kind})
	pickups = pickups.filter(func(p): return p.life > 0)

# --- Results -----------------------------------------------------------------

## Finishing order: one entry per fighter, place 1 is best, equal round wins share a place.
func standings() -> Array:
	var out := []
	for f in fighters:
		var place := 1
		var seen := {}
		for o in fighters:
			if o.team != f.team and o.wins > f.wins and not seen.has(o.team):
				seen[o.team] = true
				place += 1
		out.append({"id": f.id, "team": f.team, "place": place, "wins": f.wins, "kills": f.kills})
	return out
