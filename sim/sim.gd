class_name Sim extends SimBase
## The whole game as plain data. No nodes, no engine input, no global randomness.
## Same config and same input frames give the same match.
enum Phase { PICK, COUNTDOWN, FIGHT, ROUND_END, MATCH_END }
const DT := Tuning.TICK

var config: Dictionary
var fighters: Array[SimFighter] = []
var shots: Array[SimShot] = []
var pickups: Array[SimPickup] = []
var zones: Array[SimZone] = []
var crates: Array[SimCrate] = []
var fades: Array = []          # per block: 0 untouched, else ticks since someone landed on it
var _blocks: Array = []        # fixed blocks plus the crates where they are now; rebuilt each tick
var ground_t := 0              # ticks the map's moving parts have been going
var cuts: Array = []           # per block: 0, or the tick its ropes gave way
var worn: Array = []           # per block: damage its ropes have taken
var guns: Array = []           # per cannon: where it points
var balls: Array = []          # cannonballs in the air: [place, velocity]
var kept: Array = []           # per power-up that is always there: ticks until it is back, 0 while it is
var gifts: Array = []          # per gift on the map: ticks until it is there again, 0 while it is
var bubbles: Array = []        # air bubbles: [spot, ticks left, ticks since it came up]. Below zero it is waiting to come up
var shark := {}                # pos, vel, way it patrols, prey (fighter or -1), turn and bite (ticks left), heard. Empty where there is none
var _curves: Array = []        # curved ground as columns, for bots
var _rounds: Array = []        # and where it is right now
var _fixed: Array = []         # the fixed blocks that are there right now, leaving out vanished ones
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
	return ["config", "fighters", "shots", "pickups", "zones", "events", "crates", "_blocks", "_fixed", "_curves", "_rounds"]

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
		shots.map(func(o): return o.snap()), pickups.map(func(o): return o.snap()), crates.map(func(o): return o.snap()), zones.map(func(o): return o.snap())]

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
	zones.clear()
	for a in s[5]:
		var o := SimZone.new(); o.restore(a); zones.append(o)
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

func top_down() -> bool: return arena().get("top_down", false)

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

## The movement and shot numbers in use: Fray's own, or the ones measured from ROUNDS.
func feel() -> Dictionary: return Tuning.FEELS.get(config.get("tweaks", {}).get("feel", "default"), Tuning.FEELS.default)

func _recompute(f: SimFighter) -> void:
	var s := Tuning.BASE.duplicate()
	for k in ["speed", "jump", "shot_speed"]: s[k] = feel()[k]
	s.jumps = float(config.jumps)
	var sources: Array = [config.classes[f.class_id]]
	for c in f.cards: sources.append(config.patches[c])
	if f.borrowed != "": sources.append(config.patches[f.borrowed])
	for src in sources:
		for k in src.get("add", {}):
			s[k] = (1.0 + s[k]) * (1.0 + src.add[k]) - 1.0 if k in Tuning.COMPOUNDING else s[k] + src.add[k]
	for src in sources:
		for k in src.get("mul", {}): s[k] *= src.mul[k]
	# The sliders in the settings. Jumps rise with the square of their speed, and so do shots: gravity on a shot is
	# scaled to match, so a faster one flies the same path and only the distance slider changes how far that goes.
	var tweaks: Dictionary = config.get("tweaks", {})
	var quick: float = tweaks.get("shot_speed", 1.0)
	s.speed *= tweaks.get("speed", 1.0)
	s.jump *= sqrt(tweaks.get("jump", 1.0))
	s.shot_speed *= quick
	s.range *= tweaks.get("shot_far", 1.0) / (quick * quick)
	var h: float = config.players[f.id].get("handicap", 100) / 100.0
	s.max_hp *= h
	s.damage *= h
	for k in Tuning.SHARES: s[k] *= s.damage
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
			# With people to rate the level it waits longer, but not once they are all done.
			var done := frames.any(func(i): return i.buttons & SimInput.DONE != 0)
			if phase_t >= (Tuning.ROUND_END if done or not full_round else config.get("round_end", Tuning.ROUND_END)): _after_round()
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
	_step_ground()
	# Loose blocks need to know where the ground is now, not where it was.
	if not crates.is_empty() and arena().blocks.any(func(b): return b.has("move")): _index()
	_step_bubbles()
	crates = crates.filter(func(c): return not c.broken)
	for c in crates: _step_crate(c)
	for c in crates:
		if c.gone == 0 and c.pos.y >= arena().bounds.end.y + 300.0 and arena().get("restock", 0.0) > 0.0:
			_stand(c)
			c.pos.y = arena().bounds.end.y + 3000.0
			c.gone = _ticks(arena().restock * (0.6 + 0.8 * rand()))
	crates = crates.filter(func(c): return c.gone > 0 or c.pos.y < arena().bounds.end.y + 300.0)
	_index()
	for f in fighters:
		if f.alive:
			_move(f, Powers.orders(f, frames[f.id]))
			_gadgets(f)
	for f in fighters:
		if f.alive: _act(f, Powers.orders(f, frames[f.id]))
	for s in shots: _step_shot(s)
	shots = shots.filter(func(s): return not s.dead)
	if phase == Phase.FIGHT:
		for z in zones.duplicate(): Powers.step_zone(self, z)
		zones = zones.filter(func(z): return z.life > 0)
	for f in fighters:
		if f.alive: _step_status(f)
	_step_shark()

# --- Rounds ------------------------------------------------------------------

func _start_round() -> void:
	round_no += 1
	round_winner = -1
	shots.clear()
	zones.clear()
	pickups.clear()
	pickup_t = 0
	var n: int = config.arenas.size()
	if config.get("arena", -1) >= 0:
		arena_idx = config.arena
	elif arena_idx >= 0 and not full_round and not config.get("sandbox", false):
		pass      # nobody has won the point yet (BO2, or a draw): the same map again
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
	elif duel():
		var pair := _facing(spots)
		spots = pair if randi_to(2) == 0 else [pair[1], pair[0]]
	elif not config.get("sandbox", false):
		for i in range(spots.size() - 1, 0, -1):
			var j := randi_to(i + 1)
			var t = spots[i]; spots[i] = spots[j]; spots[j] = t
	for k in order.size(): _spawn(fighters[order[k]], spots[k % spots.size()])
	_set_phase(Phase.FIGHT if config.get("sandbox", false) else Phase.COUNTDOWN)
	_ev("round_start", Vector2.ZERO, {"round": round_no})

## Two players and nobody else.
func duel() -> bool:
	return fighters.size() == 2 and not is_teams() and not config.get("sandbox", false)

## A fair pair of starts for a duel: level with each other and the same way out from the middle, at random if several are.
func _facing(spots: Array) -> Array:
	var mid: float = arena().bounds.get_center().x
	var fair := []
	var best := [spots[0], spots[-1]]
	var least := INF
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			var a: Vector2 = spots[i]
			var b: Vector2 = spots[j]
			var off := absf(a.y - b.y) + absf(a.x + b.x - 2.0 * mid)
			# Side by side in the middle is even, but no way to begin.
			if absf(a.x - b.x) < 1000.0: off += 2000.0
			if off < least:
				least = off
				best = [a, b]
			if off < 60.0: fair.append([a, b])
	return best if fair.is_empty() else fair[randi_to(fair.size())]

func _spawn(f: SimFighter, at: Vector2) -> void:
	f.borrowed = ""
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
	f.breath = Tuning.BREATH
	f.poison_dps = 0.0
	f.grounded = false
	f.crouch = false
	f.jump_cut = false
	f.hanging = false
	f.grip = Tuning.GRIP
	for k in ["wall", "wall_side", "wall_t", "coyote", "jump_buf", "wall_lock", "drop_t", "fire_t", "reload_t", "block_t",
			"block_cd", "hurt_t", "safe_t", "burn_t", "slow_t", "port_t", "down_t", "hit_t",
			"poison_t", "carry", "tap_way", "tap_last", "tap_t", "dash_t", "dash_cd", "back_t",
			"burst_n", "burst_t", "echo_t", "charge_t", "daze_t", "daze_rest", "mute_t", "drive_t", "brawl_t", "rush_t", "still_t",
			"vent_t", "debt_t", "hazard_t", "snag_t"]:
		f.set(k, 0)
	f.buffs = {"damage": 0, "rapid": 0, "chain": 0, "jump": 0}
	f.debt = 0.0
	f.loaded = false
	f.rebooted = false
	f.round_ = -1
	f.back_on = -1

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
	zones.clear()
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
	# In a duel each has the screen to themselves, so if both pick they take turns.
	if duel() and fighters[0].stage == 1 and fighters[1].stage == 1: fighters[1].stage = 4
	_ev("pick_start", Vector2.ZERO)

func _deal(f: SimFighter) -> Array:
	var rival_count := fighters.filter(func(o): return o.team != f.team).size()
	var lean: Dictionary = config.classes[f.class_id].get("lean", {})
	var pool := []
	var linked := []
	var weights := []
	# Ranked: the same odds for everyone, whatever their class, build, rating or score.
	var fair: bool = config.get("fair", false)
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
		if fair:
			weights.append(float(c.get("weight", 10)) * Tuning.RARITY_WEIGHT.get(c.get("rarity", "common"), 1.0))
			continue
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
	if not fair and f.cards.size() > 0 and linked.size() > 0 and not out.any(func(id): return id in linked):
		out[randi_to(out.size())] = linked[randi_to(linked.size())]
	return out

## -1 to 1: how much this fighter's hands should lean to strong patches.
func _favour(f: SimFighter) -> float:
	if config.get("fair", false): return 0.0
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
	if waiting: return
	for f in fighters:
		if f.stage != 4: continue
		f.stage = 1
		phase_t = 0          # a press left over from the other player's turn does nothing
		return
	_start_round()

func _take(picker: SimFighter, receiver: SimFighter) -> void:
	var id: String = picker.hand[picker.cursor]
	receiver.cards.append(id)
	picker.stage = 3
	_recompute(receiver)
	_ev("pick", Vector2.ZERO, {"id": picker.id, "to": receiver.id, "card": id})

# --- Movement ----------------------------------------------------------------

func _move(f: SimFighter, i: SimInput) -> void:
	if f.back_t > 0:
		_fly_back(f)
		return
	if top_down():
		_walk(f, i)
		return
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

	var top: float = s.speed * (Tuning.SLOW_FACTOR if f.slow_t > 0 else 1.0) * Powers.pace(self, f, x)
	if f.crouch: top *= Tuning.CROUCH_SPEED
	var way := feel()
	var accel: float = way.accel if f.grounded else way.air_accel
	if x * f.vel.x < 0.0: accel = maxf(accel, way.turn)
	if f.wall_lock > 0: accel *= 0.15
	var drag: float = way.friction if f.grounded else Tuning.AIR_FRICTION
	# The Dolphin is quick and slithery: slower to get going, turn and stop on the ground.
	if f.class_id == "mitten" and f.grounded:
		accel = maxf(accel * Tuning.SLIP_ACCEL, Tuning.SLIP_LEAST)
		drag = Tuning.SLIP_FRICTION
	if f.grounded and arena().get("slippery", false):
		accel *= Tuning.WET_ACCEL
		drag = minf(drag, Tuning.WET_FRICTION)
	if f.snag_t > 0: top *= Tuning.HEDGE_SLOW
	var sea: bool = arena().get("underwater", false)
	if sea:
		top *= Tuning.WATER_PACE
		accel *= Tuning.WATER_ACCEL
		if not f.grounded: drag = Tuning.WATER_DRAG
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
		f.vel.y *= way.cut
		f.jump_cut = false
	if f.vel.y >= 0.0: f.jump_cut = false

	var fast := down and not f.grounded
	# The Kitsune drifts down while holding up or jump.
	var glide: bool = f.class_id == "cosy" and (i.my < -70 or held) and f.vel.y > 0.0 and f.wall == 0
	var pull: float = Tuning.GLIDE_GRAVITY if glide else Tuning.FAST_FALL_GRAVITY if fast else way.fall if f.vel.y > 0.0 else 1.0
	var most: float = (Tuning.WATER_DIVE if fast else Tuning.WATER_FALL) if sea else Tuning.FAST_FALL if fast else way.max_fall
	f.vel.y = minf(f.vel.y + way.gravity * _pull() * pull * DT, Tuning.GLIDE_FALL if glide else most)
	if f.class_id == "pincushion": _dash(f, i, x, top)
	if f.charge_t > 0:
		f.charge_t -= 1
		f.vel = f.charge_to * Powers.CHARGE_SPEED * (1.0 if f.charge_t > 0 else 0.4)
	f.hanging = f.wall != 0 and x * f.wall > 0.0 and not fast and f.vel.y >= 0.0
	if f.hanging:
		if f.grip > 0:
			f.grip -= 1
			f.vel.y = move_toward(f.vel.y, 0.0, Tuning.GRIP_CATCH * DT)
		else: f.vel.y = minf(f.vel.y, Tuning.WALL_SLIDE)
	if f.snag_t > 0: f.vel.y = minf(f.vel.y, 200.0)
	f.vel = f.vel.limit_length(Tuning.MAX_SPEED)
	_collide(f)
	_check_fall(f)

func _jump(f: SimFighter, vy: float, ev: String) -> void:
	f.vel.y = vy * (Tuning.WATER_JUMP if arena().get("underwater", false) else 1.0)
	f.jump_buf = 0
	f.coyote = 0
	f.jump_cut = true
	f.grounded = false
	_ev(ev, f.pos + Vector2(0, f.half.y), {"id": f.id})

func _on_one_way(f: SimFighter) -> bool:
	if f.round_ >= 0: return arena().rounds[f.round_].one_way
	var r := f.rect()
	r.position.y += 3.0
	var on := false
	for b in _blocks:
		if b.rect.intersects(r):
			if not b.one_way: return false
			on = true
	return on

## How high the ground is where a staircase is walked as a slope, INF anywhere else.
func _hill(x: float) -> float:
	for s in arena().get("slopes", []):
		# It runs on a little over the flat ground at either end, so nobody trips on the last edge.
		if x > s[0].x - 60.0 and x < s[1].x + 60.0: return lerpf(s[0].y, s[1].y, clampf((x - s[0].x) / (s[1].x - s[0].x), 0.0, 1.0))
	return INF

func _collide(f: SimFighter) -> void:
	var blocks := _solid_to(f)
	var was_grounded := f.grounded
	var fall := f.vel.y
	var old_x := f.pos.x
	f.pos.x += (f.vel.x + f.carry) * DT
	# On a slope only the slope counts, not the steps beneath it.
	var hill := _hill(f.pos.x)
	if hill < INF: blocks = blocks.filter(func(b): return b.one_way)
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
	f.carry = _wind()
	f.pos.y += f.vel.y * DT
	f.grounded = false
	for b in blocks:
		if not b.rect.intersects(f.rect().grow_individual(-0.1, 0, -0.1, 0)): continue
		if b.one_way and (f.vel.y < 0.0 or f.drop_t > 0 or old_bottom > b.rect.position.y + 0.5 + b.get("rise", 0.0)): continue
		if f.vel.y >= 0.0 and (b.one_way or f.pos.y < b.rect.get_center().y):
			f.pos.y = b.rect.position.y - f.half.y
			f.carry = b.get("belt", 0.0)
			f.grounded = true
		else:
			var under: float = b.rect.end.y + f.half.y
			# A loose block on your head never presses you into the floor: it pushes you out sideways instead.
			if b.has("crate") and _fixed.any(func(w): return not w.one_way and w.rect.intersects(Rect2(Vector2(f.pos.x, under) - f.half, f.half * 2.0).grow(-0.1))): continue
			f.pos.y = under
		f.vel.y = 0.0
	_collide_rounds(f, Vector2(old_x, old_bottom), was_grounded)
	if hill < INF:
		var gap := hill - (f.pos.y + f.half.y)
		# Feet follow it down as well as up, unless you jump.
		if gap <= 0.0 or was_grounded and f.vel.y >= 0.0 and gap < 30.0:
			f.pos.y = hill - f.half.y
			if f.vel.y >= 0.0:
				f.vel.y = 0.0
				f.grounded = true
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

## Blocks that stop this fighter. Whoever a hedge has caught can wade through it, and whoever is on a slope has nothing
## to do with what fills it.
func _solid_to(f: SimFighter) -> Array:
	for o in _rounds:
		if o.has("slope") and absf(f.pos.x - o.pos.x) < o.span + 60.0 and f.pos.y + f.half.y < Ground.top_at(o, f.pos.x) + 70.0:
			return _blocks.filter(func(b): return not b.get("hull", false))
	return _blocks if f.snag_t == 0 else _blocks.filter(func(b): return not b.get("closes", false))

## Curved ground: feet follow it, and the steep sides throw you off.
func _collide_rounds(f: SimFighter, old_feet: Vector2, was_grounded: bool) -> void:
	f.round_ = -1
	var all: Array = _rounds
	for n in all.size():
		var o: Dictionary = all[n]
		var feet := f.pos.y + f.half.y
		if absf(f.pos.x - o.pos.x) <= o.span and f.vel.y >= 0.0:
			# Coming up from underneath, or dropping through.
			if o.one_way and (f.drop_t > 0 or old_feet.y > Ground.top_at(o, old_feet.x) + 6.0): continue
			var top := Ground.top_at(o, f.pos.x)
			if feet < top - (Tuning.ROUND_STICK if was_grounded and not f.grounded else 0.0): continue
			f.pos.y = top - f.half.y
			f.vel.y = 0.0
			f.grounded = true
			f.round_ = n
			# A rolling one carries you along.
			f.carry = Ground.roll_speed(o, ground_t) * (o.pos.y - top) / o.radius if phase == Phase.FIGHT and not o.has("slope") else 0.0
		elif not o.one_way:
			var r := f.rect()
			var near: Vector2 = Vector2(f.pos.x, feet) if absf(f.pos.x - o.pos.x) <= o.span else o.pos.clamp(r.position, r.end)
			var out: Vector2 = near - o.pos
			if out.length() >= o.radius or out == Vector2.ZERO: continue
			var way := out.normalized()
			f.pos += way * (o.radius - out.length())
			f.vel -= way * minf(0.0, f.vel.dot(way))

## Seen from above: walk any way you like. Jump is a short lunge.
func _walk(f: SimFighter, i: SimInput) -> void:
	var s := f.stats
	var to := Vector2(i.mx, i.my) / 127.0
	if to.length() < 0.2: to = Vector2.ZERO
	to = to.limit_length(1.0)
	var way := feel()
	var top: float = s.speed * (Tuning.SLOW_FACTOR if f.slow_t > 0 else 1.0) * Powers.pace(self, f, to.x) * (Tuning.HEDGE_SLOW if f.snag_t > 0 else 1.0)
	var rate: float = way.friction if to == Vector2.ZERO else maxf(way.accel, way.turn)
	if f.hurt_t > 0 or f.vel.length() > top + 1.0: rate = Tuning.HURT_FRICTION
	f.vel = f.vel.move_toward(to * top, rate * DT)
	f.dash_cd = maxi(0, f.dash_cd - 1)
	if i.buttons & ~f.prev_buttons & (SimInput.JUMP | SimInput.DASH) and f.dash_cd == 0:
		f.lunge = to.normalized() if to != Vector2.ZERO else f.aim
		f.dash_t = Tuning.LUNGE_TICKS
		f.dash_cd = Tuning.LUNGE_REST
		_ev("dash", f.pos, {"id": f.id})
	if f.dash_t > 0:
		f.dash_t -= 1
		f.vel = f.lunge * (Tuning.LUNGE_SPEED if f.dash_t > 0 else top)
	if f.charge_t > 0:
		f.charge_t -= 1
		f.vel = f.charge_to * Powers.CHARGE_SPEED * (1.0 if f.charge_t > 0 else 0.4)
	f.vel = f.vel.limit_length(Tuning.MAX_SPEED)
	f.crouch = false
	f.grounded = true
	f.jumps_left = int(s.jumps)
	var step := (f.vel + Vector2(f.carry, 0)) * DT
	f.carry = 0.0
	for axis in 2:
		f.pos[axis] += step[axis]
		for b in _solid_to(f):
			if b.one_way or not b.rect.intersects(f.rect().grow(-0.1)): continue
			var low: bool = f.pos[axis] < b.rect.get_center()[axis]
			f.pos[axis] = b.rect.position[axis] - f.half[axis] if low else b.rect.end[axis] + f.half[axis]
			f.vel[axis] = 0.0

## Double tap left or right: a short, level burst. It works in the air too.
func _dash(f: SimFighter, i: SimInput, x: float, top: float) -> void:
	var way := 0 if absf(x) < 0.5 else int(signf(x))
	f.tap_t = maxi(0, f.tap_t - 1)
	f.dash_cd = maxi(0, f.dash_cd - 1)
	if i.buttons & (SimInput.PAD | SimInput.DASH):
		# A button: dash the way the stick is held, or the way you are aiming.
		if i.buttons & ~f.prev_buttons & SimInput.DASH and f.dash_cd == 0:
			f.tap_last = way if way != 0 else (-1 if i.aim_dir().x < 0.0 else 1)
			f.dash_t = Tuning.DASH_TICKS
			f.dash_cd = Tuning.DASH_COOLDOWN
			_ev("dash", f.pos, {"id": f.id})
	elif way != 0 and way != f.tap_way:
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
	if f.back_t > 0: return
	var r := f.rect()
	for s in arena().get("springs", []):
		if f.vel.y < 0.0 or not r.intersects(Rect2(s.pos + Vector2(-45, -20), Vector2(90, 24))): continue
		f.vel = Vector2(f.vel.x if s.launch.x == 0.0 else s.launch.x, s.launch.y * sqrt(feel().gravity / Tuning.GRAVITY))    # as high whatever the gravity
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

## Past the side of the map, or below every floor on it: nothing left to land on.
func off_edge(f: SimFighter) -> bool:
	var b: Rect2 = arena().bounds
	return f.pos.x < b.position.x or f.pos.x > b.end.x or f.pos.y > edge_floor()

## The height below which there is nothing left to land on.
func edge_floor() -> float:
	var low := -INF
	for o in arena().blocks:
		low = maxf(low, o.rect.position.y + (maxf(0.0, o.move.travel.y) if o.has("move") and o.move.kind == "lift" else 0.0))
	if low == -INF: return arena().bounds.end.y      # nothing but curved ground
	# Over an open deep you sink on past the last ledge, and the edge is where the shark's water begins.
	if arena().get("shark_depth", 0.0) != 0.0: return maxf(low + 60.0, arena().shark_depth)
	return minf(low + 60.0, arena().bounds.end.y)

## Blocking off the edge throws you back to the nearest clear footing.
func _save(f: SimFighter) -> void:
	f.back_t = Tuning.SAVE_TIME
	f.back_from = f.pos
	f.back_to = _footing(f)
	f.back_on = -1
	for b in _fixed:
		if b.has("mover") and absf(b.rect.position.y - f.back_to.y - f.half.y) < 1.0 and f.back_to.x > b.rect.position.x and f.back_to.x < b.rect.end.x: f.back_on = b.mover
	for n in _rounds.size():
		if _rounds[n].has("bob") and absf(Ground.top_at(_rounds[n], f.back_to.x) - f.back_to.y - f.half.y) < 1.0: f.back_on = -2 - n
	f.block_t = maxi(f.block_t, f.back_t)      # shots still bounce off on the way
	f.vel = Vector2.ZERO
	f.hurt_t = 0
	f.dash_t = 0
	f.wall = 0
	f.wall_t = 0
	f.hanging = false
	f.grounded = false
	f.jumps_left = int(f.stats.jumps)
	_ev("save", f.pos, {"id": f.id})

func _footing(f: SimFighter) -> Vector2:
	var steady := []
	var shaky := []
	for o in _rounds:
		for k in [-0.5, 0.0, 0.5]:
			var x: float = o.pos.x + k * o.span
			steady.append(Vector2(x, Ground.top_at(o, x) - f.half.y))
	for b in _fixed:
		if b.get("hull", false) or b.get("closes", false): continue
		if b.has("mover") and arena().blocks[b.mover].spikes > 0.0 and arena().blocks[b.mover].spike_side == "top": continue
		var r: Rect2 = b.rect
		# Not onto something about to carry you off the map.
		var ahead: float = arena().blocks[b.mover].move.get("speed", 0.0) * 2.0 if b.has("mover") else 0.0
		if ahead != 0.0 and not arena().bounds.encloses(Rect2(r.position + Vector2(ahead, -100), Vector2(r.size.x, 100))): continue
		var inset := minf(f.half.x + 60.0, r.size.x * 0.5)
		var spots := [clampf(f.pos.x, r.position.x + inset, r.end.x - inset), r.get_center().x, r.position.x + inset, r.end.x - inset]
		for x in spots: (shaky if b.get("fades", false) or b.get("pulse", -1) >= 0 else steady).append(Vector2(x, r.position.y - f.half.y))
	for list in [steady, shaky]:
		var best := Vector2.INF
		for at in list:
			var body := Rect2(at - f.half, f.half * 2.0 - Vector2(0, 2))
			# Not onto a spring or into a portal, which would send you off again.
			if arena().get("springs", []).any(func(s): return body.grow(20.0).intersects(Rect2(s.pos + Vector2(-45, -20), Vector2(90, 24)))) or _portal_at(at, 80.0) >= 0: continue
			if not arena().bounds.encloses(body) or at.distance_squared_to(f.pos) >= best.distance_squared_to(f.pos): continue
			if not _blocks.any(func(o): return not o.one_way and o.rect.intersects(body)): best = at
		if best != Vector2.INF: return best
	var near: Vector2 = arena().spawns[0]
	for at in arena().spawns: if at.distance_squared_to(f.pos) < near.distance_squared_to(f.pos): near = at
	return near - Vector2(0, f.half.y)

## An arc over whatever is in the way.
func _fly_back(f: SimFighter) -> void:
	f.back_t -= 1
	var k := 1.0 - f.back_t / float(Tuning.SAVE_TIME)
	f.pos = f.back_from.lerp(f.back_to, k) - Vector2(0, sin(k * PI) * 160.0)
	f.vel = Vector2.ZERO

func _check_fall(f: SimFighter) -> void:
	if f.block_t > 0 and phase == Phase.FIGHT and off_edge(f):
		_save(f)
		return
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

	if f.echo_t > 0:
		f.echo_t -= 1
		if f.echo_t == 0:
			f.block_t = _ticks(s.block_time)
			_ev("block", f.pos, {"id": f.id})
			_on_block(f)
	if f.burst_n > 0:
		f.burst_t -= 1
		if f.burst_t <= 0:
			f.burst_n -= 1
			f.burst_t = 5
			_volley(f, f.burst_dmg, f.burst_big, false)

	if i.buttons & ~f.prev_buttons & SimInput.BLOCK and f.block_cd == 0:
		_block(f)
	elif i.buttons & SimInput.SHOOT and f.fire_t == 0 and f.ammo > 0 and f.block_t == 0:
		_shoot(f)

## Free: a skill put it up, so the recharge is left alone.
func _block(f: SimFighter, free := false) -> void:
	var s := f.stats
	f.block_t = _ticks(s.block_time)
	if not free: f.block_cd = _ticks(maxf(0.8, s.block_cd))
	_ev("block", f.pos, {"id": f.id})
	if s.block_load > 0.0:
		f.charged = true
		f.reload_t = 0
		_give_ammo(f, int(s.ammo))
	if s.payload > 0.0: f.loaded = true
	if s.echo > 0.0: f.echo_t = f.block_t + Powers.ECHO_GAP
	if s.blink > 0.0 and not free: Powers.blink(self, f)
	if s.charge > 0.0 and not free:
		# The shield holds until just after the charge.
		f.charge_t = Powers.CHARGE
		f.charge_to = f.aim
		f.block_t += Powers.CHARGE
	_on_block(f)

func _on_block(f: SimFighter) -> void:
	var s := f.stats
	Powers.on_block(self, f, f.pos)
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
	if s.hp_cost > 0.0: f.hp = maxf(minf(f.hp, 1.0), f.hp - s.hp_cost)
	var rapid: bool = f.buffs.rapid > 0
	f.fire_t = _ticks(s.fire_gap * (0.5 if rapid else 1.0))
	f.reload_t = _ticks(s.reload)
	var dmg: float = s.damage * (Tuning.BUFF_DAMAGE if f.buffs.damage > 0 else 1.0)
	dmg *= 1.0 + s.outnumbered * maxi(0, rivals(f.team).size() - 1)
	if not f.grounded: dmg *= 1.0 + s.air_dmg
	dmg *= 1.0 + s.bulk * maxf(0.0, s.max_hp - 100.0)
	# Boosted shots are also bigger, so you can see them.
	var boost: float = (1.0 + (s.last_shot if f.ammo == 0 else 0.0)) * (1.0 + (s.block_load if f.charged else 0.0)) * (1.0 + (s.payload if f.loaded else 0.0))
	dmg *= boost
	f.charged = false
	_volley(f, dmg, boost > 1.0, f.loaded)
	f.loaded = false
	f.burst_n = int(s.burst)
	f.burst_t = 5
	f.burst_dmg = dmg
	f.burst_big = boost > 1.0
	if f.ammo == 0 and s.failsafe > 0.0: _block(f, true)

## One pull's worth of shots, all at once.
func _volley(f: SimFighter, dmg: float, big: bool, payload: bool) -> void:
	var s := f.stats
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
		b.radius = s.shot_size * (1.35 if big else 1.0)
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
		b.drop = 0.0 if top_down() else feel().shot_pull / s.range
		b.life = Tuning.SHOT_LIFE
		b.fuse = s.fuse
		b.drill = s.drill
		b.cloud = s.cloud
		b.sneak = s.sneak > 0.0
		b.payload = payload and k == 0
		if s.steer > 0.0:
			b.steer = s.steer
			b.drop *= 0.25
			b.life = 240
		shots.append(b)
	f.vel -= f.aim * 60.0
	_ev("shoot", f.pos + f.aim * 48.0, {"id": f.id, "class": f.class_id, "dir": f.aim, "power": dmg * sqrt(maxi(1, int(s.pellets)))})

func _step_shot(s: SimShot) -> void:
	if s.dead: return
	s.life -= 1
	if s.life <= 0:
		s.dead = true
		return
	# An EMP field turns the air to treacle for the other side's shots.
	var dt := DT
	for z in zones:
		if z.kind == "emp" and z.team != s.team and z.pos.distance_to(s.pos) < z.radius: dt = DT * Powers.EMP_DRAG
	if s.steer > 0.0 and fighters[s.owner].alive:
		s.vel = s.vel.rotated(clampf(s.vel.angle_to(fighters[s.owner].aim), -s.steer * dt, s.steer * dt))
	if s.homing > 0.0:
		var t := _nearest(s.pos, rivals(s.team), 750.0, s.hit)
		if t != null:
			var turn := s.homing * dt
			s.vel = s.vel.rotated(clampf(s.vel.angle_to(t.pos - s.pos), -turn, turn))
	s.vel.y += s.drop * dt
	if s.sneak and s.vel.y > 0.0 and absf(s.vel.x) > 200.0:
		for b in _blocks:
			if not b.one_way and b.rect.has_point(s.pos + Vector2(0, 55)): s.vel.y = 0.0
	var steps := maxi(1, ceili(s.vel.length() * dt / 12.0))
	for k in steps:
		var d := s.vel * dt / steps
		if s.far_left > 0.0:
			var flown := minf(d.length(), s.far_left)
			s.far_left -= flown
			s.damage += s.gain * flown
		if _shot_wall(s, Vector2(d.x, 0)) or _shot_wall(s, Vector2(0, d.y)) or _shot_round(s): return
		var gate := _portal_at(s.pos, 40.0)
		if gate < 0: s.ported = false
		elif not s.ported:
			var to: Dictionary = arena().portals[arena().portals[gate].to]
			s.pos = to.pos + (s.pos - arena().portals[gate].pos)
			s.ported = true
		if not s.armed and not s.tame and self_hits():
			# A shot starts inside its shooter. It only turns on them once it is clear.
			var body := fighters[s.owner].rect().grow(s.radius + 6.0)
			s.armed = not body.has_point(s.pos)
		for f in fighters:
			var mine: bool = f.id == s.owner and s.armed
			if not f.alive or (f.team == s.team and not mine) or f.id in s.hit: continue
			# Squatting ducks the top of you under level shots.
			var r := _ducked(f)
			if s.pos.distance_squared_to(s.pos.clamp(r.position, r.end)) > s.radius * s.radius: continue
			var guard := null if s.phase_ else _cover(f)
			if guard != null:
				s.owner = guard.id
				s.team = guard.team
				s.vel = -s.vel * Tuning.REFLECT_SPEED
				s.life = Tuning.SHOT_LIFE
				s.hit.clear()
				s.armed = false
				s.tame = false
				s.steer = 0.0
				s.payload = false
				_ev("reflect", s.pos, {"id": guard.id})
				break
			_shot_hit(s, f)
			if s.dead: return
		# They break like glass: the shot flies on, so standing in front of one is no cover.
		for c in crates:
			if c.hung and c.gone == 0 and c.peg_rect().grow(s.radius).has_point(s.pos): _unhang(c)
	if s.pos.y > arena().bounds.end.y + 300.0: s.dead = true

func _shot_wall(s: SimShot, d: Vector2) -> bool:
	s.pos += d
	for b in _blocks:
		if b.one_way or not b.rect.grow(s.radius * 0.6).has_point(s.pos): continue
		if b.has("crate") and b.crate.broken: continue
		if s.drill > 0.0:
			# Wall wears it down evenly, whichever way it is going: it leaves slower than it went in, and stops for
			# good inside once the last of its drilling is spent.
			var speed := maxf(1.0, s.vel.length())
			var bored := d.length() * absf(s.vel.x if d.x != 0.0 else s.vel.y) / speed
			s.vel *= sqrt(maxf(0.0, 1.0 - bored / s.drill))
			s.drill -= bored
			if s.drill > 0.0: return false
		if b.has("crate"): _strike(b.crate, s.damage, s.vel.normalized(), s.owner)
		if b.has("mover"): _wear(b.mover, s.damage)
		if s.bounce > 0: s.pos -= d
		_shot_stop(s, -d.normalized(), Vector2(-s.vel.x, s.vel.y) if d.x != 0.0 else Vector2(s.vel.x, -s.vel.y))
		return true
	return false

## Logs and pendulum balls stop shots too.
func _shot_round(s: SimShot) -> bool:
	var all := []
	for o in arena().get("rounds", []):
		if not o.one_way: all.append([o.pos, o.radius])
	for p in arena().get("pendulums", []): all.append([Ground.ball_at(p, ground_t), p.radius])
	for w in arena().get("razors", []): all.append([w.pos, w.radius * 0.8])
	for o in all:
		var out: Vector2 = s.pos - o[0]
		var reach: float = o[1] + s.radius * 0.6
		if out.length_squared() >= reach * reach: continue
		var way := out.normalized()
		if s.bounce > 0: s.pos = o[0] + way * (reach + 0.5)
		_shot_stop(s, way, s.vel.bounce(way) if s.vel.dot(way) < 0.0 else s.vel)
		return true
	return false

## A shot meets something solid, facing this way: it bounces off on a new course, or ends there.
func _shot_stop(s: SimShot, face: Vector2, off: Vector2) -> void:
	if s.bounce > 0:
		s.bounce -= 1
		s.damage *= 1.0 + s.bounce_dmg
		# Each bounce loses energy, so the next arc is smaller.
		s.vel = off * Tuning.BOUNCE_KEEP
		if s.bounce_home > 0.0: s.homing = maxf(s.homing, s.bounce_home)
		s.hit.clear()
		_ev("bounce", s.pos, {"by": s.owner, "face": face, "damage": s.damage})
		return
	s.dead = true
	_ev("shot_wall", s.pos, {"by": s.owner, "face": face, "damage": s.damage})
	if s.explode > 0.0: _explode(s, -1)
	Powers.land(self, s)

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
		Powers.on_hit(self, s, src, f)
		if src.stats.hit_ammo > 0.0 and src.hits % 2 == 0: _give_ammo(src, int(src.stats.hit_ammo))
	if f.stats.thorns > 0.0 and src.alive and src != f:
		_hurt(src, s.damage * f.stats.thorns, f.id, "thorns")
		_afflict(src, f.stats.burn, f.stats.slow, f.id)
	if s.chain > 0: _chain(s, f)
	if s.explode > 0.0: _explode(s, f.id)
	Powers.land(self, s, f.id)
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

## How far an explosion reaches: the skill's own size with a normal bullet's damage behind it, twice that with double.
static func wide(radius: float, damage: float) -> float: return minf(radius * damage / Tuning.BASE.damage, Tuning.BLAST_MAX)

func _explode(s: SimShot, skip: int) -> void:
	_blast(s.pos, wide(s.explode, s.damage), s.damage, s.owner, skip, s.burn, s.slow, self_hits() and not s.tame)

func _blast(at: Vector2, radius: float, damage: float, by: int, skip: int, burn: float, slow: float, self_too := false) -> void:
	_ev("explode", at, {"radius": radius})
	for c in crates:
		var near: float = at.distance_to(at.clamp(c.rect().position, c.rect().end))
		if c.hung and c.gone == 0 and at.distance_to(c.pos + c.peg) < radius + SimCrate.PEG.x * 0.5: _unhang(c)
		if near < radius: _strike(c, damage * 1.5, (c.pos - at).normalized(), by)
	for b in _blocks:
		if b.has("mover") and at.distance_to(at.clamp(b.rect.position, b.rect.end)) < radius: _wear(b.mover, damage * 1.5)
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
	if not f.alive or phase != Phase.FIGHT or f.back_t > 0: return
	if f.safe_t > 0 and kind in ["shot", "explode", "chain", "pulse", "zone"]: return
	f.vel += push * (1.0 - f.stats.knock_resist)
	if push != Vector2.ZERO and f.grounded and f.stats.knock_resist < 0.5 and not top_down():
		f.vel.y = minf(f.vel.y, -Tuning.HIT_POP)
	if push != Vector2.ZERO: f.vel = f.vel.limit_length(2000.0)
	if src >= 0 and kind in ["shot", "explode", "chain"]:
		var from := fighters[src].stats
		amount *= (1.0 + (from.vs_burn if f.burn_t > 0 else 0.0)) * (1.0 + (from.vs_slow if f.slow_t > 0 else 0.0))
	var direct: bool = kind in ["shot", "explode", "chain", "pulse", "thorns"]
	if direct and f.hp >= f.stats.max_hp * 0.9: amount *= 1.0 - f.stats.pristine
	if direct and f.stats.decay > 0.0:
		# Owed, not dealt: it comes off bit by bit.
		f.debt += amount
		f.debt_t = _ticks(f.stats.decay)
		f.debt_src = src
		f.hurt_t = 12
		Powers.credit(f, src)
		return
	var soaked := 0.0
	var through: bool = kind == "shot" and src >= 0 and fighters[src].stats.ignore_shield > 0.0
	if f.shield > 0.0 and not kind in ["fray", "drown", "shark"] and kind != "fall" and not through:
		var soak := minf(f.shield, amount)
		f.shield -= soak
		soaked = soak
		amount -= soak
	var dealt := minf(amount, f.hp)
	_ev("damage", f.pos, {"id": f.id, "by": src, "amount": amount + soaked, "kind": kind})
	f.hp -= amount
	if not kind in ["burn", "poison", "fray", "zone", "decay", "drown"]: f.hurt_t = 12
	if src >= 0 and src != f.id:
		f.last_hit_by = src
		f.hit_t = Tuning.CREDIT
		var by := fighters[src]
		if by.stats.lifesteal > 0.0 and by.alive: _heal(by, dealt * by.stats.lifesteal, true)
	if f.hp > 0.0: return
	# Nothing comes back out of the shark.
	if kind != "shark" and Powers.reboot(self, f, kind == "fall"): return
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
			_blast(f.pos, wide(Tuning.BURST_RADIUS, lit.stats.damage), lit.stats.burn_burst, lit.id, f.id, lit.stats.burn, lit.stats.slow)

func _step_status(f: SimFighter) -> void:
	if f.hurt_t > 0: f.hurt_t -= 1
	if f.safe_t > 0: f.safe_t -= 1
	if f.hazard_t > 0: f.hazard_t -= 1
	if f.snag_t > 0: f.snag_t -= 1
	if f.hit_t > 0: f.hit_t -= 1
	if f.slow_t > 0: f.slow_t -= 1
	for k in f.buffs:
		if f.buffs[k] > 0: f.buffs[k] -= 1
	Powers.step_fighter(self, f)
	if phase != Phase.FIGHT or not f.alive: return
	if arena().get("underwater", false):
		if in_air(f.pos): f.breath = minf(Tuning.BREATH, f.breath + Tuning.BREATH / Tuning.BREATH_FILL * DT)
		else: f.breath = maxf(0.0, f.breath - DT)
		if f.breath <= 0.0: _hurt(f, f.stats.max_hp * Tuning.DROWN_RATE * DT, -1, "drown")
		if not f.alive: return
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

# --- Moving ground -----------------------------------------------------------

## Moves the map on by one tick, taking along whoever stands on it.
func _step_ground() -> void:
	var a := arena()
	if phase == Phase.FIGHT: for n in guns.size(): _step_cannon(n)
	for b in balls: _step_ball(b)
	balls = balls.filter(func(b): return b[0].y < a.bounds.end.y + 300.0)
	ground_t += 1
	var carried := {}
	var moved := []      # what goes along with loose blocks on it: [where it was, how far it went]
	var curved: Array = a.get("rounds", [])
	for n in curved.size():
		if not curved[n].has("bob"): continue
		var by: Vector2 = Ground.round_at(curved[n], ground_t).pos - Ground.round_at(curved[n], ground_t - 1).pos
		for f in fighters:
			if f.back_t > 0 and f.back_on == -2 - n: f.back_to += by
			elif f.alive and f.back_t == 0 and f.grounded and f.round_ == n:
				f.pos += by
				carried[f.id] = true
	for i in a.blocks.size():
		var b: Dictionary = a.blocks[i]
		if not b.has("move"): continue
		var was := Ground.block_at(b, ground_t - 1, cuts[i])
		var now := Ground.block_at(b, ground_t, cuts[i])
		var by := now.position - was.position
		# Gone round to the far side: nobody goes with it.
		if by.length() > 500.0: continue
		var closes: bool = b.move.kind == "close"
		if not closes: moved.append([was, by])
		for f in fighters:
			if not f.alive: continue
			if f.back_t > 0:
				if f.back_on == i: f.back_to += by
				continue
			if carried.has(f.id): continue
			var r := f.rect()
			if not top_down() and not closes and f.grounded and absf(r.end.y - was.position.y) < 2.0 and r.end.x > was.position.x and r.position.x < was.end.x:
				f.pos += by
				carried[f.id] = true
			elif not now.intersects(r.grow(-1.0 if closes else -0.01)): pass
			elif cuts[i] > 0: _hazard(f, Tuning.DROP_HIT)
			elif closes: _snag(f, now, i)
			elif b.one_way: pass      # jumped up through
			else: _push_out(f, now)
		if b.get("spikes", 0.0) > 0.0:
			var teeth := Rect2(now.position.x + 10.0, now.end.y, now.size.x - 20.0, b.spikes)
			var off := Vector2(1, -0.25)      # under a platform there is no room to go up
			if b.spike_side == "top":
				teeth.position.y = now.position.y - b.spikes
				off = Vector2(1, -1)
			elif b.spike_side == "left":
				teeth = Rect2(now.position.x - b.spikes, now.position.y + 10.0, b.spikes, now.size.y - 20.0)
				off = Vector2(-1, -1)
			for f in fighters:
				if not f.alive or not teeth.intersects(_ducked(f)): continue
				if f.hazard_t > 0: continue
				var way := off
				if b.spike_side != "left" and f.pos.x < now.get_center().x: way.x = -1.0
				var hp := f.hp + f.shield
				_hazard(f, _base_hp(f))
				if not f.alive or f.hp + f.shield >= hp: continue
				# Lived through it: thrown clear, off whichever end is nearer.
				f.vel = way * Tuning.SPIKE_KNOCK * (1.0 - 0.5 * f.stats.knock_resist)
				f.hurt_t = 30
				f.jump_cut = false
				f.grounded = false
	_ride(moved, carried)
	for p in a.get("pendulums", []):
		var ball := Ground.ball_at(p, ground_t)
		var way := signf(ball.x - Ground.ball_at(p, ground_t - 1).x)
		for f in fighters:
			var r := f.rect()
			if f.alive and ball.distance_to(ball.clamp(r.position, r.end)) < p.radius:
				_hazard(f, Tuning.BALL_HIT, Vector2(way * Tuning.BALL_KNOCK.x, -Tuning.BALL_KNOCK.y))

	for w in a.get("razors", []):
		for f in fighters:
			var r := _ducked(f)
			# The gaps between the blades forgive a brush with the very tips.
			if f.alive and w.pos.distance_to(w.pos.clamp(r.position, r.end)) < w.radius * 0.95:
				# As deadly as spikes: only health above the usual gets anyone through it.
				var hp := f.hp + f.shield
				_hazard(f, _base_hp(f))
				if not f.alive or f.hp + f.shield >= hp: continue
				f.vel = (f.pos - w.pos).normalized() * Tuning.RAZOR_KNOCK * (1.0 - 0.5 * f.stats.knock_resist)
				f.hurt_t = 30
				f.jump_cut = false
				f.grounded = false

## Loose blocks go along with what they stand on, and so does whatever is on top of them.
func _ride(moved: Array, carried: Dictionary) -> void:
	if moved.is_empty() or crates.is_empty(): return
	var stack := crates.filter(func(c): return not c.hung and c.gone == 0)
	stack.sort_custom(func(p, q): return p.pos.y + p.half.y > q.pos.y + q.half.y if p.pos.y + p.half.y != q.pos.y + q.half.y else p.id < q.id)
	for c in stack:
		var was: Rect2 = c.rect()
		for m in moved:
			if absf(was.end.y + c.lift - m[0].position.y) > 1.5 or was.end.x <= m[0].position.x or was.position.x >= m[0].end.x: continue
			c.pos += m[1]
			moved.append([was, m[1], c])
			break
	for f in fighters:
		if not f.alive or f.back_t > 0 or not f.grounded or carried.has(f.id): continue
		for m in moved:
			if m.size() < 3 or absf(f.pos.y + f.half.y - m[0].position.y) > 2.0 or f.pos.x + f.half.x <= m[0].position.x or f.pos.x - f.half.x >= m[0].end.x: continue
			f.pos += m[1]
			carried[f.id] = true
			break

# --- Under the sea -----------------------------------------------------------

func _load_bubbles() -> void:
	bubbles = []
	var a := arena()
	if not a.get("underwater", false): return
	# They are there from the first moment, so everyone can see where to go.
	for n in mini(a.bubble_count, a.bubbles.size() - 1):
		bubbles.append([-1, 0, 0])
		_raise(bubbles[-1])

func _between(range_: Array) -> int: return _ticks(lerpf(range_[0], range_[1], rand()))

## Brings a bubble up at a random spot that no other has, and not where it was last.
func _raise(b: Array) -> void:
	var taken := bubbles.map(func(o): return o[0])
	var free: Array = range(arena().bubbles.size()).filter(func(i): return not i in taken)
	b[0] = free[randi_to(free.size())]
	b[1] = _between(Tuning.BUBBLE_STAY)
	b[2] = 0

func _step_bubbles() -> void:
	for b in bubbles:
		b[2] += 1
		if b[1] > 0:
			b[1] -= 1
			if b[1] == 0:
				b[1] = -_between(Tuning.BUBBLE_GAP)
				_ev("bubble_pop", arena().bubbles[b[0]].pos, {"radius": arena().bubbles[b[0]].radius})
		else:
			b[1] += 1
			if b[1] >= 0: _raise(b)

## The bubbles that are there now.
func air() -> Array:
	return bubbles.filter(func(b): return b[1] > 0).map(func(b): return arena().bubbles[b[0]])

func in_air(at: Vector2) -> bool:
	return air().any(func(b): return b.pos.distance_to(at) < b.radius)

func _load_shark() -> void:
	shark = {}
	var line: float = arena().get("shark_depth", 0.0)
	if line == 0.0: return
	var way := 1.0 if rand() < 0.5 else -1.0
	shark = {"pos": Vector2(arena().bounds.get_center().x, line + Tuning.SHARK_HOME), "vel": Vector2(way * Tuning.SHARK_PACE, 0), "way": way, "prey": -1, "turn": 0, "bite": 0, "heard": false}

## Someone it can go for: in its water, and not being thrown back out of it.
func _in_deep(f: SimFighter) -> bool:
	return f.alive and f.back_t == 0 and f.pos.y > arena().shark_depth and phase == Phase.FIGHT

## It swims about down there, keeps underneath whoever comes close to its line, and charges at whoever crosses it.
func _step_shark() -> void:
	if shark.is_empty(): return
	var line: float = arena().shark_depth
	var box: Rect2 = arena().bounds
	shark.bite = maxi(0, shark.bite - 1)
	if shark.prey >= 0 and not _in_deep(fighters[shark.prey]): shark.prey = -1
	if shark.prey < 0:
		var next := _nearest(shark.pos, fighters.filter(_in_deep), INF, [])
		if next != null:
			shark.prey = next.id
			shark.turn = Tuning.SHARK_TURN
			_ev("shark_charge", shark.pos)
	if shark.prey >= 0:
		var to: Vector2 = (fighters[shark.prey].pos - shark.pos).normalized()
		if shark.turn > 0:
			shark.turn -= 1
			shark.vel = shark.vel.move_toward(to * 120.0, 4000.0 * DT)
		else: shark.vel = to * minf(Tuning.SHARK_SPEED, shark.vel.length() + Tuning.SHARK_ACCEL * DT)
	else:
		var low: SimFighter = null
		for f in fighters:
			if f.alive and f.back_t == 0 and phase == Phase.FIGHT and f.pos.y > line - Tuning.SHARK_WATCH and (low == null or f.pos.y > low.pos.y): low = f
		if shark.pos.x < box.position.x + 350.0: shark.way = 1.0
		elif shark.pos.x > box.end.x - 350.0: shark.way = -1.0
		var want := Vector2(shark.way * Tuning.SHARK_PACE, 0)
		# Tight turns below them, rather than hanging still.
		if low != null:
			if absf(low.pos.x - shark.pos.x) > 220.0: shark.way = signf(low.pos.x - shark.pos.x)
			want.x = shark.way * Tuning.SHARK_STALK
		want.y = clampf((line + Tuning.SHARK_HOME + 50.0 * sin(tick * 0.02) - shark.pos.y) * 1.5, -400.0, 400.0)
		shark.vel = shark.vel.move_toward(want, (6000.0 if shark.vel.length() > 900.0 else 1600.0) * DT)
		var near := low != null and low.pos.y > line - Tuning.SHARK_NEAR
		if near and not shark.heard: _ev("shark_near", low.pos)
		shark.heard = near
	shark.pos += shark.vel * DT
	# It never comes up out of the deep.
	if shark.pos.y < line + 60.0:
		shark.pos.y = line + 60.0
		shark.vel.y = maxf(0.0, shark.vel.y)
	if shark.prey < 0 or shark.turn > 0: return
	for f in fighters:
		if not _in_deep(f): continue
		var r := f.rect()
		if shark.pos.distance_to(shark.pos.clamp(r.position, r.end)) > Tuning.SHARK_REACH: continue
		if f.hit_t == 0: f.last_hit_by = -1
		_ev("chomp", f.pos)
		shark.bite = 24
		shark.prey = -1
		_hurt(f, f.hp + 1.0, -1, "shark")

## Squatting takes the top of you out of harm's way.
func _ducked(f: SimFighter) -> Rect2:
	return f.rect().grow_side(SIDE_TOP, -f.half.y * 2.0 * Tuning.CROUCH_DUCK) if f.crouch else f.rect()

## The map itself hurts someone. A raised block saves them.
func _hazard(f: SimFighter, damage: float, push := Vector2.ZERO) -> void:
	if f.hazard_t > 0 or f.safe_t > 0 or f.back_t > 0 or _cover(f) != null or phase != Phase.FIGHT: return
	f.hazard_t = Tuning.HAZARD_GAP
	_ev("map_hit", f.pos, {"id": f.id, "damage": damage})
	_hurt(f, damage, -1, "crush", push)

## What a fighter of this kind starts out with, before any patches. Spikes take all of it at once.
func _base_hp(f: SimFighter) -> float:
	return Tuning.BASE.max_hp * config.classes[f.class_id].get("mul", {}).get("max_hp", 1.0)

## A moving block nudges whoever is in its way out by the shortest route.
func _push_out(f: SimFighter, b: Rect2) -> void:
	var r := f.rect()
	var ways := [r.end.x - b.position.x, b.end.x - r.position.x, r.end.y - b.position.y, b.end.y - r.position.y]
	match ways.find(ways.min()):
		0: f.pos.x -= ways[0]
		1: f.pos.x += ways[1]
		2:
			f.pos.y -= ways[2]
			f.vel.y = minf(f.vel.y, 0.0)
		3:
			f.pos.y += ways[3]
			f.vel.y = maxf(f.vel.y, 0.0)

## A closing hedge pushes you along while there is room. With none left it takes hold: slow, and it scratches, but you can wade out.
func _snag(f: SimFighter, hedge: Rect2, i: int) -> void:
	if f.snag_t == 0:
		var from := f.pos
		_push_out(f, hedge)
		var r := f.rect().grow(-1.0)
		if not _fixed.any(func(b): return b.get("mover", -1) != i and not b.one_way and b.rect.intersects(r)): return
		f.pos = from
	f.snag_t = 4
	_hazard(f, Tuning.HEDGE_HIT)

## Shots wear through a hanging platform's ropes, and then it falls for good.
func _wear(i: int, damage: float) -> void:
	if arena().blocks[i].move.kind != "swing" or cuts[i] > 0: return
	worn[i] += damage
	if worn[i] < Tuning.ROPE_HP: return
	cuts[i] = maxi(1, ground_t)
	_ev("crate_drop", Ground.block_at(arena().blocks[i], ground_t).get_center())

func cannon_at(n: int, t := -1.0) -> Vector2:
	return _aboard(arena().cannons[n], t)

func gift_at(n: int, t := -1.0) -> Vector2: return _aboard(arena().gifts[n], t) - Vector2(0, 46)

## Where something fixed to a moving part of the map is, now or at another moment: the view asks for those in between.
func _aboard(c: Dictionary, t: float) -> Vector2:
	if t < 0.0: t = ground_t
	if c.slope >= 0: return c.pos + Ground.round_at(arena().rounds[c.slope], t).pos - arena().rounds[c.slope].pos
	if c.on < 0: return c.pos
	return c.pos + Ground.block_at(arena().blocks[c.on], t).position - arena().blocks[c.on].rect.position

## Ticks until it fires next.
func cannon_wait(n: int) -> int:
	var every := _ticks(arena().cannons[n].every)
	return every - (phase_t + roundi(arena().cannons[n].delay * 60.0)) % every

## It picks the nearest person not right beside it, sparks for a moment, then fires where they were.
func _step_cannon(n: int) -> void:
	var at := cannon_at(n) + Vector2(0, -46)
	var wait := cannon_wait(n)
	if wait == Tuning.CANNON_FUSE:
		var best := INF
		for f in fighters:
			var d := f.pos.distance_to(at)
			if f.alive and d > 320.0 and d < best:
				best = d
				guns[n] = Ground.lob(at, f.pos)
	elif wait == 1:
		balls.append([at + guns[n] * 95.0, guns[n] * Tuning.CANNON_SPEED])
		_ev("cannon", at + guns[n] * 95.0, {"dir": guns[n]})

func _step_ball(b: Array) -> void:
	b[1].y += Tuning.CANNON_FALL * DT
	var steps := ceili(b[1].length() * DT / 20.0)
	for k in steps:
		b[0] += b[1] * DT / steps
		var at: Vector2 = b[0]
		if not _blocks.any(func(o): return not o.one_way and o.rect.grow(12.0).has_point(at)) \
				and not fighters.any(func(f): return f.alive and f.rect().grow(24.0).has_point(at)): continue
		_ev("explode", at, {"radius": Tuning.CANNON_BLAST})
		for f in fighters:
			var r := f.rect()
			var d := at.distance_to(at.clamp(r.position, r.end))
			if f.alive and d < Tuning.CANNON_BLAST: _hazard(f, Tuning.CANNON_HIT * lerpf(1.0, 0.5, d / Tuning.CANNON_BLAST), (f.pos - at).normalized() * 700.0)
		for c in crates: if c.gone == 0 and at.distance_to(at.clamp(c.rect().position, c.rect().end)) < Tuning.CANNON_BLAST: _strike(c, Tuning.CANNON_HIT, (c.pos - at).normalized())
		b[0].y = INF      # spent
		return

# --- Loose blocks ------------------------------------------------------------

func _load_crates() -> void:
	crates.clear()
	fades = []
	fades.resize(arena().blocks.size())
	fades.fill(0)
	ground_t = 0
	cuts = fades.duplicate()
	worn = fades.map(func(_n): return 0.0)
	guns = arena().get("cannons", []).map(func(_n): return Vector2(0.7, -0.7))
	balls = []
	kept = [] if config.powerups == "off" else arena().get("always", []).map(func(_n): return 1)
	_keep_pickups()
	gifts = [] if config.powerups == "off" else arena().get("gifts", []).map(func(_n): return 0)
	_load_bubbles()
	_load_shark()
	for d in arena().get("crates", []):
		var c := SimCrate.new()
		c.id = next_id
		next_id += 1
		c.half = d.rect.size * 0.5
		c.pos = d.rect.position + c.half
		c.hung = d.hung
		c.stuff = d.get("stuff", "")
		c.kind = d.get("kind", "")
		c.hp = d.get("hp", 0.0)
		c.home = c.pos
		c.home_half = c.half
		c.home_hung = c.hung
		crates.append(c)
	for c in crates: if c.hung: _hang(c)
	_index()

## Puts the small block it hangs from above it: higher up if something is in the way there.
func _hang(c: SimCrate) -> void:
	var least := SimCrate.peg_height(c.half * 2.0)
	var taken: Array = arena().blocks.map(func(b): return b.rect) + crates.filter(func(o): return o != c).map(func(o): return o.rect())
	for up in range(0, 200, 10):
		c.peg = Vector2(0, -least - up)
		if not taken.any(func(r): return r.intersects(c.peg_rect().grow(6.0))): return
	c.peg = Vector2(0, -least)

func _index() -> void:
	if arena_idx < 0: return
	_blocks = []
	_fixed = []
	var fixed: Array = arena().blocks
	for i in fixed.size():
		# A vanished platform is simply not there.
		if i < fades.size() and fades[i] > Tuning.FADE_WARN: continue
		if not fixed[i].has("move"):
			_fixed.append(fixed[i])
			continue
		# A platform that was shot down still holds whoever rides it, but nothing else touches it.
		var r := Ground.block_at(fixed[i], ground_t, cuts[i])
		if r.position.y < arena().bounds.end.y + 300.0:
			_fixed.append({"rect": r, "one_way": fixed[i].one_way or cuts[i] > 0, "mover": i, "closes": fixed[i].move.kind == "close", "hull": fixed[i].get("hull", false),
				"rise": maxf(0.0, Ground.block_at(fixed[i], ground_t - 1, cuts[i]).position.y - r.position.y)})
	_curves = []
	_rounds = arena().get("rounds", []).map(func(o): return Ground.round_at(o, ground_t))
	for o in _rounds: _curves.append_array(Ground.columns(o))
	_blocks.append_array(_fixed)
	for c in crates:
		# One in mid-fall is no longer the upright box it was, so nothing bumps into it.
		if c.tip == 0 and c.gone == 0: _blocks.append({"rect": c.rect(), "one_way": false, "crate": c})

## Landing starts a platform's clock. It flickers, goes, and turns up again at a random moment.
func _step_fades() -> void:
	var fixed: Array = arena().blocks
	for i in fades.size():
		var beat: int = fixed[i].get("pulse", -1)
		if beat >= 0:
			# Comes and goes in time: solid, then flickering, then gone.
			var t := (phase_t + beat) % Tuning.PULSE if phase == Phase.FIGHT else 0
			fades[i] = 0 if t < Tuning.PULSE / 2 else Tuning.FADE_WARN + 1 if t >= Tuning.PULSE * 2 / 3 else 1 + int(Tuning.FADE_WARN * (t - Tuning.PULSE / 2.0) * 6.0 / Tuning.PULSE) - 1
			continue
		if fades[i] > 0:
			if fades[i] <= Tuning.FADE_WARN + Tuning.FADE_GONE: fades[i] += 1
			# Gone long enough: it comes back when the dice say so, never on top of somebody.
			elif rand() < DT / Tuning.FADE_BACK and not fighters.any(func(f): return f.alive and f.rect().intersects(fixed[i].rect)) and not crates.any(func(c): return c.rect().intersects(fixed[i].rect)):
				fades[i] = 0
		elif fixed[i].get("fades", false) and phase == Phase.FIGHT and phase_t > Tuning.FADE_GRACE:
			for f in fighters:
				if f.alive and f.grounded and absf(f.pos.y + f.half.y - fixed[i].rect.position.y) < 2.0 and f.pos.x + f.half.x > fixed[i].rect.position.x and f.pos.x - f.half.x < fixed[i].rect.end.x:
					fades[i] = 1
					_ev("crate_drop", fixed[i].rect.get_center())
					break

## The small block breaks at the first touch and what hung from it falls.
func _unhang(c: SimCrate) -> void:
	c.hung = false
	_ev("peg", c.pos + c.peg, {"half": c.half.x, "drop": -c.peg.y - c.half.y})
	_ev("crate_drop", c.pos)

## A shot or blast shoves a loose block. A hung one only minds its small block.
func _strike(c: SimCrate, damage: float, dir: Vector2, by := -1) -> void:
	if c.hp > 0.0:
		c.hp -= damage
		if c.hp <= 0.0:
			_smash(c)
			return
	if c.hung: return
	if c.stuff == "powder": Powder.light(self, c, damage, by)
	c.vel += dir * damage * Tuning.CRATE_PUSH / c.mass()
	if c.tall() and c.tip == 0:
		c.lean += damage
		if dir.x != 0.0: c.tip_dir = signf(dir.x)
		if c.lean >= Tuning.TOPPLE_DAMAGE: _topple(c, signf(dir.x), Tuning.TOPPLE_SHOT * damage / Tuning.BASE.damage)

## Furniture that has had enough goes to pieces, for the rest of the fight.
func _smash(c: SimCrate) -> void:
	if c.broken: return
	c.broken = true
	_ev("smash", c.pos, {"kind": c.kind, "half": c.half})

func _topple(c: SimCrate, dir: float, push: float) -> void:
	c.tip = 1
	c.angle = 0.02
	c.spin = clampf(push, 0.4, 3.0)
	c.bounced = false
	c.tip_dir = dir if dir != 0.0 else 1.0
	c.struck = []
	c.back = false
	c.lift = 0.0
	_ev("crate_drop", c.pos)

## Blocks that only loose blocks can feel. Fighters and shots go straight through.
func _ghosts() -> Array: return arena().get("ghosts", [])

func _step_crate(c: SimCrate) -> void:
	if c.gone > 0:
		_restock(c)
		return
	if c.hung: return
	if c.fuse > 0 and Powder.burn(self, c): return
	if c.tip > 0:
		_step_topple(c)
		return
	var others: Array = _fixed + _ghosts()
	for o in crates:
		if o != c and o.tip == 0 and o.gone == 0: others.append({"rect": o.rect(), "one_way": false, "crate": o})
	_work_free(c, others)
	c.vel.y = minf(c.vel.y + Tuning.GRAVITY * _pull() * DT, Tuning.MAX_FALL)
	c.vel.x = move_toward(c.vel.x, 0.0, ((Tuning.CHAIR_FRICTION if c.kind == "chair" else Tuning.CRATE_FRICTION) if c.grounded else 60.0) * DT)
	if absf(c.vel.x) > 50.0: c.stuck = 0.0
	var moving := c.vel    # before walls and floors stop it
	var dx := (c.vel.x + c.carry) * DT
	c.pos.x += dx
	for b in others:
		if b.one_way or not b.rect.intersects(c.rect().grow_individual(0, -0.5, 0, -0.5)): continue
		# Only what this step ran into. Anything deeper is worked free a little at a time.
		if c.rect().intersection(b.rect).size.x > absf(dx) + 2.0: continue
		c.pos.x = b.rect.position.x - c.half.x if c.pos.x < b.rect.get_center().x else b.rect.end.x + c.half.x
		if b.has("crate") and not b.crate.hung: b.crate.vel.x = c.vel.x * 0.35
		c.vel.x = 0.0
	var top := c.pos.y - c.half.y
	var bottom := c.pos.y + c.half.y
	var fall := c.vel.y
	c.pos.y += c.vel.y * DT
	c.grounded = false
	c.carry = _wind()
	for b in others:
		if not b.rect.intersects(c.rect().grow_individual(-0.5, 0, -0.5, 0)): continue
		if c.vel.y >= 0.0:
			if bottom > b.rect.position.y + (0.5 if b.one_way else 2.0) + b.get("rise", 0.0): continue
			c.pos.y = b.rect.position.y - c.half.y
			c.grounded = true
			c.carry = b.get("belt", 0.0)
		elif not b.one_way and top >= b.rect.end.y - 2.0: c.pos.y = b.rect.end.y + c.half.y
		else: continue
		c.vel.y = 0.0
	if c.grounded and fall > 500.0: _ev("crate_land", c.pos + Vector2(0, c.half.y))
	if c.grounded and c.kind == "lamp" and fall > Tuning.BREAK_FALL: _smash(c)
	_slip(c, others)
	# A moving block hurts whoever it runs into, harder the faster it goes. Then they are pushed clear.
	for f in fighters:
		if not f.alive or not f.rect().grow(-1.0).intersects(c.rect()): continue
		var into: Vector2 = f.pos - c.pos
		var speed := 0.0
		if moving.y > 0.0 and into.y > 0.0: speed = moving.y
		if signf(moving.x) == signf(into.x): speed = maxf(speed, absf(moving.x))
		if speed > Tuning.CRATE_HURT_SPEED: _hurt(f, minf(Tuning.CRATE_HURT_MAX, speed * Tuning.CRATE_HURT) * c.heft(), -1, "crush")
		_push_clear(f, c)

## Moves a fighter out of a block: to the nearer side, the other side or on top, wherever there is room.
func _push_clear(f: SimFighter, c: SimCrate) -> void:
	var side := -1.0 if f.pos.x < c.pos.x else 1.0
	var reach := c.half.x + f.half.x + 0.5
	for at: Vector2 in [Vector2(c.pos.x + side * reach, f.pos.y), Vector2(c.pos.x - side * reach, f.pos.y), Vector2(f.pos.x, c.pos.y - c.half.y - f.half.y - 0.5)]:
		var r := Rect2(at - f.half, f.half * 2.0).grow(-1.0)
		if _fixed.any(func(b): return not b.one_way and b.rect.intersects(r)): continue
		if at.x != f.pos.x: f.vel.x = signf(at.x - f.pos.x) * 250.0
		f.pos = at
		return

## Two solid things ended up overlapping: ease this one out the shortest open way.
func _work_free(c: SimCrate, others: Array) -> void:
	for b in others:
		if b.one_way: continue
		var cut: Rect2 = c.rect().intersection(b.rect)
		if minf(cut.size.x, cut.size.y) < 2.0: continue
		var r: Rect2 = b.rect
		var ways := [Vector2(r.position.x - c.pos.x - c.half.x, 0), Vector2(r.end.x - c.pos.x + c.half.x, 0),
			Vector2(0, r.position.y - c.pos.y - c.half.y), Vector2(0, r.end.y - c.pos.y + c.half.y)]
		ways.sort_custom(func(p, q): return p.length() < q.length())
		for w: Vector2 in ways:
			var there := Rect2(c.pos + w - c.half, c.half * 2.0).grow(-1.0)
			if _fixed.any(func(o): return not o.one_way and o.rect.intersects(there)): continue
			c.pos += w.limit_length(20.0)
			break
		return

## A block that fell off the map comes back where it began, once nobody is in the way.
func _restock(c: SimCrate) -> void:
	c.gone -= 1
	if c.gone > 0: return
	var r := Rect2(c.home - c.home_half, c.home_half * 2.0).grow(4.0)
	if fighters.any(func(f): return f.alive and f.rect().intersects(r)) or crates.any(func(o): return o != c and o.gone == 0 and o.rect().intersects(r)):
		c.gone = 20
		return
	c.pos = c.home
	c.half = c.home_half
	c.hung = c.home_hung
	c.vel = Vector2.ZERO
	c.carry = 0.0
	c.lean = 0.0
	c.stuck = 0.0

## How strong this map's gravity is, for fighters and loose blocks.
func _pull() -> float: return arena().get("gravity", 1.0) * (Tuning.WATER_GRAVITY if arena().get("underwater", false) else 1.0)

## Sideways drift for anything in the air. It turns round every few seconds, so neither side is favoured.
func _wind() -> float:
	var w: float = arena().get("wind", 0.0)
	if w == 0.0 or phase != Phase.FIGHT: return 0.0
	return w * clampf(sin(phase_t * TAU / Tuning.WIND_TURN) * 2.0, -1.0, 1.0)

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
## Against a wall its foot slides back to make room. With no room at all it rocks upright again.
func _step_topple(c: SimCrate) -> void:
	c.tip += 1
	var long := c.half.y * 2.0
	var wide := c.half.x * 2.0
	# Its foot stands on something, or the whole thing falls while it turns.
	var foot := c.pos.y + c.half.y + c.lift
	c.vel.y = minf(c.vel.y + Tuning.GRAVITY * _pull() * DT, Tuning.MAX_FALL)
	var drop := c.vel.y * DT
	var land := INF
	var standing: Array = (_fixed + _ghosts()).map(func(b): return b.rect)
	for o in crates:
		if o != c and o.tip == 0 and o.gone == 0: standing.append(o.rect())
	for r: Rect2 in standing:
		if r.end.x > c.pos.x - c.half.x + 0.5 and r.position.x < c.pos.x + c.half.x - 0.5 and r.position.y >= foot - 1.5 and r.position.y <= foot + drop: land = minf(land, r.position.y)
	c.grounded = land < INF
	if c.grounded:
		if c.vel.y > 500.0: _ev("crate_land", Vector2(c.pos.x, land))
		foot = land
		c.vel.y = 0.0
	else: foot += drop
	if c.back:
		c.angle -= 1.4 * DT
		c.pos.y = foot - c.half.y - c.lift
		if c.angle <= 0.0: _stand(c)
		return
	if c.grounded: c.spin += 0.9 * Tuning.GRAVITY * _pull() / long * sin(c.angle + 0.05) * DT
	c.angle = clampf(c.angle + c.spin * DT, 0.02, PI * 0.5)
	# How far the leaning side is into a wall. Low ones only meet the part of it at their height.
	var over := 0.0
	var walls: Array = (_fixed + _ghosts()).filter(func(b): return not b.one_way).map(func(b): return b.rect)
	for o in crates:
		if o != c and o.tip == 0 and o.gone == 0 and (o.hung or (o.tall() and o.stuck == c.tip_dir)): walls.append(o.rect())
	for r: Rect2 in walls:
		var near := (r.position.x if c.tip_dir > 0.0 else -r.end.x) - c.tip_dir * c.pos.x - c.half.x
		var high := foot - r.position.y
		var low := foot - r.end.y
		if near < -2.0 or high <= 2.0 or low >= long or near >= long: continue
		if low > 0.0 and near / tan(c.angle) + wide / sin(c.angle) < low: continue    # it passes underneath
		over = maxf(over, minf(long * sin(c.angle), high * tan(c.angle) if c.angle < 1.57 else INF) - near)
	if over > 0.0:
		var room := Rect2(Vector2(c.pos.x - c.tip_dir * over - c.half.x, foot - long), Vector2(wide, long)).grow(-1.0)
		if walls.any(func(r): return r.intersects(room)):
			c.back = true
			c.pos.y = foot - c.half.y - c.lift
			return
		c.pos.x -= c.tip_dir * minf(over, 30.0)
	# Things already lying where it will come down hold it up. It rises on to them as it turns.
	var pivot := Vector2(c.pos.x + c.tip_dir * c.half.x, foot)
	var bed := Rect2(pivot.x if c.tip_dir > 0.0 else pivot.x - long, foot - wide, long, wide).grow(-2.0)
	var want := 0.0
	for o in crates:
		if o == c or o.gone > 0 or o.hung: continue
		var r := o.rect()
		if o.tip > 0:
			if o.tip_dir != c.tip_dir or o.id == c.id: continue
			# One going down ahead of it will be lying there in a moment.
			var far := o.half.y * 2.0
			var edge := o.pos.x + o.tip_dir * o.half.x
			r = Rect2(edge if o.tip_dir > 0.0 else edge - far, o.pos.y + o.half.y - o.half.x * 2.0, far, o.half.x * 2.0)
		elif o.tall(): continue
		if r.intersects(bed): want = maxf(want, foot - r.position.y)
	c.lift = move_toward(c.lift, want * pow(sin(c.angle), 2.0), 900.0 * DT)
	c.pos.y = foot - c.half.y - c.lift
	pivot.y -= c.lift
	var up := Vector2(c.tip_dir * sin(c.angle), -cos(c.angle))
	for k in range(1, 5):
		var at := pivot + up * long * k / 4.0 - Vector2(c.tip_dir * c.half.x * cos(c.angle), 0)
		for f in fighters:
			if c.spin > 1.0 and f.alive and not f.id in c.struck and f.rect().grow(c.half.x).has_point(at):
				c.struck.append(f.id)
				# The far end moves fastest, so it hits hardest.
				var force := clampf(c.spin * k / 4.0 / 3.0, 0.3, 1.0)
				_hurt(f, Tuning.TOPPLE_HIT * force, -1, "crush", Vector2(c.tip_dir * 450.0, -150.0) * force)
		for o in crates:
			if o != c and not o.hung and o.gone == 0 and o.tip == 0 and o.rect().has_point(at):
				if o.tall():
					if o.stuck == c.tip_dir: continue
					_topple(o, c.tip_dir, c.spin * 0.7)
					c.spin *= 0.6
				elif absf(o.vel.x) < 1.0:
					o.vel = Vector2(c.tip_dir * (90.0 + c.spin * 80.0), 0.0) / sqrt(o.mass())
					c.spin *= 0.85
	if c.angle < PI * 0.5: return
	if not c.bounced and c.spin > 2.5 and c.grounded:
		c.bounced = true
		c.spin *= -0.22
		_ev("crate_land", pivot + Vector2(c.tip_dir * c.half.y, 0))
		return
	if c.lift < want - 1.0: return
	# Down. From here on it is an ordinary block, lying flat.
	c.half = Vector2(c.half.y, c.half.x)
	c.pos = Vector2(pivot.x + c.tip_dir * c.half.x, pivot.y - c.half.y)
	_ev("crate_land", c.pos + Vector2(0, c.half.y))
	var falling := c.vel.y
	_stand(c)
	c.stuck = 0.0
	c.vel.y = falling
	for f in fighters:
		if not f.alive or not f.rect().grow(-1.0).intersects(c.rect()): continue
		var above := Rect2(Vector2(f.pos.x, c.pos.y - c.half.y - f.half.y - 0.5) - f.half, f.half * 2.0).grow(-1.0)
		if _fixed.any(func(b): return not b.one_way and b.rect.intersects(above)): _push_clear(f, c)
		else: f.pos.y = above.get_center().y

func _stand(c: SimCrate) -> void:
	if c.back: c.stuck = c.tip_dir
	c.tip = 0
	c.angle = 0.0
	c.spin = 0.0
	c.lift = 0.0
	c.lean = 0.0
	c.back = false
	c.vel = Vector2.ZERO

# --- Sandbox -----------------------------------------------------------------

## Practice never ends: whoever bursts comes back, and every player slowly heals.
func _step_sandbox() -> void:
	for f in fighters:
		if f.alive: continue
		f.down_t += 1
		if f.down_t >= Tuning.RESPAWN: _spawn(f, arena().spawns[f.id])
	for id in config.get("healers", [0]): _heal(fighters[id], 15.0 * DT, true)

# --- Power-ups ---------------------------------------------------------------

func _step_pickups() -> void:
	var every: int = Tuning.PICKUP_EVERY[config.powerups]
	var spots: Array = arena().powerups
	if every > 0 and spots.size() > 0:
		pickup_t += 1
		if pickup_t >= every:
			pickup_t = 0
			var used := pickups.map(func(p): return p.spot)
			var free: Array = range(spots.size()).filter(func(n): return not (n in used or n in arena().get("always", [])))
			if free.size() > 0: _new_pickup(free[randi_to(free.size())])
	_keep_pickups()
	_step_gifts()
	for p in pickups:
		p.life -= 1
		if arena().get("loose_items", false): _drop_item(p)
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

func _new_pickup(spot: int) -> void:
	var p := SimPickup.new()
	p.id = next_id
	next_id += 1
	p.spot = spot
	p.pos = arena().powerups[spot]
	p.kind = Tuning.PICKUP_KINDS[randi_to(Tuning.PICKUP_KINDS.size())]
	pickups.append(p)
	_ev("pickup_spawn", p.pos, {"kind": p.kind})

## The ones that are always there never run out, and come back soon after they are taken.
func _keep_pickups() -> void:
	for i in kept.size():
		var spot: int = arena().always[i]
		if kept[i] > 0:
			kept[i] -= 1
			if kept[i] == 0: _new_pickup(spot)
			continue
		var there := pickups.filter(func(p): return p.spot == spot)
		if there.is_empty(): kept[i] = Tuning.PICKUP_BACK
		else: there[0].life = 900

## A patch lying on the map. Whoever takes it has it until the round is over, and it comes back after a while.
func _step_gifts() -> void:
	for n in gifts.size():
		var g: Dictionary = arena().gifts[n]
		var at := gift_at(n)
		if gifts[n] > 0:
			gifts[n] -= 1
			if gifts[n] == 0: _ev("pickup_spawn", at, {"kind": "gift"})
			continue
		for f in fighters:
			if not f.alive or not f.rect().grow(22.0).has_point(at): continue
			gifts[n] = _ticks(g.every)
			if g.patch == f.borrowed or f.cards.count(g.patch) >= int(config.patches[g.patch].get("max", 3)):
				# They can have no more of it: harder shots for a while instead.
				f.buffs.damage = Tuning.BUFF_TIME
				_ev("pickup", at, {"id": f.id, "kind": "damage"})
			else:
				f.borrowed = g.patch
				var most: float = f.stats.max_hp
				_recompute(f)
				f.hp = minf(f.hp + maxf(0.0, f.stats.max_hp - most), f.stats.max_hp)
				_ev("pickup", at, {"id": f.id, "kind": "gift", "title": g.title})
			break

## Falls until something holds it up, then goes where that goes.
func _drop_item(p: SimPickup) -> void:
	const LOW := 30.0      # its middle above the ground
	p.fall = minf(p.fall + Tuning.GRAVITY * 0.35 * DT, 900.0)
	p.pos.y += p.fall * DT
	for b in _fixed:
		var r: Rect2 = b.rect
		if p.pos.x < r.position.x or p.pos.x > r.end.x or p.pos.y + LOW < r.position.y - (6.0 if b.has("mover") else 0.0) or p.pos.y > r.position.y + 20.0: continue
		p.pos.y = r.position.y - LOW
		p.fall = 0.0
		p.pos.x += (arena().blocks[b.mover].move.get("speed", 0.0) if b.has("mover") else b.get("belt", 0.0)) * DT
	if p.pos.y > arena().bounds.end.y + 100.0: p.life = 0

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
