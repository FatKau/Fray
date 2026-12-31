class_name ItemArt
## Draws the office furniture. h is half its size, and the middle is at zero.
const WOOD := Color("8a5a78")
const WOOD_DARK := Color("5c3a5e")
const GREY := Color("8f8ab8")
const DARK := Color("2b2444")
const SCRAPS := {"desk": WOOD, "computer": Color("7df9ff"), "chair": Color("ff71ce"), "cabinet": GREY, "printer": Color("d9d6f5"), "lamp": Color("ffd23f"),
	"cooler": Color("7ac8ff"), "plant": Color("4fc07a"), "bin": GREY, "vending": Color("ff5a7a"), "sofa": Color("7a5ad8"), "paper": Color("f4ecff"), "coffee": Color("c08a6a"), "books": Color("ff9a6a"),
	"whiteboard": Color("f4ecff"), "boxes": Color("d3a474"), "fan": Color("7df9ff"), "phone": Color("ff7a92"), "tank": Color("4a9ad8"), "shredder": Color("f4ecff"), "extinguisher": Color("f4ecff"), "trophy": Color("f0c040")}

static func draw(on: CanvasItem, kind: String, h: Vector2, t: float, lit := true) -> void:
	var box := Rect2(-h, h * 2.0)
	match kind:
		"desk":
			on.draw_rect(Rect2(-h.x + 14, -h.y + 14, h.x * 2.0 - 28, 34), WOOD_DARK)
			for x in [-h.x + 8, h.x - 22]: on.draw_rect(Rect2(x, -h.y + 12, 14, h.y * 2.0 - 12), WOOD)
			on.draw_rect(Rect2(h.x - 76, -h.y + 14, 54, 52), WOOD.darkened(0.15))
			for y in [24, 48]: on.draw_rect(Rect2(h.x - 58, -h.y + y, 18, 4), Style.GOLD)
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 14), WOOD.lightened(0.2))
		"computer":
			on.draw_rect(Rect2(-24, h.y - 8, 48, 8), GREY)
			on.draw_rect(Rect2(-6, h.y - 20, 12, 14), GREY)
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 48), DARK)
			on.draw_rect(Rect2(-h.x + 5, -h.y + 5, h.x * 2.0 - 10, 38), Color("123a5a"))
			for i in 4: on.draw_rect(Rect2(-h.x + 10, -h.y + 10 + i * 8, 14.0 + 30.0 * fposmod(sin(i * 5.3 + floorf(t * 1.5)) * 9.7, 1.0), 4), Style.CYAN if i % 2 else Style.PINK)
		"chair":
			var c := Color("c04a9a")
			on.draw_rect(Rect2(-h.x + 2, -h.y, 14, 58), c)
			on.draw_rect(Rect2(-h.x + 2, -h.y + 50, h.x * 2.0 - 6, 14), c.lightened(0.15))
			on.draw_rect(Rect2(-4, -h.y + 64, 8, 20), GREY)
			on.draw_rect(Rect2(-24, h.y - 18, 48, 6), GREY)
			for x in [-22, 0, 22]: on.draw_circle(Vector2(x, h.y - 6), 6.0, DARK.lightened(0.25))
		"cabinet":
			on.draw_rect(box, GREY.darkened(0.25))
			for i in 4:
				var r := Rect2(-h.x + 5, -h.y + 6 + i * (h.y * 2.0 - 8) / 4.0, h.x * 2.0 - 10, (h.y * 2.0 - 8) / 4.0 - 5)
				on.draw_rect(r, GREY)
				on.draw_rect(Rect2(r.get_center() - Vector2(11, 4), Vector2(22, 6)), DARK)
		"printer":
			on.draw_rect(Rect2(-h.x, -h.y + 14, h.x * 2.0, h.y * 2.0 - 14), Color("b9b4dc"))
			on.draw_rect(Rect2(-h.x + 6, -h.y, h.x * 2.0 - 12, 16), Color("d9d6f5"))
			on.draw_rect(Rect2(-h.x + 12, -h.y + 40, h.x * 2.0 - 24, 9), DARK)
			on.draw_rect(Rect2(-h.x + 26, -h.y + 44, h.x * 2.0 - 52, 8.0 + 16.0 * fposmod(t * 0.4, 1.0)), Color.WHITE)
			on.draw_rect(Rect2(-h.x + 10, -h.y + 76, h.x * 2.0 - 20, 24), Color("9a94c4"))
			for i in 3: on.draw_circle(Vector2(h.x - 40 + i * 13, -h.y + 27), 4.0, [Color("4fc07a"), Style.GOLD, Style.PINK][i])
		"lamp":
			if lit: on.draw_colored_polygon(PackedVector2Array([Vector2(-34, h.y), Vector2(34, h.y), Vector2(190, h.y + 330), Vector2(-190, h.y + 330)]), Hdr.wash(Color(1.0, 0.9, 0.55, 0.07)))
			on.draw_colored_polygon(PackedVector2Array([Vector2(-13, -h.y), Vector2(13, -h.y), Vector2(h.x, h.y - 12), Vector2(-h.x, h.y - 12)]), Color("d85a8a"))
			on.draw_circle(Vector2(0, h.y - 12), 12.0, Style.GOLD.lightened(0.5) if lit else GREY)
			on.draw_rect(Rect2(-h.x, h.y - 16, h.x * 2.0, 6), Style.GOLD)
		"cooler":
			on.draw_rect(Rect2(-h.x, -h.y + 52, h.x * 2.0, h.y * 2.0 - 52), Color("d9d6f5"))
			on.draw_rect(Rect2(-h.x + 5, -h.y, h.x * 2.0 - 10, 50), Color("4a9ad8"))
			on.draw_rect(Rect2(-h.x + 5, -h.y + 12, h.x * 2.0 - 10, 38), Color("7ac8ff"))
			for i in 3: on.draw_circle(Vector2(-8 + i * 8, -h.y + 46 - 32.0 * fposmod(t * 0.5 + i * 0.37, 1.0)), 3.0, Color.WHITE)
			on.draw_rect(Rect2(-12, -h.y + 66, 9, 10), Color("ff5a7a"))
			on.draw_rect(Rect2(3, -h.y + 66, 9, 10), Color("4a9ad8"))
		"plant":
			for i in 7:
				var a := -PI * 0.5 + (i - 3) * 0.34
				var tip := Vector2(0, 14) + Vector2.from_angle(a) * (60.0 - 4.0 * absf(i - 3.0))
				tip.x = clampf(tip.x, -h.x, h.x)
				on.draw_line(Vector2(0, 16), tip, Color("2f8c5a") if i % 2 else Color("4fc07a"), 11.0)
			on.draw_colored_polygon(PackedVector2Array([Vector2(-21, 12), Vector2(21, 12), Vector2(15, h.y), Vector2(-15, h.y)]), Color("d0705a"))
			on.draw_rect(Rect2(-24, 10, 48, 8), Color("e88a6a"))
		"bin":
			on.draw_circle(Vector2(-6, -h.y + 9), 9.0, Style.LIGHT)
			on.draw_circle(Vector2(9, -h.y + 10), 8.0, Color("d9d6f5"))
			on.draw_colored_polygon(PackedVector2Array([Vector2(-h.x, -h.y + 10), Vector2(h.x, -h.y + 10), Vector2(h.x - 6, h.y), Vector2(-h.x + 6, h.y)]), Color("5a5488"))
			for x in [-10, 0, 10]: on.draw_line(Vector2(x * 1.3, -h.y + 16), Vector2(x, h.y - 5), GREY, 3.0)
		"vending":
			on.draw_rect(box, Color("c03a5a"))
			on.draw_rect(Rect2(-h.x + 9, -h.y + 12, 58, 124), Color("1a1438"))
			for i in 12: on.draw_rect(Rect2(-h.x + 14 + (i % 3) * 17, -h.y + 20 + (i / 3) * 29, 12, 20), [Style.CYAN, Style.GOLD, Style.PINK, Color("4fc07a")][(i * 7) % 4])
			on.draw_rect(Rect2(h.x - 27, -h.y + 22, 18, 26), Style.CYAN)
			on.draw_rect(Rect2(-h.x + 9, h.y - 40, 58, 22), Color("1a1438"))
		"sofa":
			var c := Color("5f45b8")
			on.draw_rect(Rect2(-h.x + 14, -h.y, h.x * 2.0 - 28, 48), c)
			on.draw_rect(Rect2(-h.x + 18, -h.y + 36, h.x - 20, 26), c.lightened(0.2))
			on.draw_rect(Rect2(2, -h.y + 36, h.x - 20, 26), c.lightened(0.2))
			on.draw_rect(Rect2(-h.x + 10, -h.y + 60, h.x * 2.0 - 20, 12), c.darkened(0.2))
			for x in [-h.x, h.x - 22]: on.draw_rect(Rect2(x, -h.y + 20, 22, h.y * 2.0 - 26), c.lightened(0.08))
			for x in [-h.x + 6, h.x - 16]: on.draw_rect(Rect2(x, h.y - 8, 10, 8), DARK)
		"paper":
			for i in 6: on.draw_rect(Rect2(-h.x + 3.0 * (i % 2), -h.y + i * 8, h.x * 2.0 - 5, 7), Style.LIGHT.darkened(0.06 * (i % 3)))
			on.draw_rect(Rect2(-9, -h.y, 18, h.y * 2.0), Color("7ac8ff"))
		"coffee":
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 22), Color("5a4a6e"))
			on.draw_rect(Rect2(-h.x, -h.y, 16, h.y * 2.0), Color("5a4a6e"))
			on.draw_rect(Rect2(-h.x, h.y - 9, h.x * 2.0, 9), Color("7a6a92"))
			on.draw_rect(Rect2(-8, 0, 28, 24), Color("6a3a2a"))
			on.draw_rect(Rect2(-8, -8, 28, 32), Color(1, 1, 1, 0.35), false, 3.0)
			on.draw_circle(Vector2(h.x - 10, -h.y + 11), 4.0, Color("ff5a7a"))
		"books":
			for i in 7: on.draw_rect(Rect2(-h.x + i * 12.8, -h.y + 4.0 * (i * 5 % 3), 11, h.y * 2.0 - 4.0 * (i * 5 % 3)), [Color("ff9a6a"), Color("7a5ad8"), Color("4fc07a"), Style.PINK, Color("4a9ad8")][i * 3 % 5])
		"whiteboard":
			for x in [-h.x + 16, h.x - 24]: on.draw_rect(Rect2(x, h.y - 38, 8, 32), GREY)
			for x in [-h.x + 20, h.x - 20]: on.draw_circle(Vector2(x, h.y - 6), 6.0, DARK.lightened(0.25))
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, h.y * 2.0 - 34), GREY)
			on.draw_rect(Rect2(-h.x + 6, -h.y + 6, h.x * 2.0 - 12, h.y * 2.0 - 46), Style.LIGHT)
			# Sales are going down.
			on.draw_polyline(PackedVector2Array([Vector2(-58, -44), Vector2(-58, 12), Vector2(20, 12)]), DARK, 3.0)
			on.draw_polyline(PackedVector2Array([Vector2(-52, -38), Vector2(-34, -20), Vector2(-20, -28), Vector2(14, 6)]), Color("e0405a"), 4.0)
			for i in 3: on.draw_rect(Rect2(32, -42 + i * 16, 30 - i * 6, 5), Color("4a9ad8"))
		"boxes":
			on.draw_rect(box, Color("b98a5e"))
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 14), Color("d3a474"))
			on.draw_rect(Rect2(-8, -h.y, 16, 34), Color("ecd2a4"))
			on.draw_rect(Rect2(h.x - 32, h.y - 24, 24, 16), Style.LIGHT)
			for i in 2: on.draw_rect(Rect2(h.x - 28, h.y - 20 + i * 5, 16, 2), DARK)
		"fan":
			on.draw_rect(Rect2(-4, 0, 8, h.y - 4), GREY)
			on.draw_rect(Rect2(-20, h.y - 8, 40, 8), GREY.darkened(0.2))
			var hub := Vector2(0, -h.y + h.x)
			on.draw_circle(hub, h.x - 2, DARK)
			# Seen from the front, turning.
			for i in 3: on.draw_circle(hub + Vector2.from_angle(t * 9.0 + i * TAU / 3.0) * 13.0, 9.0, Style.CYAN)
			on.draw_arc(hub, h.x - 2, 0.0, TAU, 24, Style.LIGHT, 3.0)
			for i in 4: on.draw_line(hub + Vector2.from_angle(i * PI / 4.0) * (h.x - 2), hub - Vector2.from_angle(i * PI / 4.0) * (h.x - 2), Color(Style.LIGHT, 0.3), 2.0)
			on.draw_circle(hub, 5.0, Style.LIGHT)
		"phone":
			on.draw_colored_polygon(PackedVector2Array([Vector2(-h.x + 8, -h.y + 10), Vector2(h.x - 8, -h.y + 10), Vector2(h.x, h.y), Vector2(-h.x, h.y)]), Color("c03a5a"))
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 8), Color("ff7a92"))
			for x in [-h.x, h.x - 12]: on.draw_rect(Rect2(x, -h.y, 12, 13), Color("ff7a92"))
			for i in 6: on.draw_rect(Rect2(-9 + (i % 3) * 7, -1 + (i / 3) * 7, 5, 5), Style.LIGHT)
		"tank":
			on.draw_rect(box, Color("2a6ab0"))
			on.draw_rect(Rect2(-h.x, -h.y, h.x * 2.0, 10), DARK.lightened(0.15))
			on.draw_rect(Rect2(-h.x, h.y - 12, h.x * 2.0, 12), Color("d8b070"))
			for i in 3: on.draw_line(Vector2(-44 + i * 9, h.y - 12), Vector2(-44 + i * 9 + 4.0 * sin(t * 2.0 + i), h.y - 36 - i * 5), Color("4fc07a"), 5.0)
			for i in 3:
				var way := 1.0 if cos(t * 0.8 + i * 2.1) > 0.0 else -1.0
				var at := Vector2(sin(t * 0.8 + i * 2.1) * (h.x - 20.0), -14.0 + i * 13.0)
				var c: Color = [Color("ff9a4a"), Style.GOLD, Style.PINK][i]
				on.draw_rect(Rect2(at - Vector2(8, 5), Vector2(16, 10)), c)
				on.draw_colored_polygon(PackedVector2Array([at - Vector2(6 * way, 0), at - Vector2(15 * way, 6), at - Vector2(15 * way, -6)]), c)
				on.draw_rect(Rect2(at + Vector2(3 * way - 1, -3), Vector2(3, 3)), DARK)
			on.draw_rect(box.grow(-2.0), Color(1, 1, 1, 0.45), false, 3.0)
		"shredder":
			on.draw_rect(Rect2(-h.x + 4, -h.y + 24, h.x * 2.0 - 8, h.y * 2.0 - 24), Color("4a4478"))
			on.draw_rect(Rect2(-h.x + 10, -h.y + 30, h.x * 2.0 - 20, h.y * 2.0 - 38), Color("2f2a55"))
			for i in 6: on.draw_rect(Rect2(-h.x + 12 + i * 6, h.y - 28 + 4 * (i % 2), 3, 20 - 4 * (i % 2)), Style.LIGHT)
			# A sheet on its way in, over and over.
			on.draw_rect(Rect2(-14, -h.y + 10.0 * fposmod(t * 0.5, 1.0), 28, 12.0 - 10.0 * fposmod(t * 0.5, 1.0)), Style.LIGHT)
			on.draw_rect(Rect2(-h.x, -h.y + 11, h.x * 2.0, 15), GREY)
			on.draw_circle(Vector2(h.x - 9, -h.y + 18), 3.0, Color("4fc07a"))
		"extinguisher":
			on.draw_rect(Rect2(-11, -h.y + 16, 22, h.y * 2.0 - 16), Color("e0304a"))
			on.draw_rect(Rect2(-8, -h.y + 11, 16, 6), Color("e0304a"))
			on.draw_rect(Rect2(-9, -h.y + 18, 4, h.y * 2.0 - 24), Color("ff7a8a"))
			on.draw_rect(Rect2(-5, -h.y + 3, 10, 9), DARK.lightened(0.3))
			on.draw_rect(Rect2(-12, -h.y, 20, 5), DARK.lightened(0.3))
			on.draw_polyline(PackedVector2Array([Vector2(5, -h.y + 7), Vector2(14, -h.y + 12), Vector2(14, 8)]), GREY, 4.0)
			on.draw_rect(Rect2(-7, 0, 14, 13), Style.LIGHT)
		"trophy":
			for x in [-1, 1]: on.draw_arc(Vector2(x * 12, -h.y + 14), 8.0, 0.0, TAU, 12, Color("d8a030"), 4.0)
			on.draw_colored_polygon(PackedVector2Array([Vector2(-14, -h.y), Vector2(14, -h.y), Vector2(9, -h.y + 26), Vector2(-9, -h.y + 26)]), Color("f0c040"))
			on.draw_rect(Rect2(-9, -h.y + 4, 4, 16), Style.LIGHT)
			on.draw_rect(Rect2(-3, -h.y + 26, 6, 12), Color("d8a030"))
			on.draw_rect(Rect2(-16, h.y - 20, 32, 20), WOOD_DARK)
			on.draw_rect(Rect2(-9, h.y - 14, 18, 7), Color("f0c040"))

## Cracks across it, more the closer it is to breaking. worn runs 0 to 1.
static func cracks(on: CanvasItem, h: Vector2, worn: float) -> void:
	for i in ceili(worn * 5.0):
		var at := Vector2(fposmod(sin(i * 12.9 + h.x) * 437.5, 1.0) - 0.5, fposmod(sin(i * 78.2 + h.y) * 437.5, 1.0) - 0.5) * h * 1.3
		var line := PackedVector2Array([at])
		for k in 3: line.append((line[-1] + Vector2.from_angle(i * 2.1 + k * 1.3) * minf(h.x, h.y) * 0.45).clamp(-h, h))
		on.draw_polyline(line, Style.INK, 4.0)
