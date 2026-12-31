class_name ReplayTape extends RefCounted
## Remembers the round being played: everyone's input each tick, and the whole game now and then.
## The simulation always does the same thing with the same input, so playing it back shows exactly what happened.
const EVERY := 30              # ticks between copies of the game
const KEEP := 10               # copies kept
const LEAD := 170              # ticks shown before the winning blow, at least
const TAIL := 70               # and after it
var frames: Array = []
var _copies: Array = []        # [frame number, snapshot]
var ko := -1                   # frame of the last fighter to go down
var loser := -1
var winner := -1               # who did it, or -1
var eaten := false             # by the shark
var _at := 0

## The rules changed mid-round: what came before can no longer be played back.
func forget() -> void:
	if ko >= 0: return
	frames.clear()
	_copies.clear()

## Call before the simulation steps.
func before(sim: Sim, input: Array) -> void:
	if not sim.phase in [Sim.Phase.FIGHT, Sim.Phase.ROUND_END]: return
	if sim.phase == Sim.Phase.FIGHT and sim.phase_t == 0:
		frames.clear()
		_copies.clear()
		ko = -1
	if sim.phase == Sim.Phase.FIGHT and frames.size() % EVERY == 0:
		_copies.append([frames.size(), sim.snapshot()])
		if _copies.size() > KEEP: _copies.pop_front()
	frames.append(input.map(func(i): return i.to_array()))

## Call after it has.
func after(sim: Sim) -> void:
	for e in sim.events:
		if e.type == "burst":
			ko = frames.size() - 1
			eaten = sim.events.any(func(o): return o.type == "damage" and o.id == e.id and o.kind == "shark")
			loser = e.id
			winner = e.by if e.by != e.id else -1

func ready() -> bool: return ko >= 0 and not _copies.is_empty()

## The game as it was a few seconds before the winning blow.
func rewind(config: Dictionary) -> Sim:
	var from: Array = _copies[0]
	for c in _copies: if c[0] <= ko - LEAD: from = c
	var s := Sim.new(config)
	s.load_snapshot(from[1])
	_at = from[0]
	return s

func over() -> bool: return _at >= mini(frames.size(), ko + TAIL)

func next() -> Array:
	_at += 1
	return frames[_at - 1].map(func(a): return SimInput.from_array(a))

## Slow motion around the blow, then easing back.
func speed() -> float:
	return 1.0 if _at < ko - 16 else 0.25 if _at < ko + 14 else 0.5
