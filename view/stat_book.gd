class_name StatBook extends Control
## Everyone's numbers, full screen: the ranking down the left, and pages of graphs for whoever is chosen in it.
## Left and right turn the page, up and down change player, jump changes how far back the graphs go.
signal back
const PAGES := ["Overview", "Rating", "Fighting", "Characters", "Maps & upgrades", "Rivals"]
const SPANS := [20, 50, 0]      # matches shown; 0 is all of them
const SHOWN := 13               # names that fit in the ranking
const PAGE := Rect2(470, 190, 1390, 790)
var records := {}
var names := []
var who := 0
var page := 0
var span := 0
var dev: LocalInput
var _skins := []                # on the Characters page, one per class
var _all := {}                  # patches

func _init(first := "", dev_: LocalInput = null) -> void:
	records = Records.load_all()
	names = Records.ranking(records)
	who = maxi(0, names.find(first))
	dev = dev_

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_all = Content.patches()
	for id in Content.classes():
		var s = load(Content.asset("res://content/classes/%s/skin.tscn" % id)).instantiate()
		add_child(s)
		s.scale = Vector2.ONE * 1.9
		s.set_dye(Style.CYAN)
		_skins.append(s)

func nav(dx: int, dy: int, ok: bool, no: bool) -> void:
	if no:
		back.emit()
		return
	page = posmod(page + dx, PAGES.size())
	if not names.is_empty(): who = posmod(who + dy, names.size())
	if ok: span = posmod(span + 1, SPANS.size())

func _process(dt: float) -> void:
	for i in _skins.size():
		_skins[i].visible = page == 3 and not names.is_empty()
		_skins[i].position = _corner() + Vector2(PAGE.position.x + 172 + i * 351, PAGE.position.y + 180)
		_skins[i].animate("idle", Vector2.ZERO, Vector2(0.96, 0.28), dt)
	queue_redraw()

## The pages are laid out for 1920 x 1080 and sit in the middle of wider screens.
func _corner() -> Vector2: return (size - Vector2(1920, 1080)) * 0.5

func _last(list: Array) -> Array: return list if SPANS[span] == 0 else list.slice(-SPANS[span])

func _span_name(n: int) -> String:
	return "All %d" % n if SPANS[span] == 0 or n < SPANS[span] else "Last %d" % SPANS[span]

static func _n(p: Dictionary, k: String) -> float: return p.stats.get(k, 0.0)
static func percent(a: float, b: float) -> String: return "%d%%" % roundi(100.0 * a / b) if b > 0.0 else "-"
static func ratio(a: float, b: float) -> String: return "%.2f" % (a / b) if b > 0.0 else "-"

static func big(v: float) -> String:
	return "%.1fM" % (v / 1e6) if v >= 1e6 else "%.1fK" % (v / 1e3) if v >= 1e4 else str(roundi(v))

static func clock(seconds: float) -> String:
	var m := int(seconds / 60.0)
	return "%dh %dm" % [m / 60, m % 60] if m >= 60 else "%dm" % m

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Hdr.veil(Color("0c0620fc")))
	draw_set_transform(_corner())
	Chart.text(self, "HALL OF RECORDS", Vector2(60, 84), 40)
	if names.is_empty():
		Chart.text(self, "Nobody here yet", Vector2(960, 480), 40, Chart.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		Chart.text(self, "Give yourself a name in Settings and play a match", Vector2(960, 530), 24, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		Chart.text(self, "%s to close" % Prompts.btn("block", dev), Vector2(960, 1040), 20, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_ranking()
	_tabs()
	var p: Dictionary = records[names[who]]
	match page:
		0: _overview(p)
		1: _rating(p)
		2: _fighting(p)
		3: _characters(p)
		4: _maps(p)
		5: _rivals(p)
	var help := "Left and right: page     Up and down: player     %s: close" % Prompts.btn("block", dev)
	if page < 3: help = "%s: how far back     " % Prompts.btn("jump", dev) + help
	Chart.text(self, help, Vector2(960, 1040), 20, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)

func _tabs() -> void:
	var x := PAGE.position.x
	for i in PAGES.size():
		var w := Chart.font().get_string_size(PAGES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		Chart.text(self, PAGES[i], Vector2(x, 150), 24, Chart.TEXT if i == page else Chart.DIM)
		if i == page: draw_rect(Rect2(x, 162, w, 4), Content.accent())
		x += w + 44

func _ranking() -> void:
	Chart.panel(self, Rect2(60, 130, 370, 850), "Ranking", "Elo")
	var from := clampi(who - SHOWN / 2, 0, maxi(0, names.size() - SHOWN))
	for i in range(from, mini(names.size(), from + SHOWN)):
		var p: Dictionary = records[names[i]]
		var y := 222.0 + (i - from) * 56.0
		if i == who:
			draw_rect(Rect2(68, y - 34, 354, 50), Color(Content.accent(), 0.2))
			draw_rect(Rect2(68, y - 34, 4, 50), Content.accent())
		var ranked: bool = p.matches > 0
		if ranked and i < 3: draw_circle(Vector2(100, y - 8), 15.0, HallArt.MEDALS[i])
		Chart.text(self, str(i + 1) if ranked else "-", Vector2(100, y), 20, Style.INK if ranked and i < 3 else Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		Chart.text(self, names[i], Vector2(132, y), 23, Chart.TEXT if ranked or i == who else Chart.DIM)
		Chart.text(self, Records.shown(p) if ranked else "unranked", Vector2(406, y), 23 if ranked else 17, Chart.TEXT if ranked else Chart.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	Chart.text(self, "? means the rating is still a guess", Vector2(84, 958), 17, Chart.DIM)

## A page's own patch of the screen, measured from its corner.
func _at(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(PAGE.position + Vector2(x, y), Vector2(w, h))

## The space for a graph inside a panel: room for its title, its numbers and its dates.
static func _inside(r: Rect2, right := 34.0) -> Rect2: return Rect2(r.position + Vector2(78, 66), r.size - Vector2(78 + right, 112))

func _nothing(r: Rect2, what: String) -> void:
	Chart.text(self, what, r.get_center() + Vector2(0, 12), 20, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)

## `count` tiles in a row.
func _tiles(y: float, h: float, list: Array, size_ := 40) -> void:
	var w := (PAGE.size.x - 14.0 * (list.size() - 1)) / list.size()
	for i in list.size(): Chart.tile(self, _at(i * (w + 14.0), y, w, h), list[i][0], list[i][1], list[i][2], size_)

func _elo_line(p: Dictionary, r: Rect2, band := false) -> void:
	var log_ := _last(p.log)
	Chart.panel(self, r, "Elo", "%s ranked results" % _span_name(p.log.size() - 1) if p.log.size() > 1 else "")
	if p.log.size() < 2:
		_nothing(r, "Play a ranked match to start this graph")
		return
	var line := {"values": log_.map(func(e): return e[1]), "colour": Chart.GOOD, "name": str(roundi(log_[-1][1]))}
	if band: line.band = log_.map(func(e): return e[2])
	var g := _inside(r, 96.0)
	Chart.lines(self, g, [line])
	Chart.days(self, g, log_[0][0], log_[-1][0])

func _overview(p: Dictionary) -> void:
	var last: float = p.log[-1][3] if p.log.size() > 1 else 0.0
	_tiles(0, 140, [
		["Elo", Records.shown(p), "%+d last time" % roundi(last) if p.log.size() > 1 else "no ranked matches yet"],
		["Best Elo", str(roundi(p.peak)) if p.matches > 0 else "-", ""],
		["Ranked wins", percent(p.wins, p.matches), "%d won, %d lost" % [p.wins, p.losses]],
		["All wins", percent(_n(p, "won"), _n(p, "matches")), "%d of %d matches" % [_n(p, "won"), _n(p, "matches")]],
		["Kills per death", ratio(_n(p, "kills"), _n(p, "deaths")), "%s to %s" % [big(_n(p, "kills")), big(_n(p, "deaths"))]],
		["Time fighting", clock(_n(p, "seconds")), ""]])
	_elo_line(p, _at(0, 154, 880, 636))
	var r := _at(894, 154, 496, 250)
	Chart.panel(self, r, "Form", "latest on the right")
	var form: Array = p.history.slice(-10)
	if form.is_empty(): _nothing(r, "No finished matches yet")
	for i in form.size():
		var box := Rect2(r.position.x + 24 + i * 45, r.position.y + 76, 39, 39)
		draw_rect(box, Chart.GOOD if form[i].won else Chart.BAD)
		Chart.text(self, "W" if form[i].won else "L", box.get_center() + Vector2(0, 8), 22, Style.INK, HORIZONTAL_ALIGNMENT_CENTER)
	if not form.is_empty():
		Chart.text(self, "Winning streak now %d, best %d" % [_n(p, "streak"), _n(p, "best_streak")], r.position + Vector2(24, 164), 20)
		var firsts: int = p.history.filter(func(h): return h.place == 1).size()
		Chart.text(self, "First place in %d of the last %d" % [firsts, p.history.size()], r.position + Vector2(24, 200), 20)
	r = _at(894, 418, 496, 372)
	Chart.panel(self, r, "In short")
	var id := Records.favourite(p)
	var facts := [["Mostly plays", Content.classes()[id].name if id != "" else "-"], ["Best map", _best(p.maps, func(m): return m.title, 3)],
		["Best upgrade", _best(p.cards, func(_c): return "", 2)], ["Beats most", _foe(p, "kills", "deaths")], ["Nemesis", _foe(p, "deaths", "kills")], ["Hardest hit", str(roundi(_n(p, "best_hit")))]]
	for i in facts.size():
		var y := r.position.y + 86 + i * 50
		Chart.text(self, facts[i][0], Vector2(r.position.x + 24, y), 20, Chart.DIM)
		Chart.text(self, facts[i][1], Vector2(r.end.x - 24, y), 20, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

## The highest share won among those tried at least a few times.
func _best(table: Dictionary, title: Callable, least: int) -> String:
	var top := ""
	for k in table:
		if table[k].n >= least and (top == "" or float(table[k].won) / table[k].n > float(table[top].won) / table[top].n): top = k
	if top == "": return "-"
	var t: String = title.call(table[top])
	return t if t != "" else _all[top].name if _all.has(top) else top.capitalize()

## Whoever is furthest ahead one way or the other.
func _foe(p: Dictionary, a: String, b: String) -> String:
	var top := ""
	var most := 0
	for n in p.foes:
		if n in ["Bots", "Guests"]: continue
		var by := int(p.foes[n].get(a, 0) - p.foes[n].get(b, 0))
		if by > most:
			most = by
			top = n
	return "%s (%d ahead)" % [top, most] if top != "" and a == "kills" else "%s (%d behind)" % [top, most] if top != "" else "-"

func _rating(p: Dictionary) -> void:
	var r := _at(0, 0, 1390, 440)
	_elo_line(p, r, true)
	if p.log.size() < 2: return
	Chart.text(self, "The shading is how unsure it still is", r.position + Vector2(86, 37), 17, Chart.DIM)
	var log_ := _last(p.log.slice(1))
	r = _at(0, 454, 900, 336)
	Chart.panel(self, r, "Won and lost each match")
	Chart.key(self, Vector2(r.end.x - 24, r.position.y + 37), "Elo gained", "Elo lost")
	var g := _inside(r)
	Chart.columns(self, g, log_.map(func(e): return maxf(0.0, e[3])), log_.map(func(e): return maxf(0.0, -e[3])))
	Chart.days(self, g, log_[0][0], log_[-1][0])
	var steps: Array = p.log.slice(1).map(func(e): return e[3])
	var place := names[who] as String
	var ranked := names.filter(func(n): return records[n].matches > 0)
	r = _at(914, 454, 476, 336)
	Chart.panel(self, r, "In numbers")
	var facts := [["Rank", "%d of %d" % [ranked.find(place) + 1, ranked.size()]], ["Best Elo", str(roundi(p.peak))], ["Below the best by", str(roundi(p.peak - p.elo))],
		["Most gained at once", "%+d" % roundi(maxf(0.0, steps.max()))], ["Most lost at once", "%d" % roundi(minf(0.0, steps.min()))],
		["Likely between", "%d and %d" % [roundi(p.elo - Records.rd_now(p, Time.get_unix_time_from_system())), roundi(p.elo + Records.rd_now(p, Time.get_unix_time_from_system()))]]]
	for i in facts.size():
		var y := r.position.y + 82 + i * 44
		Chart.text(self, facts[i][0], Vector2(r.position.x + 24, y), 20, Chart.DIM)
		Chart.text(self, facts[i][1], Vector2(r.end.x - 24, y), 20, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

func _fighting(p: Dictionary) -> void:
	var rounds := _n(p, "rounds")
	var minutes := _n(p, "seconds") / 60.0
	_tiles(0, 124, [["Kills", big(_n(p, "kills")), "%s a round" % ratio(_n(p, "kills"), rounds)], ["Deaths", big(_n(p, "deaths")), "%d by falling" % _n(p, "falls")],
		["Rounds won", percent(_n(p, "rounds_won"), rounds), "%d of %d" % [_n(p, "rounds_won"), rounds]], ["Most kills in a round", str(roundi(_n(p, "best_round"))), ""],
		["Hardest hit", str(roundi(_n(p, "best_hit"))), ""]], 34)
	_tiles(138, 124, [["Damage a minute", big(_n(p, "damage") / minutes) if minutes > 0.0 else "-", "%s in all" % big(_n(p, "damage"))],
		["Damage a shot", "%.1f" % (_n(p, "damage") / _n(p, "shots")) if _n(p, "shots") > 0.0 else "-", "%s shots" % big(_n(p, "shots"))],
		["Damage dealt / taken", ratio(_n(p, "damage"), _n(p, "taken")), ""], ["Bullets landed", big(_n(p, "hits")), ""], ["Shots reflected", big(_n(p, "reflects")), ""]], 34)
	var list := _last(p.history)
	for i in 2:
		var r := _at(i * 702, 276, 688, 514)
		Chart.panel(self, r, ["Kills and deaths", "Damage"][i])
		if list.is_empty():
			_nothing(r, "No finished matches yet")
			continue
		var up: String = ["kills", "damage"][i]
		var down: String = ["deaths", "taken"][i]
		Chart.key(self, Vector2(r.end.x - 24, r.position.y + 37), ["Kills", "Dealt"][i], ["Deaths", "Taken"][i])
		var g := _inside(r)
		Chart.columns(self, g, list.map(func(h): return h[up]), list.map(func(h): return h[down]))
		Chart.days(self, g, list[0].t, list[-1].t)
		Chart.text(self, "%s matches" % _span_name(p.history.size()), Vector2(g.get_center().x, g.end.y + 28), 16, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)

func _characters(p: Dictionary) -> void:
	var i := 0
	for id in Content.classes():
		var c: Dictionary = Content.classes()[id]
		var d: Dictionary = p.classes.get(id, {})
		var r := _at(i * 351, 0, 337, 790)
		Chart.panel(self, r)
		var mid := r.get_center().x
		Chart.text(self, c.name, Vector2(mid, r.position.y + 340), 32, Chart.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		Chart.text(self, c.role, Vector2(mid, r.position.y + 372), 19, Chart.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		var x := r.position.x + 28
		var n: float = d.get("n", 0)
		Chart.text(self, "Matches won", Vector2(x, r.position.y + 440), 19, Chart.DIM)
		Chart.text(self, percent(d.get("won", 0), n), Vector2(r.end.x - 28, r.position.y + 440), 24, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		Chart.meter(self, Rect2(x, r.position.y + 456, r.size.x - 56, 16), d.get("won", 0) / n if n > 0.0 else 0.0)
		var played := _n(p, "as_" + id)
		var rows := [["Matches played", str(roundi(played))], ["Share of matches", percent(played, _n(p, "matches"))], ["Kills", str(int(d.get("kills", 0)))],
			["Deaths", str(int(d.get("deaths", 0)))], ["Kills per death", ratio(d.get("kills", 0), d.get("deaths", 0))]]
		for k in rows.size():
			var y := r.position.y + 532 + k * 48
			Chart.text(self, rows[k][0], Vector2(x, y), 19, Chart.DIM)
			Chart.text(self, rows[k][1], Vector2(r.end.x - 28, y), 22, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		i += 1

func _maps(p: Dictionary) -> void:
	_table(_at(0, 0, 688, 790), "Rounds won on each map", "most played first", p.maps, func(k): return p.maps[k].get("title", k), "Finish a round to start this list")
	_table(_at(702, 0, 688, 790), "Matches won with each upgrade", "most used first", p.cards, func(k): return _all[k].name if _all.has(k) else k.capitalize(), "Finish a match holding an upgrade to start this list")

func _table(r: Rect2, title: String, note: String, table: Dictionary, called: Callable, empty: String) -> void:
	Chart.panel(self, r, title, note)
	if table.is_empty():
		_nothing(r, empty)
		return
	var keys := table.keys()
	keys.sort_custom(func(a, b): return table[a].n > table[b].n if table[a].n != table[b].n else str(a) < str(b))
	for i in mini(12, keys.size()):
		var t: Dictionary = table[keys[i]]
		var y := r.position.y + 96 + i * 57
		Chart.text(self, called.call(keys[i]), Vector2(r.position.x + 24, y), 20, Chart.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 250)
		Chart.meter(self, Rect2(r.position.x + 286, y - 15, 210, 16), float(t.won) / t.n)
		Chart.text(self, percent(t.won, t.n), Vector2(r.position.x + 570, y), 20, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		Chart.text(self, "%d of %d" % [t.won, t.n], Vector2(r.end.x - 24, y), 17, Chart.DIM, HORIZONTAL_ALIGNMENT_RIGHT)

func _rivals(p: Dictionary) -> void:
	var r := PAGE
	Chart.panel(self, r, "Against everyone they have met")
	var all := {}
	for n in p.vs: all[n] = true
	for n in p.foes: all[n] = true
	if all.is_empty():
		_nothing(r, "No rivals yet")
		return
	var met := func(n: String) -> float:
		var v := Records.versus(records, names[who], n)
		return (v.w + v.l + v.d) * 1000.0 + p.foes.get(n, {}).get("kills", 0) + p.foes.get(n, {}).get("deaths", 0)
	var list := all.keys()
	list.sort_custom(func(a, b): return met.call(a) > met.call(b))
	var x := r.position.x
	Chart.key(self, Vector2(r.end.x - 24, r.position.y + 37), "Won, or killed them", "Lost, or killed by them")
	for h in [["Rival", 24.0], ["Ranked matches", 300.0], ["Kills", 700.0], ["Chance to win next time", 1100.0]]: Chart.text(self, h[0], Vector2(x + h[1], r.position.y + 90), 18, Chart.DIM)
	for i in mini(11, list.size()):
		var n: String = list[i]
		var y := r.position.y + 142 + i * 59
		var v := Records.versus(records, names[who], n)
		var f: Dictionary = p.foes.get(n, {})
		Chart.text(self, n, Vector2(x + 24, y), 24)
		_pair(Vector2(x + 300, y), v.w, v.l)
		_pair(Vector2(x + 700, y), f.get("kills", 0), f.get("deaths", 0))
		if records.has(n) and p.matches > 0 and records[n].matches > 0:
			Chart.meter(self, Rect2(x + 1100, y - 16, 170, 16), Records.chance(p, records[n]))
			Chart.text(self, "%d%%" % roundi(Records.chance(p, records[n]) * 100.0), Vector2(r.end.x - 24, y), 20, Chart.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		else: Chart.text(self, "-", Vector2(x + 1100, y), 20, Chart.DIM)

func _pair(at: Vector2, a: float, b: float) -> void:
	Chart.split(self, Rect2(at.x, at.y - 16, 220, 16), a, b)
	Chart.text(self, "%d - %d" % [a, b], at + Vector2(236, 0), 20)
