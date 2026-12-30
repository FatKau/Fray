class_name Bolt extends Line2D
var t := 0.0

static func spawn(on: Node, a: Vector2, b: Vector2) -> void:
	var l := Bolt.new()
	l.points = [a, b]
	l.width = 90.0
	l.texture = load(Content.asset("res://content/fx/scrap.png"))
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	l.material = ShaderMaterial.new()
	l.material.shader = load(Content.asset("res://shaders/bolt.gdshader"))
	on.add_child(l)

func _process(dt: float) -> void:
	t += dt
	material.set_shader_parameter("amount", 1.0 - t / 0.3)
	if t > 0.3: queue_free()
