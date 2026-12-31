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
var fade := 0.0                  # 0 untouched, up to 1 as it is about to go

func _draw() -> void:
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
	if belt != 0.0: queue_redraw()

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
		draw_rect(Rect2(Vector2.ZERO, size), Hdr.wash(Color(c, 0.14)))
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
