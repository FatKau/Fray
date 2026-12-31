class_name Shimmer extends ColorRect
## A short gleam over whatever just changed. It removes itself when done.

static func play(parent: Node, area: Rect2, time := 0.55) -> void:
	var s := Shimmer.new()
	s.position = area.position
	s.size = area.size
	s.z_index = 6
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.material = ShaderMaterial.new()
	s.material.shader = load("res://shaders/shimmer.gdshader")
	s.material.set_shader_parameter("size", area.size)
	parent.add_child(s)
	chime(parent)
	var t := s.create_tween()
	t.tween_method(func(v: float): s.material.set_shader_parameter("progress", v), 0.0, 1.0, time)
	t.tween_callback(s.queue_free)

## The soft bell that goes with it.
static func chime(parent: Node) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(Content.asset("res://content/sfx/class_change.wav"))
	p.volume_db = -10.0
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	if p.is_inside_tree(): p.play()
	else: p.autoplay = true

## Sized and centred for a fighter.
static func on_fighter(view: Node2D, scale_ := 1.0) -> void:
	var size_ := Vector2(120, 130) * scale_
	play(view, Rect2(-size_ * 0.5, size_), 0.35)
