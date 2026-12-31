class_name Chart
## Graphs, drawn onto any canvas item in the game's own colours. Good things are cyan and above the line, bad ones pink and below.
const GOOD := Style.CYAN
const BAD := Style.PINK
const TEXT := Style.LIGHT
const DIM := Color("b3a4dc")
const GRID := Color("35266b")
const PANEL := Color("180b38")

static func font() -> Font: return load(Content.asset("res://content/ui/theme.tres")).get_font("font", "Label")

static func text(on: CanvasItem, s: String, at: Vector2, size: int, c := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	# Aligned text hangs off its point: to the left of it, or round it.
	if width < 0.0 and align != HORIZONTAL_ALIGNMENT_LEFT:
		var w := font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		at.x -= w if align == HORIZONTAL_ALIGNMENT_RIGHT else w * 0.5
		align = HORIZONTAL_ALIGNMENT_LEFT
	on.draw_string(font(), at, s, align, width, size, c)

static func panel(on: CanvasItem, r: Rect2, title := "", note := "") -> void:
	on.draw_rect(r, PANEL)
	on.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color(Style.MARBLE, 0.35))
	if title != "": text(on, title, r.position + Vector2(24, 38), 22)
	if note != "": text(on, note, Vector2(r.end.x - 24, r.position.y + 37), 17, DIM, HORIZONTAL_ALIGNMENT_RIGHT)

## A number that needs no graph.
static func tile(on: CanvasItem, r: Rect2, label: String, value: String, note := "", size := 40) -> void:
	panel(on, r)
	text(on, label, r.position + Vector2(20, 34), 18, DIM)
	text(on, value, r.position + Vector2(20, 42 + size), size, TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30)
	if note != "": text(on, note, r.position + Vector2(20, r.size.y - 18), 17, DIM, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30)

## A round step that splits a span into at most `lines` parts.
static func step(span: float, lines: int) -> float:
	var rough := maxf(span / maxi(1, lines), 0.0001)
	var ten := pow(10.0, floorf(log(rough) / log(10.0)))
	for k in [1.0, 2.0, 5.0, 10.0]: if ten * k >= rough * 0.999: return ten * k
	return ten * 10.0

static func day(t: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(t) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%d %s" % [d.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.month - 1]]

static func _grid(on: CanvasItem, r: Rect2, lo: float, hi: float, lines: int, size: int) -> void:
	var by := maxf(1.0, step(hi - lo, lines))
	var v := ceilf(lo / by) * by
	while v <= hi + 0.001:
		var y := roundf(remap(v, lo, hi, r.end.y, r.position.y))
		on.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), GRID, 1.0)
		if size > 0: text(on, str(absi(roundi(v))), Vector2(r.position.x - 12, y + size * 0.35), size, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		v += by

## Several lines on one scale. lines: [{values, colour, width, name, band}]. Each is stretched over the whole width.
## band: how far either side of the line to shade. Names go at the right-hand end, moved apart where they would touch.
static func lines(on: CanvasItem, r: Rect2, all: Array, size := 17) -> void:
	var lo := INF
	var hi := -INF
	for l in all:
		for i in l.values.size():
			# Very wide shading runs off the edge instead of flattening the line.
			var wide: float = minf(l.band[i], 150.0) if l.has("band") else 0.0
			lo = minf(lo, l.values[i] - wide)
			hi = maxf(hi, l.values[i] + wide)
	if lo == INF: return
	var room := maxf(12.0, (hi - lo) * 0.18)
	lo -= room
	hi += room
	_grid(on, r, lo, hi, 5, size)
	var ends := []
	for l in all:
		var n: int = l.values.size()
		var pts := PackedVector2Array()
		for i in n: pts.append(Vector2(lerpf(r.position.x, r.end.x, i / float(maxi(1, n - 1))), remap(l.values[i], lo, hi, r.end.y, r.position.y)))
		if n == 1: pts.append(Vector2(r.end.x, pts[0].y))
		var px := r.size.y / (hi - lo)
		if l.has("band"):
			for i in n - 1:
				var a: float = l.band[i] * px
				var b: float = l.band[i + 1] * px
				var top0 := maxf(r.position.y, pts[i].y - a)
				var top1 := maxf(r.position.y, pts[i + 1].y - b)
				var low0 := minf(r.end.y, pts[i].y + a)
				var low1 := minf(r.end.y, pts[i + 1].y + b)
				on.draw_primitive([Vector2(pts[i].x, top0), Vector2(pts[i + 1].x, top1), Vector2(pts[i + 1].x, low1), Vector2(pts[i].x, low0)], [Color(l.colour, 0.1)], [])
		on.draw_polyline(pts, l.colour, l.get("width", 3.0), true)
		on.draw_circle(pts[-1], l.get("width", 3.0) + 5.0, PANEL)
		on.draw_circle(pts[-1], l.get("width", 3.0) + 3.0, l.colour)
		if l.get("name", "") != "": ends.append([pts[-1].y, l.name, pts[-1]])
	ends.sort_custom(func(a, b): return a[0] < b[0])
	for i in ends.size():
		if i > 0: ends[i][0] = maxf(ends[i][0], ends[i - 1][0] + size + 5)
	if not ends.is_empty():
		var over: float = maxf(0.0, ends[-1][0] - r.end.y)
		for i in range(ends.size() - 1, -1, -1):
			ends[i][0] = minf(ends[i][0], r.end.y - (ends.size() - 1 - i) * (size + 5)) if over > 0.0 else ends[i][0]
	for e in ends:
		if absf(e[0] - e[2].y) > 6.0: on.draw_line(e[2] + Vector2(8, 0), Vector2(r.end.x + 18, e[0]), DIM, 1.0)
		text(on, e[1], Vector2(r.end.x + 22, e[0] + size * 0.35), size)

## Columns up for one thing and down for another, one pair a match. Either list can be all zeros.
static func columns(on: CanvasItem, r: Rect2, up: Array, down: Array, size := 17) -> void:
	if up.is_empty(): return
	var hi := maxf(1.0, up.max())
	var lo := -maxf(1.0, down.max()) if down.max() > 0.0 else 0.0
	_grid(on, r, lo, hi, 4, size)
	var zero := remap(0.0, lo, hi, r.end.y, r.position.y)
	var pitch := r.size.x / up.size()
	var w := clampf(pitch - 3.0, 1.0, 24.0)
	for i in up.size():
		var x := r.position.x + pitch * (i + 0.5) - w * 0.5
		var a: float = up[i] / (hi - lo) * r.size.y
		var b: float = down[i] / (hi - lo) * r.size.y
		if a > 0.0: on.draw_rect(Rect2(x, zero - a, w, maxf(2.0, a - 1.0)), GOOD)
		if b > 0.0: on.draw_rect(Rect2(x, zero + 1.0, w, maxf(2.0, b - 1.0)), BAD)
	on.draw_line(Vector2(r.position.x, zero), Vector2(r.end.x, zero), DIM, 1.0)

## The first and last day under a graph.
static func days(on: CanvasItem, r: Rect2, from: float, to: float) -> void:
	text(on, day(from), Vector2(r.position.x, r.end.y + 28), 16, DIM)
	text(on, day(to), Vector2(r.end.x, r.end.y + 28), 16, DIM, HORIZONTAL_ALIGNMENT_RIGHT)

## What the two colours stand for, ending at a point on the right.
static func key(on: CanvasItem, right: Vector2, good: String, bad: String) -> void:
	for k in [[bad, BAD], [good, GOOD]]:
		text(on, k[0], right, 17, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		right.x -= font().get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 20
		on.draw_rect(Rect2(right.x, right.y - 12, 12, 12), k[1])
		right.x -= 22

## A share from 0 to 1 as a bar filling its track.
static func meter(on: CanvasItem, r: Rect2, share: float) -> void:
	on.draw_rect(r, Color(GOOD, 0.14))
	on.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y)), GOOD)

## Won against lost in one bar, a gap between them.
static func split(on: CanvasItem, r: Rect2, won: float, lost: float) -> void:
	if won + lost <= 0.0:
		on.draw_rect(r, Color(DIM, 0.12))
		return
	var at := r.size.x * won / (won + lost)
	if won > 0.0: on.draw_rect(Rect2(r.position, Vector2(at - (1.0 if lost > 0.0 else 0.0), r.size.y)), GOOD)
	if lost > 0.0: on.draw_rect(Rect2(r.position.x + at + (1.0 if won > 0.0 else 0.0), r.position.y, r.size.x - at - (1.0 if won > 0.0 else 0.0), r.size.y), BAD)
