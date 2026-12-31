class_name ZoneView extends Node2D
## Draws the zones skills leave behind, and the stars and marks over anyone who is stunned or jammed.
const LOOK := {"mend": Color("7ff0a0"), "emp": Color("4d9bff"), "tesla": Color("2ee6ff"), "toxic": Color("a6f04a"), "saw": Color("f4ecff"),
	"nova": Color("a44bff"), "horizon": Color("ff4fd8"), "bomb": Color("ff6a4a")}
var sim: Sim:
	set(to):
		# Another copy of the game, such as the replay: its clouds are new ones.
		sim = to
		for c in _clouds.values(): c.queue_free()
		_clouds.clear()
var fighters: Array[FighterView] = []
var _clouds := {}              # zone id -> its ToxicCloud

func _init() -> void: texture_filter = TEXTURE_FILTER_NEAREST

func _process(_dt: float) -> void:
	queue_redraw()
	if sim == null: return
	var there := {}
	for z in sim.zones:
		if z.kind != "toxic": continue
		there[z.id] = true
		if not _clouds.has(z.id):
			_clouds[z.id] = ToxicCloud.make(z)
			add_child(_clouds[z.id])
		_clouds[z.id].follow(z)
	for id in _clouds.keys():
		if there.has(id): continue
		_clouds[id].queue_free()
		_clouds.erase(id)

## A ring of square dots, in keeping with the pixel art.
func _dots(at: Vector2, r: float, c: Color, spin: float, size_ := 8.0) -> void:
	var n := maxi(8, int(r / 9.0))
	for i in n:
		draw_rect(Rect2((at + Vector2.from_angle(spin + i * TAU / n) * r).snappedf(4.0) - Vector2.ONE * size_ * 0.5, Vector2.ONE * size_), c)

func _draw() -> void:
	if sim == null: return
	self_modulate = Hdr.glow(0.6)
	var t := Time.get_ticks_msec() / 1000.0
	for z in sim.zones:
		if z.kind == "toxic": continue      # a ToxicCloud draws it
		var at: Vector2 = fighters[z.on].position if z.on >= 0 else z.pos
		var c: Color = LOOK[z.kind]
		var left: float = z.life / float(z.span)
		var fade := minf(1.0, minf(left * 5.0, (1.0 - left) * 8.0 + 0.3))
		if z.kind == "bomb":
			var on: bool = z.life / 4 % 2 == 0
			draw_circle(at, 13.0, Style.INK)
			draw_circle(at, 10.0, c if on else Color.WHITE)
			_dots(at, z.radius, Color(c, 0.35), 0.0, 4.0)
			continue
		draw_circle(at, z.radius, Color(c, (0.2 if z.kind in ["nova", "horizon"] else 0.1) * fade))
		_dots(at, z.radius, Color(c, 0.85 * fade), t * (3.0 if z.kind == "saw" else 0.4))
		match z.kind:
			"mend":
				for i in 6:
					var k := fposmod(t * 0.6 + i / 6.0, 1.0)
					var p := at + Vector2(sin(i * 2.4) * z.radius * 0.7, z.radius * (0.5 - k))
					draw_rect(Rect2(p - Vector2(10, 3), Vector2(20, 6)), Color(c, (1.0 - k) * fade))
					draw_rect(Rect2(p - Vector2(3, 10), Vector2(6, 20)), Color(c, (1.0 - k) * fade))
			"emp":
				for i in 3: _dots(at, z.radius * fposmod(t * 0.5 + i / 3.0, 1.0), Color(c, 0.4 * fade), 0.0, 5.0)
			"tesla":
				for i in 5:
					var p := at
					var way := i * TAU / 5.0 + floorf(t * 9.0) * 1.7
					for k in 5:
						var q := at + Vector2.from_angle(way + sin(k * 9.1 + floorf(t * 14.0) + i) * 0.35) * z.radius * (k + 1) / 5.0
						draw_line(p, q, Color(c, 0.8 * fade), 4.0)
						p = q
			"saw":
				for i in 10:
					var a := t * 9.0 + i * TAU / 10.0
					draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(a) * (z.radius - 18.0), at + Vector2.from_angle(a + 0.35) * (z.radius - 18.0), at + Vector2.from_angle(a + 0.3) * (z.radius + 14.0)]), Color(c, fade))
			"nova", "horizon":
				for i in 4: _dots(at, z.radius * (1.0 - fposmod(t * 0.9 + i / 4.0, 1.0)), Color(c, 0.6 * fade), i + t, 7.0)
				if z.kind == "nova":
					draw_circle(at, 26.0 * (1.2 - left), c)
					draw_circle(at, 20.0 * (1.2 - left), Style.INK)
	for f in sim.fighters:
		if not f.alive or f.id >= fighters.size(): continue
		var at: Vector2 = fighters[f.id].position
		if f.daze_t > 0:
			for i in 4:
				var p := at + Vector2(cos(t * 6.0 + i * TAU / 4.0) * 34.0, -f.half.y - 8.0 + sin(t * 6.0 + i * TAU / 4.0) * 9.0)
				draw_rect(Rect2(p - Vector2(8, 2), Vector2(16, 4)), Color("ffe27a"))
				draw_rect(Rect2(p - Vector2(2, 8), Vector2(4, 16)), Color("ffe27a"))
		if f.mute_t > 0:
			draw_line(at + Vector2(-30, -30), at + Vector2(30, 30), Color("ff4fd8"), 7.0)
			draw_line(at + Vector2(30, -30), at + Vector2(-30, 30), Color("ff4fd8"), 7.0)
		if f.stats.siphon > 0.0 or f.stats.chill > 0.0:
			_dots(at, Powers.AURA, Color("ff4f9a") if f.stats.siphon > 0.0 else Color("9df4ff"), t * 0.2, 4.0)
		if f.still_t > 40: draw_arc(at, 62.0, -PI * 0.5, -PI * 0.5 + TAU * f.still_t / Powers.STILL, 32, LOOK.horizon, 6.0)
