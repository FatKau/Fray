@tool
class_name ArenaBlock extends Node2D
## A solid rectangle. The node's position is its top-left corner; don't rotate or scale it.
@export var size := Vector2(300, 60):
	set(v): size = v; queue_redraw()
## Jump up through it, and drop down with down + jump.
@export var one_way := false:
	set(v): one_way = v; queue_redraw()
## Vanishes shortly after someone lands on it, and comes back a little later.
@export var fades := false
## Carries whoever stands on it, in px a second. Negative is left.
@export var belt := 0.0
## Comes and goes in time with the others. -1 is off, otherwise how many ticks into the beat it starts.
@export var pulse := -1
## Only loose blocks feel it: they rest on it and stop against it, while players and shots go straight through.
@export var ghost := false:
	set(v): ghost = v; queue_redraw()
## What it is made of. Empty is the usual rock.
@export_enum("rock", "cloud", "asteroid", "steel", "plank", "box", "hedge", "fountain", "pool", "ship", "coral", "seabed", "carpet", "wall") var look := "rock":
	set(v): look = v; queue_redraw()
var fade := 0.0                  # 0 untouched, up to 1 as it is about to go

func _draw() -> void:
	if look != "rock":
		call("_draw_" + look)
		return
	# The vaporwave look spells out what stops a shot: a framed block does, a floating island does not.
	if Content.theme == "neon" and not Engine.is_editor_hint():
		_draw_neon()
		return
	var a := get_parent()
	while a != null and not a is Arena: a = a.get_parent()
	var tex: Texture2D = null
	if a != null: tex = a.ledge_texture if one_way else a.block_texture
	if tex == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("4a6a94") if one_way else Color("35507a"))
		return
	var sb := StyleBoxTexture.new()
	sb.texture = Content.skinned(tex)
	var m := minf(48.0 if not one_way else 14.0, minf(size.x, size.y) * 0.5)
	sb.set_texture_margin_all(m)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	draw_style_box(sb, Rect2(Vector2.ZERO, size))

func _process(_dt: float) -> void:
	if belt != 0.0 or look in ["fountain", "pool"]: queue_redraw()

## A hologram: a few scan lines and a broken outline, in the gold of the blocks it is there to hold.
func _draw_ghost() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.CYAN, 0.05))
	var y := 6.0
	while y < size.y - 2.0:
		draw_rect(Rect2(0, y, size.x, 2), Color(Style.CYAN, 0.16))
		y += 6.0
	for side in [[Vector2.ZERO, Vector2(size.x, 0)], [Vector2(0, size.y), size], [Vector2.ZERO, Vector2(0, size.y)], [Vector2(size.x, 0), size]]:
		draw_dashed_line(side[0], side[1], Color(Style.GOLD, 0.6 if side[1].y == 0.0 else 0.28), 3.0, 10.0)

## A belt: dark rubber, with arrows running the way it carries you.
func _draw_belt() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.ROCK)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Style.PINK, false, 4.0)
	draw_rect(Rect2(0, 0, size.x, 26), Style.INK)
	var way := signf(belt)
	var x := fposmod(Time.get_ticks_msec() / 1000.0 * belt, 48.0)
	while x < size.x - 14.0:
		if x > 14.0: draw_polyline(PackedVector2Array([Vector2(x - 7 * way, 5), Vector2(x + 7 * way, 13), Vector2(x - 7 * way, 21)]), Style.GOLD, 4.0)
		x += 48.0

func _draw_neon() -> void:
	if ghost:
		_draw_ghost()
		return
	if fades:
		# A lit circuit tile: it heats from cyan to pink, and the bar runs out as it goes.
		var c := (Style.CYAN if pulse < 0 else Style.GOLD if pulse == 0 else Style.LIGHT).lerp(Style.PINK, fade)
		draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.14))
		draw_rect(Rect2(0, 0, size.x * (1.0 - fade), 8), c)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(c, 0.85), false, 3.0)
		var x := 20.0
		while x < size.x - 12.0:
			draw_rect(Rect2(x, size.y * 0.5, 8, 8), c)
			x += 40.0
		return
	if belt != 0.0: _draw_belt()
	elif one_way:
		_draw_island()
	else:
		_draw_solid()

## A floating island: flat marble top, ragged rock hanging under it. Shots go through.
func _draw_island() -> void:
	var w := size.x
	var d := clampf(w * 0.22, 34.0, 76.0)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w * 0.85, d * 0.45), Vector2(w * 0.58, d),
		Vector2(w * 0.38, d * 0.6), Vector2(w * 0.15, d * 0.5)]), Style.ROCK)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.4, 0), Vector2(w * 0.38, d * 0.6), Vector2(w * 0.15, d * 0.5)]), Style.ROCK_LIT)
	draw_rect(Rect2(0, 0, w, 12), Style.MARBLE)
	draw_rect(Rect2(0, 0, w, 4), Style.PINK)

## Solid rock with a marble lip and a cyan frame. Shots stop here.
func _draw_solid() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.ROCK)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Style.CYAN, false, 4.0)
	draw_rect(Rect2(0, 0, size.x, 10), Style.LIGHT)

## Same numbers every time for the same block, so its lumps stay put.
func _lump(i: int) -> float: return fposmod(sin(i * 12.9898 + size.x * 0.37) * 43758.5453, 1.0)

## Puffs along the top and sides, level enough on top that feet meet it.
func _draw_cloud() -> void:
	var n := maxi(3, roundi(size.x / 95.0))
	var deep := maxf(size.y, 60.0)
	for pass_ in 2:
		var c := Color("8d86c9") if pass_ == 0 else Color("d9d6f5")
		var low := 14.0 if pass_ == 0 else 0.0
		for i in n:
			var r := lerpf(44.0, 62.0, _lump(i))
			draw_circle(Vector2(size.x * (i + 0.5) / n, r - 9.0 + low), r, c)
		draw_rect(Rect2(8, 34 + low, size.x - 16, deep - 34), c)
	if size.y < 60.0:
		for i in n: draw_circle(Vector2(size.x * (i + 0.5) / n, deep + 4), lerpf(24.0, 40.0, _lump(i + 40)), Color("b3addf"))
	else: draw_rect(Rect2(8, deep * 0.5, size.x - 16, deep * 0.5), Color("a59fd6"))
	draw_line(Vector2(10, 2), Vector2(size.x - 10, 2), Style.CYAN, 4.0)

func _draw_asteroid() -> void:
	var edge := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0)])
	var n := maxi(4, int(size.x / 60.0))
	for i in n + 1: edge.append(Vector2(size.x * (1.0 - i / float(n)), size.y * lerpf(0.72, 1.35, _lump(i)) * (0.75 if i in [0, n] else 1.0)))
	draw_colored_polygon(edge, Color("4d4668"))
	for i in int(size.x / 90.0):
		var at := Vector2(50.0 + i * 90.0 + _lump(i + 9) * 24.0, size.y * lerpf(0.35, 0.65, _lump(i + 20)))
		var r := lerpf(9.0, 17.0, _lump(i + 30))
		draw_circle(at, r, Color("352f4d"))
		draw_arc(at, r, 0.2, 2.6, 10, Color("7d749e"), 3.0)
	edge.append(Vector2.ZERO)
	draw_polyline(edge, Style.CYAN, 4.0)
	draw_rect(Rect2(0, 0, size.x, 9), Style.LIGHT)

func _draw_steel() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2b2740"))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Style.GOLD if self is ArenaMover else Style.CYAN, false, 4.0)
	var x := 24.0
	while x < size.x - 12.0:
		draw_circle(Vector2(x, 24), 5.0, Color("7d749e"))
		x += 60.0
	draw_rect(Rect2(0, 0, size.x, 10), Style.LIGHT)

func _draw_plank() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("6b3a5c"))
	for y in [size.y * 0.4, size.y * 0.7]: draw_line(Vector2(6, y), Vector2(size.x - 6, y), Color("4a2547"), 4.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Style.GOLD if self is ArenaMover else Style.CYAN, false, 4.0)
	draw_rect(Rect2(0, 0, size.x, 9), Style.LIGHT)

## Clipped leaves: scalloped edges and a scatter of lighter ones.
func _draw_hedge() -> void:
	for edge in [[Vector2.ZERO, Vector2(size.x, 0)], [Vector2(0, size.y), size], [Vector2.ZERO, Vector2(0, size.y)], [Vector2(size.x, 0), size]]:
		var long: float = edge[0].distance_to(edge[1])
		var n := maxi(2, roundi(long / 34.0))
		var inward: Vector2 = (size * 0.5 - (edge[0] + edge[1]) * 0.5).normalized() * 13.0
		for i in n: draw_circle(edge[0].lerp(edge[1], (i + 0.5) / n) + inward, lerpf(17.0, 23.0, _lump(i + int(long))), Color("2f7a4f"))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-7.0), Color("1c5240"))
	for i in clampi(int(size.x * size.y / 2600.0), 3, 260):
		var at := Vector2(lerpf(14.0, size.x - 14.0, _lump(i * 3 + 1)), lerpf(14.0, size.y - 14.0, _lump(i * 3 + 2)))
		draw_circle(at, lerpf(4.0, 10.0, _lump(i + 7)), Color("2a6b4a") if i % 3 else Color("3f9a5f"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("7dffb0"), false, 3.0)

func _draw_fountain() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var mid := size.x * 0.5
	draw_rect(Rect2(Vector2(0, size.y * 0.35), Vector2(size.x, size.y * 0.65)), Style.MARBLE)
	for x in 5: draw_rect(Rect2(size.x * (0.1 + x * 0.19), size.y * 0.45, size.x * 0.05, size.y * 0.5), Color("8f7fd0"))
	draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(size.x + 14, 0), Vector2(size.x, size.y * 0.35), Vector2(0, size.y * 0.35)]), Style.LIGHT)
	draw_rect(Rect2(4, 3, size.x - 8, 12), Style.CYAN)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 16, 4), Vector2(mid, -66), Vector2(mid + 16, 4)]), Style.MARBLE)
	for i in 14:
		var k := fposmod(t * 0.8 + i / 14.0, 1.0)
		var way := 1.0 if i % 2 else -1.0
		draw_circle(Vector2(mid + way * k * size.x * 0.4, -66.0 - 90.0 * k * (0.75 - k)  + 40.0 * k), 6.0, Color(Style.CYAN, 0.9 - k * 0.4))

## The back half of a pirate ship: hull, broken end, mast and sail.
func _draw_ship() -> void:
	var wood := Color("5a3048")
	var mast := 0.0
	draw_set_transform(Vector2(size.x * 0.47, 0), 0.0, Vector2.ONE * 1.5)
	draw_rect(Rect2(mast - 13, -640, 26, 640), Color("8a4f55"))
	var sail := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		sail.append(Vector2(mast - 235 - 46.0 * sin(k * PI), -30.0 - 560.0 * k))
	for i in 13:
		var k := i / 12.0
		sail.append(Vector2(mast + 250.0 - 95.0 * sin(k * PI), -610.0 + 545.0 * k))
	draw_colored_polygon(sail, Color("221a3c"))
	sail.append(sail[0])
	draw_polyline(sail, Style.PINK, 5.0)
	var skull := Vector2(mast - 25, -375)
	var bone := Style.LIGHT
	for way in [-1.0, 1.0]:
		draw_line(skull + Vector2(-105 * way, 105), skull + Vector2(105 * way, 185), bone, 20.0)
		for end in [Vector2(-105 * way, 105), Vector2(105 * way, 185)]:
			for up in [-11, 11]: draw_circle(skull + end + Vector2(0, up), 14.0, bone)
	draw_circle(skull, 82.0, bone)
	draw_rect(Rect2(skull + Vector2(-44, 45), Vector2(88, 62)), bone)
	for x in [-32, 32]: draw_circle(skull + Vector2(x, 4), 21.0, Color("221a3c"))
	for x in [-22, 0, 22]: draw_line(skull + Vector2(x, 74), skull + Vector2(x, 107), Color("221a3c"), 5.0)
	draw_set_transform(Vector2.ZERO)
	var side := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - 36, size.y), Vector2(26, size.y),
		Vector2(-24, size.y * 0.78), Vector2(30, size.y * 0.6), Vector2(-34, size.y * 0.42), Vector2(18, size.y * 0.25), Vector2(-46, 26)])
	draw_colored_polygon(side, wood)
	for k in [0.3, 0.5, 0.7, 0.88]: draw_line(Vector2(24, size.y * k), Vector2(size.x - 36 * k, size.y * k), Color("3d1f38"), 6.0)
	for x in [0.1, 0.27, 0.44, 0.61, 0.78, 0.93]:
		draw_circle(Vector2(size.x * x, 150), 46.0, Color("d9a066"))
		draw_circle(Vector2(size.x * x, 150), 34.0, Style.INK)
	side.append(side[0])
	draw_polyline(side, Style.GOLD, 4.0)
	draw_rect(Rect2(-6, 0, size.x + 12, 18), Color("8a4f55"))
	draw_rect(Rect2(-6, 0, size.x + 12, 8), Style.LIGHT)

## A fountain seen from above.
func _draw_pool() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(Vector2.ZERO, size), Style.MARBLE)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-14.0), Color("2a5a9a"))
	for i in 3:
		var k := fposmod(t * 0.5 + i / 3.0, 1.0)
		draw_arc(size * 0.5, 14.0 + k * (minf(size.x, size.y) * 0.5 - 32.0), 0, TAU, 32, Color(Style.CYAN, 1.0 - k), 5.0)
	draw_circle(size * 0.5, 15.0, Style.LIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), Style.CYAN, false, 4.0)

## A shelf of coral: knobbly along the bottom, with fans and tubes growing from its ends and underside.
func _draw_coral() -> void:
	var body := Color("b8406e")
	var n := maxi(4, roundi(size.x / 52.0))
	for i in n:
		var at := Vector2(size.x * (i + 0.5) / n, size.y * 0.72)
		draw_circle(at, lerpf(24.0, 40.0, _lump(i)), body.darkened(0.28))
	for i in n:
		# Tubes hanging from below, each with a pale mouth.
		if i % 3 == 0: continue
		var x := size.x * (i + 0.5) / n + 10.0 * (_lump(i + 60) - 0.5)
		var long := lerpf(26.0, 62.0, _lump(i + 50))
		draw_line(Vector2(x, size.y * 0.7), Vector2(x, size.y + long), Color("8c3a8f"), 18.0)
		draw_circle(Vector2(x, size.y + long), 11.0, Color("e58ad0"))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.8)), body)
	for i in int(size.x * size.y / 1500.0):
		var at := Vector2(lerpf(12.0, size.x - 12.0, _lump(i * 3 + 1)), lerpf(18.0, size.y * 0.95, _lump(i * 3 + 2)))
		draw_circle(at, lerpf(3.0, 8.0, _lump(i + 7)), Color("e8698f") if i % 3 else Color("ffb07a"))
	draw_rect(Rect2(0, 0, size.x, 9), Style.LIGHT)
	draw_line(Vector2(0, 11), Vector2(size.x, 11), Style.CYAN, 4.0)

## Carpet tiles, with the bare slab under them.
func _draw_carpet() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a2150"))
	draw_rect(Rect2(0, 0, size.x, minf(size.y, 110.0)), Color("3a2f66"))
	for i in int(size.x / 80.0): if i % 2: draw_rect(Rect2(i * 80.0, 14, 80, minf(size.y, 110.0) - 14), Color("443876"))
	if size.y > 110.0: draw_rect(Rect2(0, 110, size.x, 6), Color("54458a"))
	draw_rect(Rect2(0, 0, size.x, 9), Style.LIGHT)
	draw_rect(Rect2(0, 9, size.x, 5), Style.CYAN)

func _draw_wall() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a2150"))
	draw_rect(Rect2(Vector2.ZERO, size), Style.CYAN, false, 4.0)

## Sand with ripples, stones and shells.
func _draw_seabed() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("4a4f86"))
	for row in 4:
		var line := PackedVector2Array()
		for i in int(size.x / 40.0) + 1: line.append(Vector2(i * 40.0, 36.0 + row * 34.0 + 7.0 * sin(i * 0.9 + row * 2.0)))
		draw_polyline(line, Color("5f66a3"), 5.0)
	for i in int(size.x / 130.0):
		var at := Vector2(60.0 + i * 130.0 + 60.0 * _lump(i), lerpf(26.0, 110.0, _lump(i + 30)))
		draw_circle(at, lerpf(6.0, 16.0, _lump(i + 80)), Color("363a6b") if i % 2 else Color("f0a8b8"))
	draw_rect(Rect2(0, 0, size.x, 9), Style.LIGHT)

## A big packing case: boards across, one brace.
func _draw_box() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("7a4650"))
	for i in range(1, 5): draw_line(Vector2(0, size.y * i / 5.0), Vector2(size.x, size.y * i / 5.0), Color("4a2547"), 4.0)
	draw_line(Vector2(12, 12), size - Vector2(12, 12), Color("a8687a"), 20.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-8.0), Color("a8687a"), false, 16.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Style.GOLD, false, 4.0)
