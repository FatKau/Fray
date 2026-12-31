class_name Burst extends Node2D
## A character's end. The art drops to big flat pixels, hangs white-hot for a moment, then blows apart. The pixels
## tumble in whole steps, bounce once, break into cyan and pink and blink out. Works with any Sprite2D, keeping its material.
const HOLD := 0.11
const LIFE := 1.7
static var _seen := {}         # texture -> its picture, read back once
var _bits := []                # [node, speed, blinks out at, bounced, full size]
var _t := 0.0
var _px := 1.0
var _drop := 36.0              # how far below the middle they bounce

static func spawn(on: Node, src: Sprite2D, push := Vector2.ZERO, cells := 20) -> void:
	if src == null or src.texture == null: return
	var tex := src.texture
	if not _seen.has(tex):
		var read := tex.get_image()
		if read != null and read.is_compressed(): read.decompress()
		_seen[tex] = read
	var img: Image = _seen[tex]
	var b := Burst.new()
	on.add_child(b)
	b.global_transform = src.global_transform
	var size := tex.get_size()
	var cell := maxf(1.0, maxf(size.x, size.y) / cells)
	b._px = 1.0 / maxf(0.01, absf(b.global_scale.y))
	for y in ceili(size.y / cell):
		for x in ceili(size.x / cell):
			var mid := ((Vector2(x, y) + Vector2(0.5, 0.5)) * cell).min(size - Vector2.ONE)
			if img != null and img.get_pixelv(Vector2i(mid)).a < 0.3: continue
			# One texel, stretched over the whole cell: a true flat pixel in the art's own dyed colours.
			var s := Sprite2D.new()
			s.texture = tex
			s.material = src.material
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.region_enabled = true
			s.region_rect = Rect2(mid.floor(), Vector2.ONE)
			s.scale = Vector2.ONE * cell * 1.02
			var at := mid + src.offset - (size * 0.5 if src.centered else Vector2.ZERO)
			if src.flip_h: at.x = -at.x
			s.position = at
			b.add_child(s)
			var out := at.normalized().rotated(randf_range(-0.5, 0.5)) * randf_range(180, 950) + push * randf_range(250, 900) + Vector2(0, -randf_range(150, 620))
			b._bits.append([s, out * b._px, randf_range(0.55, LIFE), false, s.scale])

func _process(dt: float) -> void:
	_t += dt
	if _t > LIFE: queue_free()
	if _t < HOLD:
		# Shaking in place, brighter and brighter.
		modulate = Color.WHITE * lerpf(1.2, 3.0, _t / HOLD) * Hdr.glow()
		modulate.a = 1.0
		for b in _bits: b[0].offset = Vector2(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
		return
	var on := _t - HOLD
	modulate = Color.WHITE * lerpf(2.2, 1.0, minf(1.0, on * 4.0))
	modulate.a = 1.0
	for i in _bits.size():
		var b: Array = _bits[i]
		var s: Sprite2D = b[0]
		b[1].y += 2300.0 * _px * dt
		b[1].x *= 1.0 - 1.4 * dt
		s.position += b[1] * dt
		if not b[3] and b[1].y > 0.0 and s.position.y > _drop * _px:
			s.position.y = _drop * _px
			b[3] = true
			b[1] *= Vector2(0.6, -0.38)
		var left: float = (b[2] - on) / b[2]
		# Shrinks in steps, not smoothly, and flickers through the two neon tones at the end.
		s.scale = b[4] * (1.0 if left > 0.5 else 0.66 if left > 0.25 else 0.4)
		if left < 0.35: s.self_modulate = (Style.CYAN if (i + int(on * 24.0)) % 2 == 0 else Style.PINK) * 1.5
		s.visible = left > 0.0 and (left > 0.2 or int(on * 30.0 + i) % 2 == 0)
