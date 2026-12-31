class_name ToxicCloud extends ColorRect
## The fumes of one Toxic Cloud. It bursts open, churns, flares when another shot feeds it, and breaks up at the end.
## Looks only. Its clock is the zone's own life, so it stops with a pause and slows with the replay.
const REACH := 1.2             # how much further than the radius it is drawn
const PIXEL := 4.0
const OPEN := 0.3              # seconds to burst open
const BREAK := 0.7             # seconds to come apart
var age := 0.0
var _life := 0
var _kick := 1.0

static func make(z: SimZone) -> ToxicCloud:
	var c := ToxicCloud.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.show_behind_parent = true
	c.size = Vector2.ONE * snappedf(z.radius * REACH * 2.0, PIXEL * 2.0)
	c.age = (z.span - z.life) * Tuning.TICK
	c._life = z.life
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toxic.gdshader")
	m.set_shader_parameter("reach", c.size.x * 0.5 / z.radius)
	m.set_shader_parameter("cells", c.size / PIXEL)
	m.set_shader_parameter("seed", fposmod(z.id * 7.31, 50.0))
	c.material = m
	return c

func follow(z: SimZone) -> void:
	var dt := maxi(0, _life - z.life) * Tuning.TICK
	if z.life > _life: _kick = 1.0      # fed by another shot
	_life = z.life
	age += dt
	_kick = maxf(0.0, _kick - dt * 3.0)
	position = (z.pos - size * 0.5).snappedf(PIXEL)
	var k := minf(1.0, age / OPEN)
	# Out fast, then easing up to its full reach.
	material.set_shader_parameter("size", 1.0 - pow(1.0 - k, 3.0) * 0.85)
	material.set_shader_parameter("age", age)
	material.set_shader_parameter("kick", _kick)
	material.set_shader_parameter("gone", 1.0 - minf(1.0, z.life * Tuning.TICK / BREAK))
