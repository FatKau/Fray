class_name Ground
## Where a map's moving parts are at a given moment. Pure sums on the time since the fight began (in ticks),
## so the simulation, the view and a restored snapshot always agree.
const DT := Tuning.TICK
# A closing hedge: seconds spent sliding in, staying shut and sliding back. It rustles first.
const CLOSE := 1.5
const SHUT := 2.5
const RUSTLE := 1.3

## A block's rectangle at time t. cut is the tick its ropes gave way, or 0.
static func block_at(b: Dictionary, t: float, cut := 0) -> Rect2:
	var r: Rect2 = b.rect
	if not b.has("move"): return r
	var m: Dictionary = b.move
	var s := (minf(t, cut) if cut > 0 else t) * DT
	match m.kind:
		"swing":
			# Hangs straight down at the start, and stays level as it swings.
			var a: float = m.angle * sin(TAU * s / m.period)
			r.position += Vector2(sin(a), cos(a) - 1.0) * m.rope
		"lift": r.position += m.travel * (0.5 - 0.5 * cos(TAU * s / m.period))
		"drift":
			# Off one side, back in at the other.
			r.position.x = m.from + fposmod(r.position.x + m.speed * s - m.from, m.to - m.from)
		"close":
			var k := _until_shut(m, s)
			r.position += m.travel * (smoothstep(0.0, CLOSE, -k) if k > -CLOSE - SHUT else 1.0 - smoothstep(0.0, CLOSE, -k - CLOSE - SHUT))
	if cut > 0 and t > cut:
		var gone := (t - cut) * DT
		r.position.y += 0.5 * Tuning.ROPE_FALL * gone * gone
	return r

## Curved or sloping ground at time t: some of it rises and sinks.
static func round_at(r: Dictionary, t: float) -> Dictionary:
	if not r.has("bob"): return r
	var now := r.duplicate()
	now.pos = r.pos + r.bob.travel * (0.5 - 0.5 * cos(TAU * t * DT / r.bob.period))
	return now

## Seconds until a closing hedge starts to move; below zero once it is on its way.
static func _until_shut(m: Dictionary, s: float) -> float:
	return m.period - 2.0 * CLOSE - SHUT - fposmod(s + m.delay, m.period)

## Whether a hedge is rustling, about to close or closing.
static func stirring(m: Dictionary, t: float) -> bool:
	if m.kind != "close": return false
	var k := _until_shut(m, t * DT)
	return k < RUSTLE and k > -CLOSE

## The middle of a pendulum's ball. It starts at one end of its swing.
static func ball_at(p: Dictionary, t: float) -> Vector2:
	var a: float = p.angle * cos(TAU * t * DT / p.period)
	return p.pos + Vector2(sin(a), cos(a)) * p.length

## How fast the skin of a round thing turns, px per second, and how far it has turned, in radians.
static func roll_speed(r: Dictionary, t: float) -> float:
	return lerpf(r.roll, r.roll_max, minf(1.0, t * DT / Tuning.ROLL_BUILD))

static func roll_angle(r: Dictionary, t: float) -> float:
	var s := t * DT
	var build := minf(s, Tuning.ROLL_BUILD)
	return (r.roll * build + (r.roll_max - r.roll) * build * build / (2.0 * Tuning.ROLL_BUILD) + r.roll_max * (s - build)) / r.radius

## Height of curved or sloping ground at x. INF where there is none.
static func top_at(r: Dictionary, x: float) -> float:
	var dx: float = x - r.pos.x
	if r.has("slope"): return r.pos.y + dx * r.slope
	return r.pos.y - sqrt(r.radius * r.radius - dx * dx) if absf(dx) < r.radius else INF

## The same ground as a row of upright blocks: near enough for bots to find their way.
static func columns(r: Dictionary) -> Array:
	var out := []
	var n := maxi(1, roundi(r.span / 50.0))
	var w: float = r.span * 2.0 / n
	for i in n:
		var x: float = r.pos.x - r.span + w * i
		var top := top_at(r, x + w * 0.5)
		out.append({"rect": Rect2(x, top, w, 28.0 if r.one_way else maxf(28.0, r.pos.y - top)), "one_way": r.one_way})
	return out

## Whether a start point is on something to stand on, flat or curved. Seen from above, the whole floor is.
static func holds(a: Dictionary, at: Vector2) -> bool:
	return a.get("top_down", false) \
		or a.blocks.any(func(b): return absf(b.rect.position.y - at.y) < 1.0 and at.x > b.rect.position.x and at.x < b.rect.end.x) \
		or a.get("rounds", []).any(func(r): return absf(at.x - r.pos.x) < r.span and absf(top_at(r, at.x) - at.y) < 1.0)

## The way to point a cannon so that its ball comes down on a spot: the high way over.
static func lob(from: Vector2, to: Vector2) -> Vector2:
	var x := maxf(1.0, absf(to.x - from.x))
	var up := from.y - to.y
	var v2 := Tuning.CANNON_SPEED * Tuning.CANNON_SPEED
	var g := Tuning.CANNON_FALL
	var under := v2 * v2 - g * (g * x * x + 2.0 * up * v2)
	var rise := (v2 + sqrt(under)) / (g * x) if under > 0.0 else 1.0
	return Vector2(signf(to.x - from.x) if to.x != from.x else 1.0, -rise).normalized()
