class_name CrateView extends Node2D
## A loose block: amber, so it never looks like fixed ground. Hung ones show their cables.
var crate: SimCrate
var _drawn := []

func _process(_dt: float) -> void:
	var state := [crate.half, crate.tip, crate.angle, crate.lean, crate.hung]
	if state != _drawn:
		_drawn = state
		queue_redraw()

func _draw() -> void:
	var h := crate.half
	var r := Rect2(-h, h * 2.0)
	if crate.tip > 0:
		# Going over, about the bottom corner on the side it falls to.
		var angle := crate.tip_dir * crate.angle
		var pivot := Vector2(crate.tip_dir * h.x, h.y)
		draw_set_transform(pivot - pivot.rotated(angle), angle)
	elif crate.lean > 0.0:
		# Hit but still up: it sags a little, to show it is about to go.
		var angle := crate.tip_dir * crate.lean / Tuning.TOPPLE_DAMAGE * 0.12
		draw_set_transform(Vector2(0, h.y) - Vector2(0, h.y).rotated(angle), angle)
	if crate.hung:
		for x in [-h.x + 8.0, h.x - 8.0]:
			draw_line(Vector2(x, -h.y), Vector2(x, -h.y - 900.0), Color(Style.GOLD, 0.6), 3.0)
	draw_rect(r, Style.ROCK)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 10)), Style.LIGHT)
	draw_rect(r.grow(-2.5), Style.GOLD, false, 5.0)
	var inner := r.grow(-9.0)
	var along := 0 if inner.size.x >= inner.size.y else 1
	var n := maxi(1, roundi(inner.size[along] / maxf(1.0, inner.size[1 - along])))
	for i in n:
		var cell := inner
		cell.size[along] = inner.size[along] / n
		cell.position[along] += cell.size[along] * i
		draw_line(cell.position, cell.end, Color(Style.GOLD, 0.55), 4.0)
		draw_line(Vector2(cell.end.x, cell.position.y), Vector2(cell.position.x, cell.end.y), Color(Style.GOLD, 0.55), 4.0)
