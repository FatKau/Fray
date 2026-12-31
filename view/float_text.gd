class_name FloatText extends Node2D
## A power-up's name, shown under whoever took it, then fading.
const LIFE := 1.3
var title := ""
var colour := Color.WHITE
var _t := 0.0

static func pickup(on: Node, at: Vector2, kind: String, title_ := "") -> void:
	var n := FloatText.new()
	var info: Array = PickupView.INFO[kind]
	n.title = title_ if title_ != "" else info[0]
	n.colour = info[1]
	n.position = at + Vector2(0, 105)
	n.z_index = 10
	on.add_child(n)

func _process(dt: float) -> void:
	_t += dt
	if _t > LIFE: queue_free()
	position.y += dt * 14.0
	queue_redraw()

func _draw() -> void:
	var a := 1.0 - smoothstep(LIFE * 0.7, LIFE, _t)
	PickupView.text(self, title, Vector2.ZERO, int(38 + 14.0 * (1.0 - smoothstep(0.0, 0.2, _t))), colour.lightened(0.35), a)
