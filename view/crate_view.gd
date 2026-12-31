class_name CrateView extends Node2D
## A loose block. Squat ones are dark glass cubes with a sliced sunset inside, long ones are light rails, and tall ones
## are marble columns. All are trimmed in gold, which only things that move wear, so they never look like fixed ground.
const HOT := Color("ff5ab0")
const DUSK := Color("6a2fb0")
const GLASS := Color("1d0f45")
const SHADOW := Color("8f7bd0")
var crate: SimCrate
var roof := -INF                  # how high the cord of a hanging lamp goes
var _drawn := []
var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	if crate.kind != "":
		queue_redraw()      # screens flicker and water bubbles
		return
	var state := [crate.half, crate.tip, crate.angle, crate.lean, crate.hung, int(_t * 8.0) if crate.hung else 0, crate.fuse]
	if state != _drawn:
		_drawn = state
		queue_redraw()

func _draw() -> void:
	var h := crate.half
	var base := Transform2D.IDENTITY
	if crate.tip > 0:
		# Going over, about the bottom corner on the side it falls to.
		var angle := crate.tip_dir * crate.angle
		var pivot := Vector2(crate.tip_dir * h.x, h.y)
		base = Transform2D(angle, pivot - pivot.rotated(angle))
	elif crate.lean > 0.0:
		# Hit but still up: it sags a little, to show it is about to go.
		var angle := crate.tip_dir * crate.lean / Tuning.TOPPLE_DAMAGE * 0.12
		base = Transform2D(angle, Vector2(0, h.y) - Vector2(0, h.y).rotated(angle))
	if crate.kind != "":
		_item(base)
		return
	if crate.hung: _cables(h)
	draw_set_transform_matrix(base)
	if crate.stuff != "":
		ShipArt.cargo(self, crate)
		return
	if crate.home_half.y >= crate.home_half.x * 2.0:
		# Once it has fallen it is the same column on its side.
		if h.x > h.y:
			draw_set_transform_matrix(base * Transform2D(crate.tip_dir * PI * 0.5, Vector2.ZERO))
			h = Vector2(h.y, h.x)
		_column(h)
	elif h.x >= h.y * 2.0: _rail(h)
	else: _cube(h)

func _item(base: Transform2D) -> void:
	if crate.hung:
		# One cord up to the ceiling, and the small block that lets go when it is shot.
		draw_line(Vector2(0, -crate.half.y), Vector2(0, maxf(roof - crate.pos.y, -crate.half.y - 900.0)), Style.GOLD, 5.0)
		var r := Rect2(crate.peg - SimCrate.PEG * 0.5, SimCrate.PEG)
		draw_rect(r, GLASS)
		draw_rect(r, Style.GOLD, false, 4.0)
		draw_rect(r.grow(-9.0), HOT.lerp(Style.LIGHT, 0.25 + 0.25 * sin(_t * 4.0)))
	var h := crate.home_half
	# Once it has fallen over it is the same thing on its side.
	if crate.half != h: base = base * Transform2D(crate.tip_dir * PI * 0.5, Vector2.ZERO)
	draw_set_transform_matrix(base)
	ItemArt.draw(self, crate.kind, h, _t, crate.hung)
	var full: float = ArenaItem.KINDS[crate.kind][1]
	if crate.hp < full: ItemArt.cracks(self, h, 1.0 - crate.hp / full)
	draw_rect(Rect2(-h, h * 2.0).grow(1.0), Color(Style.GOLD, 0.2), false, 2.0)

## Two cables from its corners meet at the small block it hangs from: one shot there and it falls.
func _cables(h: Vector2) -> void:
	var top := crate.peg
	for x in [-h.x + 9.0, h.x - 9.0]:
		var foot := Vector2(x, -h.y)
		var tie := top + Vector2(signf(x) * 10.0, SimCrate.PEG.y * 0.5)
		draw_line(foot, tie, Color(Style.GOLD, 0.45), 2.0)
		# Beads of light run up to it.
		var n := int(foot.distance_to(tie) / 26.0)
		for i in n:
			var p := foot.lerp(tie, (i + fposmod(int(_t * 8.0) / 8.0, 1.0)) / n)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(Style.GOLD, 0.9))
		draw_rect(Rect2(x - 7, -h.y - 7, 14, 9), Style.GOLD)
	var r := Rect2(top - SimCrate.PEG * 0.5, SimCrate.PEG)
	var beat := 0.5 + 0.5 * sin(int(_t * 8.0) / 8.0 * 4.0)
	draw_rect(r.grow(5.0), Color(HOT, 0.12 + 0.14 * beat))
	draw_rect(r, GLASS)
	draw_rect(r, Style.GOLD, false, 4.0)
	draw_rect(r.grow(-9.0), HOT.lerp(Style.LIGHT, beat * 0.5))

## Bands of dusk from top to bottom, then the gold trim: corners only, joined by a thin line.
func _shell(h: Vector2, corner: float) -> void:
	var bands := 6
	for i in bands: draw_rect(Rect2(-h.x, -h.y + h.y * 2.0 * i / bands, h.x * 2.0, h.y * 2.0 / bands + 0.5), GLASS.lerp(DUSK, pow(i / float(bands - 1), 1.6) * 0.75))
	draw_rect(Rect2(-h, h * 2.0).grow(-2.0), Color(HOT, 0.8), false, 2.0)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var at := Vector2(h.x * sx, h.y * sy)
			draw_rect(Rect2(at, Vector2(-corner * sx, -5 * sy)).abs(), Style.GOLD)
			draw_rect(Rect2(at, Vector2(-5 * sx, -corner * sy)).abs(), Style.GOLD)
	draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 5), Style.GOLD.lerp(Style.LIGHT, 0.55))

func _cube(h: Vector2) -> void:
	_shell(h, minf(h.x, h.y) * 0.55)
	# The sun, one row of pixels at a time, with slits that widen towards the bottom.
	var r := minf(h.x, h.y) * 0.56
	var step := maxf(3.0, roundf(r / 8.0))
	var y := -r
	var n := 0
	while y < r:
		var k := (y + r) / (r * 2.0)
		if not (k > 0.5 and n % 3 == 2) and not (k > 0.8 and n % 2 == 0):
			var w := roundf(sqrt(maxf(0.0, r * r - (y + step * 0.5) * (y + step * 0.5))) / step) * step
			draw_rect(Rect2(-w, y, w * 2.0, step), Style.GOLD.lerp(HOT, k))
		y += step
		n += 1
	# A glint across the glass.
	draw_colored_polygon(PackedVector2Array([Vector2(-h.x + 8, -h.y + 9 + h.y * 0.7), Vector2(-h.x + 8, -h.y + 9 + h.y * 0.35), Vector2(-h.x + 8 + h.x * 0.35, -h.y + 9), Vector2(-h.x + 8 + h.x * 0.7, -h.y + 9)]), Color(Style.LIGHT, 0.13))

func _rail(h: Vector2) -> void:
	_shell(h, minf(h.y, 24.0))
	# Chevrons pointing out from the middle.
	var s := h.y * 0.42
	var n := int((h.x - 24.0) / (s * 2.2))
	for i in range(1, n + 1):
		var c := Style.GOLD.lerp(HOT, i / float(n))
		for way in [-1.0, 1.0]:
			var x: float = way * i * s * 2.2
			draw_polyline(PackedVector2Array([Vector2(x - s * 0.5 * way, -s), Vector2(x + s * 0.5 * way, 0), Vector2(x - s * 0.5 * way, s)]), c, 4.0)
	draw_rect(Rect2(-s * 0.55, -s * 0.55, s * 1.1, s * 1.1), Style.GOLD)

func _column(h: Vector2) -> void:
	var cap := minf(16.0, h.y * 0.18)
	var w := h.x - 4.0
	draw_rect(Rect2(-w, -h.y + cap, w * 2.0, (h.y - cap) * 2.0), Style.MARBLE)
	# Fluting: lit from the left, falling into violet, with one neon groove.
	var flutes := 5
	for i in flutes:
		var x := -w + w * 2.0 * i / flutes
		draw_rect(Rect2(x, -h.y + cap, w * 2.0 / flutes * 0.55, (h.y - cap) * 2.0), Style.LIGHT.lerp(SHADOW, i / float(flutes - 1)))
	draw_rect(Rect2(w * 0.12, -h.y + cap, 3, (h.y - cap) * 2.0), HOT)
	for sy in [-1.0, 1.0]:
		draw_rect(Rect2(-h.x, -h.y if sy < 0.0 else h.y - cap, h.x * 2.0, cap), Style.LIGHT)
		draw_rect(Rect2(-h.x, (-h.y + cap - 5.0) if sy < 0.0 else h.y - cap, h.x * 2.0, 5), Style.GOLD)
	draw_rect(Rect2(-h, h * 2.0).grow(-1.0), Color(Style.GOLD, 0.75), false, 2.0)
