@tool
class_name ArenaPortal extends Node2D
## One end of a teleporter. Exactly two portals share each link name. Fighters and shots both go through.
## Place it so its centre is about 60 px above the ground.
## Drawn like the Armory: a marble arch filled with a pod of light, in the pair's own colour.
@export var link := "a":
	set(v): link = v; queue_redraw()

const TINTS := {"a": Color("2ee6ff"), "b": Color("ff4fd8"), "c": Color("a9ff7a")}

func _ready() -> void:
	if Engine.is_editor_hint(): return
	var c: Color = TINTS.get(link, Color("ffd23f"))
	var pod := ColorRect.new()
	pod.position = Vector2(-70, -118)
	pod.size = Vector2(140, 182)
	pod.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pod.material = ShaderMaterial.new()
	pod.material.shader = load("res://shaders/armory_pod.gdshader")
	for p in [["power", 1.0], ["glow", 0.55], ["tint", c], ["strand_a", c], ["strand_b", c.lightened(0.45)]]:
		pod.material.set_shader_parameter(p[0], p[1])
	add_child(pod)

func _process(_dt: float) -> void: queue_redraw()

func _draw() -> void:
	var c: Color = TINTS.get(link, Color("ffd23f"))
	var t := Time.get_ticks_msec() / 1000.0
	var top := Vector2(0, -36)
	draw_rect(Rect2(-46, -36, 92, 96), Color(c, 0.14 + 0.04 * sin(t * 2.0)))
	draw_circle(top, 46.0, Color(c, 0.14 + 0.04 * sin(t * 2.0)))
	for x in [-58.0, 58.0]:
		draw_rect(Rect2(x - 9, -36, 18, 96), Style.MARBLE)
		draw_rect(Rect2(x - 9, -36, 5, 96), Style.LIGHT)
		draw_rect(Rect2(x - 14, -46, 28, 10), Style.LIGHT)
		draw_rect(Rect2(x - 14, 50, 28, 10), Style.LIGHT)
	draw_arc(top + Vector2(0, -6), 58.0, PI, TAU, 24, Style.MARBLE, 13.0)
	draw_arc(top + Vector2(0, -6), 48.0, PI, TAU, 24, c, 4.0)
