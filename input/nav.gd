class_name Nav extends RefCounted
## Coarse route finding for bots: a grid of the map's open space, searched outwards from the target.
## Going up is only allowed where something to jump from (or a spring) is close enough below.
const CELL := 50
var _climb := 240.0           # how far below a spot the ground can be for one jump to get there
var _w := 0
var _h := 0
var _from := Vector2.ZERO
var _open := PackedByteArray()
var _up := PackedByteArray()
var _gates := {}               # entrance cell -> exit cell, and back
var _far := PackedInt32Array()
static var _made := {}
static var _ships := {}

static func of(arena: Dictionary, jumps := 1) -> Nav:
	var climb := 240.0 if jumps < 2 else 400.0
	if arena.get("underwater", false): climb = 430.0 if jumps < 2 else 700.0      # jumps go higher there
	var key := hash([arena.title, arena.bounds, arena.blocks, climb])
	if not _made.has(key): _made[key] = Nav.new(arena, climb)
	return _made[key]

## The biggest set of blocks that rise and sink together, as a map of its own that stands still. Empty if there is none.
static func ship(arena: Dictionary, jumps := 1) -> Dictionary:
	var key := "%s %s %d %d" % [arena.get("path", ""), arena.title, arena.blocks.size(), mini(jumps, 2)]
	if _ships.has(key): return _ships[key]
	var sets := {}
	for i in arena.blocks.size():
		var b: Dictionary = arena.blocks[i]
		if not b.has("move") or b.move.kind != "lift" or b.get("hull", false): continue
		var beat := [b.move.travel, b.move.period]
		sets[beat] = sets.get(beat, []) + [i]
	var best := []
	for s in sets.values(): if s.size() > best.size(): best = s
	_ships[key] = {}
	if best.size() < 4: return {}
	var still: Array = best.map(func(i): return {"rect": arena.blocks[i].rect, "one_way": arena.blocks[i].one_way})
	var box: Rect2 = still[0].rect
	var low: Rect2 = still[0].rect
	for b in still:
		box = box.merge(b.rect)
		if b.rect.position.y > low.position.y: low = b.rect
	_ships[key] = {"lead": best[0], "box": Rect2(box.position.x, box.position.y - 400.0, box.size.x, low.position.y - box.position.y + 400.0),
		"exit": Vector2(low.position.x + 60.0, low.position.y - 40.0), "nav": Nav.new({"bounds": arena.bounds, "blocks": still}, 240.0 if jumps < 2 else 400.0)}
	return _ships[key]

func _init(a: Dictionary, climb := 240.0) -> void:
	if not a.get("rounds", []).is_empty() or a.blocks.any(func(b): return b.has("move")):
		a = a.duplicate()
		a.blocks = a.blocks.filter(func(b): return not b.has("move"))
		for o in a.get("rounds", []): a.blocks.append_array(Ground.columns(o))
	_climb = climb
	_from = a.bounds.position
	_w = ceili(a.bounds.size.x / CELL)
	_h = ceili(a.bounds.size.y / CELL)
	_open.resize(_w * _h)
	_up.resize(_w * _h)
	for i in _w * _h:
		var p := spot(i)
		var body := Rect2(p - Vector2(22, 28), Vector2(44, 56))
		_open[i] = 0 if a.blocks.any(func(b): return not b.one_way and b.rect.intersects(body)) else 1
		var below: bool = a.blocks.any(func(b):
			var r: Rect2 = b.rect
			return p.x > r.position.x - 40 and p.x < r.end.x + 40 and r.position.y - p.y >= 30.0 and r.position.y - p.y < _climb)
		var spring: bool = a.get("springs", []).any(func(s): return absf(p.x - s.pos.x) < 80 and p.y < s.pos.y and s.pos.y - p.y < 520)
		_up[i] = 1 if below or spring or a.get("top_down", false) else 0
	for g in a.get("portals", []):
		if g.to >= 0: _gates[cell(g.pos)] = cell(a.portals[g.to].pos)

func spot(i: int) -> Vector2:
	return _from + Vector2(i % _w + 0.5, i / _w + 0.5) * CELL

func cell(p: Vector2) -> int:
	return clampi(int((p.x - _from.x) / CELL), 0, _w - 1) + clampi(int((p.y - _from.y) / CELL), 0, _h - 1) * _w

## The point to head for next on the way to the goal, or the goal itself if there is no route.
func step(from: Vector2, goal: Vector2) -> Vector2:
	var start := _above(cell(from))
	var end := _above(cell(goal))
	_far.resize(_w * _h)
	_far.fill(-1)
	_far[end] = 0
	var queue := PackedInt32Array([end])
	var head := 0
	while head < queue.size() and _far[start] < 0:
		var c := queue[head]
		head += 1
		var d := _far[c] + 1
		var x := c % _w
		if x > 0: _visit(c - 1, d, queue)
		if x < _w - 1: _visit(c + 1, d, queue)
		# From above you can always drop in; from below only if the jump is possible.
		if c >= _w: _visit(c - _w, d, queue)
		if c < _w * (_h - 1) and _up[c] == 1: _visit(c + _w, d, queue)
		if _gates.has(c): _visit(_gates[c], d, queue)
	if _far[start] < 0: return goal
	var at := start
	for n in 4:
		var next := at
		for o in [at - 1, at + 1, at - _w, at + _w, _gates.get(at, at)]:
			if o >= 0 and o < _far.size() and _far[o] >= 0 and _far[o] < _far[next] and (o != at - _w or _up[o] == 1): next = o
		if next == at: break
		# Walk into the teleporter rather than towards its far end.
		if _gates.get(at, -1) == next: break
		at = next
	return spot(at)

func _above(i: int) -> int:
	return i - _w if _open[i] == 0 and i >= _w else i

func _visit(i: int, d: int, queue: PackedInt32Array) -> void:
	if _far[i] >= 0 or _open[i] == 0: return
	_far[i] = d
	queue.append(i)
