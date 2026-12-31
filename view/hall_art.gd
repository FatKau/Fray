class_name HallArt extends Node2D
## Inside the observatory: marble under a dome of stars, the three best players on their plinths, everyone's Elo on the
## great screen, and the records board. Drawn in the same few colours as everything else.
const ROOM := Rect2(-1100, -460, 2200, 760)      # its floor is at y 300
const DOOR := Vector2(-960, 300)
const PODIUM := Vector2(-520, 300)
const SCREEN := Vector2(210, 300)
const BOARD := Rect2(690, -300, 380, 500)
const MEDALS := [Style.GOLD, Color("cfd6ea"), Color("e09a62")]
const WALL := Color("1d1247")
const DEEP := Color("0c0620")
var records := {}
var here := {}                 # name -> colour of the seated players
var busy := 0.0                # 0 to 1 while somebody stands at the screen
var _t := 0.0
var _names := []               # with a ranked match behind them, best first
var _feats := []
var _statues := []

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_names = Records.ranking(records).filter(func(n): return records[n].matches > 0)
	_feats = feats(records)
	for i in mini(3, _names.size()):
		var id := Records.favourite(records[_names[i]])
		if id == "": id = Content.classes().keys()[0]
		var s = load(Content.asset("res://content/classes/%s/skin.tscn" % id)).instantiate()
		add_child(s)
		s.position = _plinth(i).position + Vector2(_plinth(i).size.x * 0.5, -46)
		s.set_dye(MEDALS[i])
		_statues.append(s)

## The best of everything, and whose it is: [what, value, name].
static func feats(d: Dictionary) -> Array:
	var out := []
	var most := func(what: String, of: Callable, show: Callable) -> void:
		var top := ""
		for n in d: if of.call(d[n]) > 0.0 and (top == "" or of.call(d[n]) > of.call(d[top])): top = n
		if top != "": out.append([what, show.call(of.call(d[top])), top])
	var whole := func(v: float) -> String: return str(roundi(v))
	most.call("Highest Elo", func(p): return p.peak if p.matches > 0 else 0.0, whole)
	for f in [["Longest winning streak", "best_streak"], ["Hardest hit", "best_hit"], ["Most kills in a round", "best_round"], ["Most matches", "matches"]]:
		most.call(f[0], func(p): return p.stats.get(f[1], 0.0), whole)
	most.call("Best kills per death", func(p): return p.stats.get("kills", 0.0) / p.stats.deaths if p.stats.get("deaths", 0.0) >= 10.0 else 0.0, func(v): return "%.2f" % v)
	return out

func _process(dt: float) -> void:
	_t += dt
	for i in _statues.size(): _statues[i].animate("win" if i == 0 else "idle", Vector2.ZERO, Vector2(0.96, 0.28), dt)
	queue_redraw()

func _r(x: float, y: float, w: float, h: float, c: Color) -> void: draw_rect(Rect2(x, y, w, h), c)

## First in the middle, second on the left, third on the right.
static func _plinth(i: int) -> Rect2:
	var tall: float = [190.0, 130.0, 90.0][i]
	return Rect2(PODIUM.x - 80 + [0.0, -170.0, 170.0][i], PODIUM.y - tall, 160, tall)

func _draw() -> void:
	_r(-5000, -4000, 10000, 8000, DEEP)
	draw_rect(ROOM, WALL)
	_sky()
	for x in [-1100.0, -780.0, -270.0, 660.0, 1100.0]: _pillar(x)
	_door()
	_podium()
	_screen()
	_board()
	_r(-1100, 300, 2200, 400, DEEP)
	_r(-1100, 300, 2200, 60, Style.ROCK)
	_r(-1100, 300, 2200, 14, Style.MARBLE)
	_r(-1100, 300, 2200, 5, Style.LIGHT)
	for x in range(-1060, 1100, 80): _r(x, 302, 3, 12, Style.MARBLE.darkened(0.35))
	for s in [-1140.0, 1100.0]: _r(s, -500, 40, 1200, Style.ROCK)
	_r(-1140, -500, 2280, 40, Style.ROCK)
	_r(-1100, -466, 2200, 6, Style.MARBLE)

## The open dome along the top of the room: stars turning slowly, a few joined up.
func _sky() -> void:
	_r(-1100, -460, 2200, 150, Color("120a3a"))
	for i in 90:
		var x := fposmod(Ruins.pick(i, 1) * 2200.0 + _t * 3.0, 2200.0) - 1100.0
		var y := -452.0 + Ruins.pick(i, 2) * 130.0
		var s := 3.0 if i % 4 else 6.0
		_r(snappedf(x, 3), snappedf(y, 3), s, s, Color(Style.LIGHT, 0.35 + 0.45 * absf(sin(_t * 0.8 + i))))
	_r(-1100, -318, 2200, 12, Style.MARBLE)
	_r(-1100, -318, 2200, 4, Style.LIGHT)
	_r(-1100, -306, 2200, 8, Style.ROCK)

func _pillar(x: float) -> void:
	_r(x - 20, -306, 40, 606, Style.ROCK_LIT)
	_r(x - 20, -306, 9, 606, Style.MARBLE.darkened(0.15))
	for i in 3: _r(x - 5 + i * 8, -280, 3, 560, Style.ROCK)
	for y in [-306.0, 282.0]: _r(x - 30, y, 60, 18, Style.MARBLE)

func _door() -> void:
	var at := DOOR
	var arch := [at + Vector2(-80, 0), at + Vector2(-80, -170)]
	for k in 13: arch.append(at + Vector2(-cos(k * PI / 12.0) * 80.0, -170.0 - sin(k * PI / 12.0) * 70.0))
	arch.append(at + Vector2(80, 0))
	draw_colored_polygon(PackedVector2Array(arch), Style.INK.lerp(Style.PINK, 0.35 + 0.05 * sin(_t * 1.6)))
	draw_polyline(PackedVector2Array(arch), Style.LIGHT, 12.0)
	draw_polyline(PackedVector2Array(arch), Style.PINK, 4.0)

func _podium() -> void:
	for i in 3:
		var r := _plinth(i)
		_r(r.position.x, r.position.y, r.size.x, r.size.y, Style.MARBLE.darkened(0.25))
		_r(r.position.x, r.position.y, 14, r.size.y, Style.MARBLE)
		_r(r.position.x - 8, r.position.y, r.size.x + 16, 14, Style.LIGHT)
		_r(r.position.x + 24, r.position.y + 26, r.size.x - 48, 6, MEDALS[i])
		var mid := r.get_center().x
		if i < _names.size():
			for k in 4: _r(mid - 60 + k * 10, r.position.y - 30 - k * 45, 120 - k * 20, 45, Color(MEDALS[i], 0.05))
			Chart.text(self, _names[i], Vector2(mid, r.position.y + 58), 22, Style.INK, HORIZONTAL_ALIGNMENT_CENTER)
			Chart.text(self, Records.shown(records[_names[i]]), Vector2(mid, r.position.y + 82), 20, Style.INK, HORIZONTAL_ALIGNMENT_CENTER)
		else: Chart.text(self, "Nobody yet", Vector2(mid, r.position.y + 58), 18, Style.INK, HORIZONTAL_ALIGNMENT_CENTER)

## Whoever is in the room has their own colour; the rest are grey.
func _screen() -> void:
	var r := Rect2(SCREEN.x - 400, -270, 800, 430)
	_r(r.position.x - 14, r.position.y - 14, r.size.x + 28, r.size.y + 28, Style.MARBLE.darkened(0.2))
	draw_rect(r, Chart.PANEL)
	draw_rect(r, Color(Style.CYAN, 0.35 + 0.45 * busy), false, 4.0)
	Chart.text(self, "ELO, LAST 30 RANKED MATCHES EACH", r.position + Vector2(24, 40), 20, Chart.DIM)
	var lines := []
	var top := _names.slice(0, 8)
	for n in here: if n in _names and not n in top: top.append(n)
	for n in top:
		if records[n].log.size() < 2: continue
		lines.append({"values": records[n].log.slice(-31).map(func(e): return e[1]), "colour": here.get(n, Color("8a7bb8")), "width": 4.0 if here.has(n) else 2.0, "name": n})
	lines.sort_custom(func(a, b): return a.width < b.width)      # the players here on top
	if lines.is_empty(): Chart.text(self, "Play a ranked match to appear here", r.get_center(), 24, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	else: Chart.lines(self, Rect2(r.position + Vector2(78, 66), r.size - Vector2(230, 96)), lines, 18)
	# The lectern in front, with the book on it.
	_r(SCREEN.x - 50, 222, 100, 12, Style.LIGHT)
	_r(SCREEN.x - 14, 234, 28, 66, Style.MARBLE)
	_r(SCREEN.x - 36, 210, 34, 12, Style.CYAN)
	_r(SCREEN.x + 2, 210, 34, 12, Style.PINK)
	for i in 4: _r(SCREEN.x - 200 + i * 26, 294 - i * 8, 400 - i * 52, 8, Color(Style.CYAN, 0.05 + 0.06 * busy))

func _board() -> void:
	draw_rect(BOARD.grow(10.0), Style.MARBLE.darkened(0.2))
	draw_rect(BOARD, Style.INK)
	Chart.text(self, "RECORDS", Vector2(BOARD.get_center().x, BOARD.position.y + 44), 26, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if _feats.is_empty(): Chart.text(self, "Nothing set yet", BOARD.get_center(), 20, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in _feats.size():
		var y := BOARD.position.y + 96 + i * 68
		Chart.text(self, _feats[i][0], Vector2(BOARD.position.x + 24, y), 17, Chart.DIM)
		Chart.text(self, _feats[i][2], Vector2(BOARD.position.x + 24, y + 28), 23)
		Chart.text(self, _feats[i][1], Vector2(BOARD.end.x - 24, y + 28), 26, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
