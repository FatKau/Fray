class_name Dummy extends Bot
## Sandbox target: sends ordinary input frames, so it moves exactly like a player would.
enum Motion { STAND, WALK, RUN, JUMP }
const LABELS := ["stands still", "walks", "runs", "runs and jumps"]
var motion := Motion.STAND
var _way := 1.0
## Set to walk a beat around this spot instead: a stroll to one end, a pause, and back.
var post := INF
const BEAT := 165.0            # how far to either side
const REST := 80               # ticks spent at each end
var _rest := 0

func frame(sim: Sim) -> SimInput:
	var f := sim.fighters[id]
	if post < INF: return _patrol(f)
	var off: float = f.pos.x - sim.arena().spawns[id].x
	var x := 0.0
	var jump := false
	if motion == Motion.STAND:
		# Walk back after being shoved.
		if f.hurt_t == 0 and absf(off) > 25.0: x = -signf(off) * 0.4
	else:
		if absf(off) > 380.0: _way = -signf(off)
		x = _way * (0.45 if motion == Motion.WALK else 1.0)
		jump = motion == Motion.JUMP and sim.tick % 70 < 14
	return SimInput.make(Vector2(x, 0), Vector2.LEFT, SimInput.JUMP if jump else 0)

func _patrol(f: SimFighter) -> SimInput:
	var look := Vector2(_way, 0)
	if f.hurt_t > 0: return SimInput.make(Vector2.ZERO, look, 0)
	var off := f.pos.x - post
	if _rest > 0:
		_rest -= 1
		if _rest == 0: _way = -signf(off)
		return SimInput.make(Vector2.ZERO, look, 0)
	# Knocked past either end: turn round at once.
	if absf(off) > BEAT + 25.0: _way = -signf(off)
	elif off * _way > BEAT:
		_rest = REST
		return SimInput.make(Vector2.ZERO, look, 0)
	return SimInput.make(Vector2(_way * 0.32, 0), look, 0)
