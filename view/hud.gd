class_name Hud extends Control
## Score strip and big round messages.
var sim: Sim
var names: Array = []
var colours: Array = []
## Dev mode: always shows which map this is. F3 switches it; set to false here before a release.
static var dev := true
var replay := ""               # the caption while the winning blow plays again
var _toasts := []             # [text, seconds left]

func toast(text: String) -> void:
	_toasts.append([text, 4.0])

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _process(dt: float) -> void:
	for t in _toasts: t[1] -= dt
	_toasts = _toasts.filter(func(t): return t[1] > 0.0)
	queue_redraw()

func _text(s: String, at: Vector2, width: float, size_: int, c: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := get_theme_font("font", "Label")
	draw_string_outline(font, at, s, align, width, size_, maxi(8, size_ / 6), Color("1d1226"))
	draw_string(font, at, s, align, width, size_, c)

func _draw() -> void:
	if sim == null: return
	if replay != "":
		_draw_replay()
		return
	var n := sim.fighters.size()
	var w := 330.0
	for f in sim.fighters:
		var x := size.x * 0.5 + (f.id - n * 0.5) * (w + 16)
		var c: Color = colours[f.id]
		draw_style_box(get_theme_stylebox("panel", "PanelContainer"), Rect2(x, 14, w, 74))
		draw_rect(Rect2(x + 12, 28, 10, 46), c if f.alive else c.darkened(0.6))
		_text(tagged(sim, f, names), Vector2(x + 32, 48), w - 44, 24, c.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT)
		var need: int = sim.config.rounds_to_win
		var gap := minf(22.0, (w - 50) / need)
		for i in need:
			draw_circle(Vector2(x + 40 + i * gap, 68), minf(8.0, gap * 0.42), c if i < f.wins else Color("1d1226"))
			# Half a pip for half a round.
			if i == f.wins and f.halves > 0:
				var half := PackedVector2Array()
				for k in 9: half.append(Vector2(x + 40 + i * gap, 68) + Vector2.from_angle(PI * 0.5 + k * PI / 8.0) * minf(8.0, gap * 0.42))
				draw_colored_polygon(half, c)
		if sim.phase != Sim.Phase.PICK: _draw_build(f, x, w)
	if dev and sim.arena_idx >= 0:
		_text("Map %d: %s" % [sim.arena_idx + 1, sim.arena().title], Vector2(0, 162), size.x, 26, Content.accent())
		_draw_score(sim.arena().path)
	# Up out of the way of the rating card.
	var low := size.y - (200 if sim.phase == Sim.Phase.ROUND_END else 40)
	for i in _toasts.size():
		_text(_toasts[i][0], Vector2(0, low - i * 40), size.x, 30, Content.accent())
	var mid := size.y * 0.36
	match sim.phase:
		Sim.Phase.COUNTDOWN:
			_text("Round %d" % sim.round_no, Vector2(0, mid), size.x, 90, Color("fff2de"))
			_text(sim.arena().title, Vector2(0, mid + 54), size.x, 38, Color("cdbad6"))
		Sim.Phase.FIGHT:
			if sim.phase_t < 40: _text("Fight!", Vector2(0, mid), size.x, 120, Content.accent())
			elif sim.phase_t * Tuning.TICK > Tuning.FRAY_AFTER:
				_text(Content.word("fray", "Everyone is unravelling"), Vector2(0, 200), size.x, 36, Color("ff9a86"))
		Sim.Phase.ROUND_END:
			var t := winner_text(sim.round_winner)
			_text(t[0], Vector2(0, mid), size.x, 80, t[1])

## What people here think of this level so far.
func _draw_score(level: String) -> void:
	var votes := Ratings.votes(level)
	if votes == 0: return
	var score := Ratings.score(level)
	var mid := size.x * 0.5
	for i in 5: RateView.star(self, Vector2(mid - 142 + i * 27, 186), 11.0, clampf(score - i, 0.0, 1.0), Content.accent())
	_text("%.1f  (%d vote%s)" % [score, votes, "" if votes == 1 else "s"], Vector2(mid - 6, 193), 300, 20, Color("fff2de"), HORIZONTAL_ALIGNMENT_LEFT)

func _draw_replay() -> void:
	for y in [0.0, size.y - 96.0]: draw_rect(Rect2(0, y, size.x, 96), Color("120a1a"))
	if Time.get_ticks_msec() % 1000 < 650: draw_circle(Vector2(58, 48), 11, Color("ff5a5a"))
	_text("REPLAY", Vector2(84, 60), 400, 36, Color("fff2de"), HORIZONTAL_ALIGNMENT_LEFT)
	_text(replay, Vector2(0, size.y - 36), size.x, 36, Content.accent())
	_text("%s to skip" % Prompts.btn("jump"), Vector2(size.x - 460, 58), 420, 24, Color("cdbad6"), HORIZONTAL_ALIGNMENT_RIGHT)

## Each patch once with a count.
func _draw_build(f: SimFighter, x: float, w: float) -> void:
	var tally := {}
	for id in f.cards: tally[id] = tally.get(id, 0) + 1
	var step := minf(42.0, (w - 38.0) / maxi(1, tally.size() - 1))
	var i := 0
	for id in tally:
		var at := Rect2(x + i * step, 94, 38, 38)
		var pic := Content.icon(id)
		if pic != null: draw_texture_rect(pic, at, false)
		if tally[id] > 1: _text(str(tally[id]), at.position + Vector2(18, 40), 24, 20, Color("fff2de"))
		i += 1

func winner_text(team: int) -> Array:
	if team < 0: return [Content.word("draw", "Everyone burst: nobody scores"), Color("fff2de")]
	var who := []
	var c := Color.WHITE
	for f in sim.fighters:
		if f.team == team:
			who.append(names[f.id])
			c = colours[f.id]
	return [" + ".join(who) + (" win " if who.size() > 1 else " wins ") + ("the round" if sim.full_round else "a half"), c.lightened(0.3)]

## In 2v2, names carry their team letter.
static func tagged(s: Sim, f: SimFighter, all: Array) -> String:
	return ("%s: %s" % ["AB"[f.team], all[f.id]]) if s.is_teams() else all[f.id]
