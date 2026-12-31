class_name RateView extends Control
## A small card at the bottom of the screen while a round winds down: each person taps block to give the level stars.
## Block does nothing else once a round is over, so nobody is interrupted and ignoring the card is fine.
const SIDE := 330.0            # width of one player's part
const TIME := 480             # ticks to vote in, unless everyone is done sooner
const LINGER := 70             # ticks after the last tap before moving on, in case of a change of mind
const SETTLE := 25             # ticks before presses count, so a last-moment block is not a vote
var sim: Sim
var names: Array = []
var colours: Array = []
var devices := {}              # fighter id -> LocalInput, people only
var stars := {}                # fighter id -> 0 to 5
var _level := ""               # what is being rated, "" when nothing is
var _title := ""
var _held := {}
var _show := 0.0
var _tapped := 0               # when the last star was given, in ticks of this phase

## Once per tick, with everyone's input. Returns true when somebody changed their stars.
func step(frames: Array) -> bool:
	var open := sim.phase == Sim.Phase.ROUND_END and sim.full_round and not devices.is_empty()
	if open and _level == "":
		_level = sim.arena().path
		_title = sim.arena().title
		stars.clear()
	elif not open: close()
	var changed := false
	for id in devices:
		var on: bool = frames[id].buttons & SimInput.BLOCK != 0
		if on and not _held.get(id, false) and open and sim.phase_t > SETTLE:
			stars[id] = (stars.get(id, 0) + 1) % 6
			changed = true
			_tapped = sim.phase_t
		_held[id] = on
	return changed

func done() -> bool:
	return _level != "" and sim.phase_t > _tapped + LINGER and devices.keys().all(func(id): return stars.get(id, 0) > 0)

## Counts the votes. Nobody is made to vote.
func close() -> void:
	if _level == "": return
	Ratings.add(_level, stars.values().filter(func(n): return n > 0))
	_level = ""

func _exit_tree() -> void: close()

func _process(dt: float) -> void:
	_show = move_toward(_show, 1.0 if _level != "" and sim.phase_t > SETTLE else 0.0, dt * 5.0)
	visible = _show > 0.0
	if visible: queue_redraw()

func _draw() -> void:
	var w := maxf(480.0, devices.size() * SIDE + 40.0)
	var box := Rect2((size.x - w) * 0.5, size.y - 176.0 * ease(_show, 0.4), w, 152)
	draw_style_box(get_theme_stylebox("panel", "PanelContainer"), box)
	var font := get_theme_font("font", "Label")
	var x := box.position.x
	draw_string(font, Vector2(x, box.position.y + 38), "Rate %s" % _title, HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color("fff2de"))
	# How long is left to vote.
	var left := clampf(1.0 - sim.phase_t / float(TIME), 0.0, 1.0)
	draw_rect(Rect2(x + w * 0.5 - (w * 0.5 - 24) * left, box.end.y - 12, (w - 48) * left, 4), Color("cdbad6"))
	var i := 0
	for id in devices:
		var mid := box.get_center().x + (i - (devices.size() - 1) * 0.5) * SIDE
		var c: Color = colours[id].lightened(0.3)
		for n in 5: star(self, Vector2(mid + (n - 2) * 40.0, box.position.y + 74), 17.0, 1.0 if n < stars.get(id, 0) else 0.0, c)
		draw_string(font, Vector2(mid - SIDE * 0.5, box.position.y + 126), "%s: tap [%s]" % [names[id], Prompts.btn("block", devices[id])],
			HORIZONTAL_ALIGNMENT_CENTER, SIDE - 10, 20, c)
		i += 1

## One star, filled from the left by the given amount.
static func star(on: CanvasItem, at: Vector2, r: float, fill: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10: pts.append(at + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
	on.draw_colored_polygon(pts, Color("1d1226"))
	if fill >= 1.0: on.draw_colored_polygon(pts, c)
	elif fill > 0.0:
		var left := PackedVector2Array([at + Vector2(-r, -r), at + Vector2(-r + 2.0 * r * fill, -r), at + Vector2(-r + 2.0 * r * fill, r), at + Vector2(-r, r)])
		for part in Geometry2D.intersect_polygons(pts, left): on.draw_colored_polygon(part, c)
	pts.append(pts[0])
	on.draw_polyline(pts, c.darkened(0.1), 2.0, true)
