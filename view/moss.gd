class_name Moss
## Moss, leaves and blossom for old stone. Everything draws onto whatever node asks.
const DARK := Color("1f6b57")
const MID := Color("3fbf9f")
const PALE := Color("7ff0c0")

## Smooth ups and downs along a line, from 0 to 1.
static func _drift(x: float, s: float) -> float:
	var i := floorf(x)
	return lerpf(Ruins.pick(i, s), Ruins.pick(i + 1.0, s), smoothstep(0.0, 1.0, x - i))

## Moss creeping along an edge and down over the face below it: thick in places, thinning to nothing in others.
## `cover` is roughly how much of the edge it has taken, `deep` how far down it reaches at its thickest.
static func creep(on: CanvasItem, edge: Array, deep: float, cover: float, s: float) -> void:
	const PX := 3.0
	var gone := 0.0
	for i in edge.size() - 1:
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[i + 1]
		var long := a.distance_to(b)
		# Down the face of the stone, pulled a little by its own weight.
		var face := (b - a).normalized().orthogonal()
		if face.y < 0.0: face = -face
		face = (face + Vector2(0, 0.6)).normalized()
		for n in ceili(long / PX):
			var l := gone + n * PX
			var here := 0.7 * _drift(l / 34.0, s) + 0.3 * _drift(l / 9.0, s + 5.0) - (1.0 - cover) * 0.75
			if here <= 0.0: continue
			var rows := ceili(minf(here * 2.6, 1.0) * deep / PX * (0.55 + 0.45 * Ruins.pick(l, s)))
			for r in rows:
				var k := r / float(rows)
				if r > 0 and Ruins.pick(l, r + s) < k * 0.45: continue      # frays out at the bottom
				var tone := k + 0.35 * (Ruins.pick(r, l + s) - 0.5)
				var c := PALE.lerp(MID, 0.45) if tone < 0.12 else MID.darkened(0.12) if tone < 0.4 else MID.lerp(DARK, 0.6) if tone < 0.7 else DARK
				on.draw_rect(Rect2((a.lerp(b, n * PX / long) + face * (r - 0.6) * PX).snappedf(PX), Vector2(PX, PX)), c)
		gone += long

## `turn` sets how the petals lie; keep it fixed for a flower that moves, or it will spin.
static func flower(on: CanvasItem, at: Vector2, r: float, c: Color, turn := 0.0) -> void:
	on.draw_circle(at + Vector2(-r * 0.9, r * 0.8), r * 0.5, MID)
	on.draw_circle(at + Vector2(r, r * 0.6), r * 0.45, DARK)
	for i in 5:
		var a := -PI / 2.0 + i * TAU / 5.0 + turn
		on.draw_circle(at + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.48, c if i % 2 else c.lightened(0.22))
	on.draw_circle(at, r * 0.32, Style.GOLD)

## A round of small leaves.
static func leaves(on: CanvasItem, at: Vector2, r: float, s: float) -> void:
	for i in 7:
		var a := i * 2.4 + s
		on.draw_circle(at + Vector2(cos(a), sin(a) * 0.8) * r * (0.3 + 0.7 * Ruins.pick(i, s)), r * 0.36, [DARK, MID, MID.darkened(0.2), PALE][i % 4])
