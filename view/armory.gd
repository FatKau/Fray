class_name Armory extends Node2D
## The class-changing pod: light that wakes when someone steps in, and a shockwave when they change.
var foot := 480.0
var x := 0.0
var _near := false
var _power := 0.2
var _surge := 0.0
var _wave := 1.0
var _pod: ColorRect
var _ring: ColorRect

func _ready() -> void:
	_pod = _rect(Vector2(220, 380), Vector2(x - 110, foot - 372), "armory_pod", 2)
	_ring = _rect(Vector2(620, 620), Vector2(x - 310, foot - 350), "shockwave", 4)
	_ring.visible = false

func _rect(size: Vector2, at: Vector2, shader: String, z: int) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = at
	r.z_index = z
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = ShaderMaterial.new()
	r.material.shader = load("res://shaders/%s.gdshader" % shader)
	add_child(r)
	return r

func occupied(yes: bool) -> void: _near = yes

func change() -> void:
	_surge = 0.2
	_wave = 1.0

func _process(dt: float) -> void:
	_power = move_toward(_power, 1.0 if _near else 0.2, dt * (0.8 if _near else 1.6))    # one second to wake, half that to rest
	_surge = move_toward(_surge, 0.0, dt * 1.6)
	_wave = minf(1.0, _wave + dt * 1.8)
	_pod.visible = _power > 0.2
	_pod.material.set_shader_parameter("glow", smoothstep(0.2, 1.0, _power) * 0.3)
	_pod.material.set_shader_parameter("power", _power)
	_pod.material.set_shader_parameter("surge", _surge)
	_ring.visible = _wave < 1.0
	_ring.material.set_shader_parameter("progress", maxf(0.01, _wave))
