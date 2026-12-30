class_name MirrorPool extends ColorRect
## Water under the Mirror Pool's surface that reflects whoever stands on it.
var sim: Sim
var _stir := [0.0, 0.0, 0.0, 0.0]      # ripple strength per player, eased so rings never pop
var _at := [-1.0, -1.0, -1.0, -1.0]

func _init(surface: Rect2) -> void:
	position = surface.position
	size = surface.size
	z_index = 4                      # above the fighters, so they are already drawn and can be mirrored
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/mirror.gdshader")

func _enter_tree() -> void:
	# Read the camera after everything has moved, or the reflection trails it by a frame.
	RenderingServer.frame_pre_draw.connect(_line_up)

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_line_up)

func _line_up() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null: cam.force_update_scroll()
	var on_screen := get_global_transform_with_canvas() * Vector2.ZERO
	material.set_shader_parameter("waterline", on_screen.y / get_viewport_rect().size.y)

func _process(dt: float) -> void:
	var stir := PackedVector2Array()
	for i in 4:
		var want := 0.0
		if sim != null and i < sim.fighters.size():
			var f := sim.fighters[i]
			var x := (f.pos.x - position.x) / size.x
			if x > 0.0 and x < 1.0 and absf(f.pos.y + f.half.y - position.y) < 12.0:
				_at[i] = x
				want = clampf(absf(f.vel.x) / 500.0, 0.0, 1.0)
		_stir[i] = lerpf(_stir[i], want, 1.0 - exp(-5.0 * dt))
		# Standing still the water is calm; rings come from movement and die away smoothly.
		stir.append(Vector2(_at[i] if _stir[i] > 0.01 else -1.0, _stir[i]))
	material.set_shader_parameter("stir", stir)
