class_name Burst extends Node2D
## Cuts any Sprite2D into scraps, keeping its material, so it works with whatever art is there.
const GRID := 5
var _bits := []
var _t := 0.0

static func spawn(on: Node, src: Sprite2D, push := Vector2.ZERO) -> void:
	if src == null or src.texture == null: return
	var b := Burst.new()
	on.add_child(b)
	b.global_transform = src.global_transform
	var cell := src.texture.get_size() / GRID
	for y in GRID:
		for x in GRID:
			var s := Sprite2D.new()
			s.texture = src.texture
			s.material = src.material
			s.flip_h = src.flip_h
			s.region_enabled = true
			s.region_rect = Rect2(Vector2(x, y) * cell, cell)
			var at := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(GRID, GRID) * 0.5) * cell
			if src.flip_h: at.x = -at.x
			s.position = at
			b.add_child(s)
			b._bits.append([s, at.normalized() * randf_range(300, 1100) + push * 700.0 + Vector2(0, -500), randf_range(-9, 9)])

func _process(dt: float) -> void:
	_t += dt
	for b in _bits:
		b[1].y += 2600.0 * dt
		b[1].x *= 1.0 - 1.2 * dt
		b[0].position += b[1] * dt
		b[0].rotation += b[2] * dt
	modulate.a = clampf((1.6 - _t) * 2.0, 0, 1)
	if _t > 1.6: queue_free()
