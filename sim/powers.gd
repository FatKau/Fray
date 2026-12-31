class_name Powers
## What the bigger skills do: things set off by blocking, zones that linger, auras, and what a landed shot brings with it.
## Everything here works on the Sim it is given and keeps nothing of its own.
const DT := Tuning.TICK
const FROST_REACH := 380.0
const SHOVE_REACH := 400.0
const PULSE_REACH := 340.0
const MUTE_REACH := 360.0
const TURRET_REACH := 640.0
const AURA := 300.0
const EMP_DRAG := 0.3          # share of its speed a rival shot keeps inside an EMP field
const DAZE_REST := 80          # ticks after a stun before the next can land
const CHARGE := 13             # ticks of a shield charge
const CHARGE_SPEED := 1500.0
const BLINK := 300.0
const ECHO_GAP := 22           # ticks between a shield ending and its echo
const PLATING := 180           # ticks: Adrenal Plating and Blood Rush
const STILL := 300             # ticks of standing still for the Event Horizon
const HORIZON := 240           # and how long it lasts
const VENT_EVERY := 36
const SIPHON_HEAL := 0.375      # share of what the Siphon Field drains that you get
const MAX_ZONES := 5           # of one kind for one player

# --- Blocking ----------------------------------------------------------------

## Everything a block sets off around a point. Usually the blocker, but Payload Shot sets it off where it lands.
static func on_block(m: Sim, f: SimFighter, at: Vector2) -> void:
	var s := f.stats
	if s.frost > 0.0: ring(m, at, FROST_REACH, "frost")
	if s.implode > 0.0: ring(m, at, SHOVE_REACH, "pull")
	if s.shock > 0.0: ring(m, at, SHOVE_REACH, "push")
	if s.overpower > 0.0: ring(m, at, PULSE_REACH, "pulse")
	if s.mute > 0.0: ring(m, at, MUTE_REACH, "mute")
	for o in m.rivals(f.team):
		if m._cover(o) != null: continue
		var d: float = o.pos.distance_to(at)
		var away: Vector2 = (o.pos - at).normalized() if d > 1.0 else Vector2.UP
		if s.frost > 0.0 and d < FROST_REACH: m._afflict(o, 0.0, s.frost, f.id)
		if s.mute > 0.0 and d < MUTE_REACH: o.mute_t = maxi(o.mute_t, m._ticks(s.mute))
		if s.implode > 0.0 and d < SHOVE_REACH: shove(m, o, -away * s.implode * clampf(d / 250.0, 0.2, 1.0), f.id)
		if s.shock > 0.0 and d < SHOVE_REACH: shove(m, o, (away + Vector2(0, -0.35)) * s.shock, f.id)
		if s.overpower > 0.0 and d < PULSE_REACH: m._hurt(o, s.max_hp * s.overpower, f.id, "pulse")
		if s.radar > 0.0 and d < TURRET_REACH and o.alive: _turret(m, f, at, o)
	if s.mend_field > 0.0: zone(m, f, "mend", at, 190.0, 3.0, s.mend_field)
	if s.emp > 0.0: zone(m, f, "emp", at, 340.0, s.emp, 0.0)
	if s.tesla > 0.0: zone(m, f, "tesla", at, 200.0, 3.0, s.tesla)
	if s.nova > 0.0: zone(m, f, "nova", at, 330.0, 1.4, s.nova)
	if s.saw > 0.0: zone(m, f, "saw", f.pos, 125.0, 2.0, s.saw, f.id)
	for k in int(s.bombs):
		var b := _spare(m, f, at)
		b.vel = Vector2((k - (s.bombs - 1.0) * 0.5) * 190.0, -420.0)
		b.damage = s.damage * 0.6
		b.explode = 110.0 / 0.6        # 110 px from a normal gun, although each does less than a bullet
		b.drop = 2600.0

## A shot that comes from a skill, not the gun: it never hurts its owner.
static func _spare(m: Sim, f: SimFighter, at: Vector2) -> SimShot:
	var b := SimShot.new()
	b.id = m.next_id
	m.next_id += 1
	b.owner = f.id
	b.team = f.team
	b.pos = at
	b.radius = f.stats.shot_size
	b.knock = f.stats.knock
	b.tame = true
	b.drop = 0.0 if m.top_down() else m.feel().shot_pull / f.stats.range
	b.life = Tuning.SHOT_LIFE
	m.shots.append(b)
	return b

static func _turret(m: Sim, f: SimFighter, at: Vector2, o: SimFighter) -> void:
	var b := _spare(m, f, at)
	b.vel = (o.pos - at).normalized() * Tuning.BASE.shot_speed * 1.4
	b.drop = 0.0
	b.damage = f.stats.damage * f.stats.radar

## Straight ahead as far as there is room, through walls if need be.
static func blink(m: Sim, f: SimFighter) -> void:
	var d := BLINK
	while d >= 40.0:
		var to := f.pos + f.aim * d
		var body := Rect2(to - f.half, f.half * 2.0)
		if m.arena().bounds.encloses(body) and not m._blocks.any(func(b): return not b.one_way and b.rect.intersects(body)):
			m._ev("teleport", f.pos, {"id": f.id, "to": to})
			f.pos = to
			f.vel = f.vel * 0.3
			return
		d -= 20.0

# --- Being hit ---------------------------------------------------------------

static func shove(m: Sim, o: SimFighter, push: Vector2, by: int) -> void:
	if o.back_t > 0: return
	o.vel = (o.vel + push * (1.0 - o.stats.knock_resist)).limit_length(2000.0)
	if o.grounded and o.stats.knock_resist < 0.5 and not m.top_down(): o.vel.y = minf(o.vel.y, -Tuning.HIT_POP)
	o.hurt_t = 12
	credit(o, by)

## Falling off soon after counts as whoever did this.
static func credit(o: SimFighter, by: int) -> void:
	if by < 0 or by == o.id: return
	o.last_hit_by = by
	o.hit_t = Tuning.CREDIT

static func daze(m: Sim, o: SimFighter, seconds: float) -> void:
	if not o.alive or o.daze_rest > 0 or o.safe_t > 0: return
	o.daze_t = m._ticks(seconds)
	o.daze_rest = o.daze_t + DAZE_REST
	m._ev("daze", o.pos, {"id": o.id})

## What the player asks for, less whatever they are kept from doing.
static func orders(f: SimFighter, i: SimInput) -> SimInput:
	if f.daze_t > 0: return SimInput.make(Vector2.ZERO, f.aim, 0)
	if f.mute_t == 0: return i
	var out := SimInput.from_array(i.to_array())
	out.buttons &= ~(SimInput.SHOOT | SimInput.BLOCK)
	return out

## A rival's shot has landed on o.
static func on_hit(m: Sim, shot: SimShot, by: SimFighter, o: SimFighter) -> void:
	var s := by.stats
	if s.brawl > 0.0:
		if by.brawl_t == 0: by.shield += s.brawl
		by.brawl_t = PLATING
	if s.rush > 0.0: by.rush_t = PLATING
	if s.refresh > 0.0: by.block_cd = maxi(0, by.block_cd - m._ticks(s.refresh))
	if not o.alive: return
	if s.daze > 0.0: daze(m, o, s.daze)
	if s.thrust > 0.0:
		o.drive_t = m._ticks(0.4)
		o.drive = shot.vel.normalized() * s.thrust * (1.0 - o.stats.knock_resist)

## Where a shot ends, on a wall or in a fighter.
static func land(m: Sim, shot: SimShot, stuck_to := -1) -> void:
	var f := m.fighters[shot.owner]
	if shot.fuse > 0.0: zone(m, f, "bomb", shot.pos, Sim.wide(shot.fuse, shot.damage), 0.5, shot.damage * 0.9, stuck_to)
	if shot.cloud > 0.0:
		for z in m.zones:
			if z.kind == "toxic" and z.owner == f.id and z.pos.distance_to(shot.pos) < 90.0:
				z.life = z.span
				shot.cloud = 0.0
		if shot.cloud > 0.0: zone(m, f, "toxic", shot.pos, 125.0, 3.5, shot.cloud)
	if shot.payload:
		shot.payload = false
		if f.alive: on_block(m, f, shot.pos)

## Out of health, but not out of the round. True if it saved them.
static func reboot(m: Sim, f: SimFighter, fell: bool) -> bool:
	if f.stats.reboot <= 0.0 or f.rebooted: return false
	f.rebooted = true
	f.hp = f.stats.max_hp * f.stats.reboot
	f.safe_t = 60
	f.breath = Tuning.BREATH
	for k in ["burn_t", "poison_t", "slow_t", "daze_t", "mute_t", "debt_t"]: f.set(k, 0)
	f.burn_dps = 0.0
	f.poison_dps = 0.0
	f.debt = 0.0
	m._ev("reboot", f.pos, {"id": f.id})
	if fell: m._save(f)
	return true

# --- Every tick --------------------------------------------------------------

static func pace(m: Sim, f: SimFighter, x: float) -> float:
	var k := 1.0
	if f.rush_t > 0: k *= 1.0 + f.stats.rush
	if f.stats.chase > 0.0 and x != 0.0:
		var o := m._nearest(f.pos, m.rivals(f.team), INF, [])
		if o != null and signf(o.pos.x - f.pos.x) == signf(x): k *= 1.0 + f.stats.chase
	return k

static func step_fighter(m: Sim, f: SimFighter) -> void:
	for k in ["daze_t", "daze_rest", "mute_t", "rush_t"]:
		if f.get(k) > 0: f.set(k, f.get(k) - 1)
	if f.brawl_t > 0:
		f.brawl_t -= 1
		if f.brawl_t == 0: f.shield = maxf(0.0, f.shield - f.stats.brawl)
	if f.drive_t > 0:
		f.drive_t -= 1
		f.carry += f.drive.x
		f.vel.y += f.drive.y * 4.0 * DT
	if m.phase != Sim.Phase.FIGHT: return
	var s := f.stats
	if f.debt_t > 0:
		var due := f.debt / f.debt_t
		f.debt -= due
		f.debt_t -= 1
		m._hurt(f, due, f.debt_src, "decay")
		if not f.alive: return
	if s.chill > 0.0 or s.siphon > 0.0:
		for o in m.rivals(f.team):
			if o.pos.distance_to(f.pos) > AURA or m._cover(o) != null: continue
			if s.chill > 0.0: m._afflict(o, 0.0, 0.1, f.id)
			if s.siphon > 0.0:
				m._hurt(o, s.siphon * DT, f.id, "zone")
				m._heal(f, s.siphon * SIPHON_HEAL * DT, true)
	if s.vent > 0.0 and f.reload_t > 0:
		f.vent_t += 1
		if f.vent_t >= VENT_EVERY:
			f.vent_t = 0
			ring(m, f.pos, AURA, "heat")
			for o in m.rivals(f.team):
				if o.pos.distance_to(f.pos) < AURA and m._cover(o) == null: m._hurt(o, s.vent, f.id, "pulse")
	if s.horizon > 0.0:
		if f.still_t < 0: f.still_t += 1
		elif f.grounded and absf(f.vel.x) < 20.0 and f.fire_t == 0 and f.block_t == 0: f.still_t += 1
		else: f.still_t = 0
		if f.still_t >= STILL:
			f.still_t = -HORIZON
			zone(m, f, "horizon", f.pos, 420.0, HORIZON * DT, s.horizon, f.id)

static func ring(m: Sim, at: Vector2, radius: float, kind: String) -> void:
	m._ev("ring", at, {"radius": radius, "kind": kind})

static func zone(m: Sim, f: SimFighter, kind: String, at: Vector2, radius: float, seconds: float, power: float, on := -1) -> SimZone:
	var mine := m.zones.filter(func(z): return z.owner == f.id and z.kind == kind)
	if mine.size() >= MAX_ZONES and kind != "bomb": m.zones.erase(mine[0])
	var z := SimZone.new()
	z.id = m.next_id
	m.next_id += 1
	z.kind = kind
	z.owner = f.id
	z.team = f.team
	z.pos = at
	z.radius = radius
	z.life = m._ticks(seconds)
	z.span = z.life
	z.power = power
	z.on = on
	m.zones.append(z)
	return z

static func step_zone(m: Sim, z: SimZone) -> void:
	z.life -= 1
	if z.on >= 0:
		if m.fighters[z.on].alive: z.pos = m.fighters[z.on].pos
		elif z.kind == "bomb": z.on = -1
		else:
			z.life = 0
			return
	var caught := m.rivals(z.team).filter(func(o):
		var r: Rect2 = o.rect()
		return z.pos.distance_to(z.pos.clamp(r.position, r.end)) < z.radius and m._cover(o) == null)
	match z.kind:
		"bomb":
			if z.life <= 0: m._blast(z.pos, z.radius, z.power, z.owner, -1, 0.0, 0.0)
		"mend":
			for o in m.fighters:
				if o.alive and o.team == z.team and o.pos.distance_to(z.pos) < z.radius: m._heal(o, z.power * DT, true)
		"toxic", "tesla":
			for o in caught:
				m._hurt(o, z.power * DT, z.owner, "zone")
				m._afflict(o, 0.0, 0.1, z.owner)
		"saw":
			for o in caught: m._hurt(o, z.power * DT, z.owner, "zone")
		"nova":
			for o in caught:
				_draw_in(o, z, 260.0)
				if z.life <= 0:
					m._hurt(o, z.power, z.owner, "pulse")
					daze(m, o, 0.7)
			if z.life <= 0: ring(m, z.pos, z.radius, "pulse")
		"horizon":
			var f := m.fighters[z.owner]
			f.block_t = maxi(f.block_t, 2)
			for o in caught:
				_draw_in(o, z, 200.0)
				m._hurt(o, z.power * DT, z.owner, "zone")

static func _draw_in(o: SimFighter, z: SimZone, speed: float) -> void:
	var to := z.pos - o.pos
	if to.length() < 30.0: return
	o.carry += signf(to.x) * speed * (1.0 - o.stats.knock_resist)
	if not o.grounded: o.vel.y += to.normalized().y * speed * 6.0 * DT
	credit(o, z.owner)
