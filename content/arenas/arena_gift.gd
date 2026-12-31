@tool
class_name ArenaGift extends Node2D
## A patch lying on the map. Whoever takes it has it until the round is over. Place it on top of a block; it moves with it.
@export var patch := "charge_coil"
## What it says when it is taken.
@export var title := "SNIPER"
## Seconds until it is back.
@export var every := 15.0
var wait := 0.0                  # 1 just taken, down to 0 as it returns
var _t := 0.0

func _ready() -> void: z_index = 3

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_circle(Vector2(0, -46), 40.0, Style.PINK)
		return
	var c: Color = PickupView.INFO.gift[1]
	if wait > 0.0:
		# A clock that fills up while it is away.
		draw_arc(Vector2.ZERO, 30.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - wait), 32, Color(c, 0.45), 4.0)
		return
	var beat := 0.5 + 0.5 * sin(_t * 3.0)
	for i in 3: draw_circle(Vector2.ZERO, 58.0 + i * 16.0 + beat * 8.0, Hdr.wash(Color(c, 0.09)))
	draw_circle(Vector2.ZERO, 46.0, Hdr.veil(Color(Style.INK, 0.75)))
	# Cross hairs, slowly turning.
	draw_arc(Vector2.ZERO, 50.0, 0, TAU, 40, Hdr.beam(c, 0.8), 4.0)
	for i in 4:
		var way := Vector2.from_angle(_t * 0.6 + i * PI * 0.5)
		draw_line(way * 42.0, way * 66.0, Hdr.beam(Style.GOLD), 5.0)
	draw_texture_rect(Content.icon(patch), Rect2(-38, -38, 76, 76), false)
	PickupView.text(self, title, Vector2(0, -72), 28, c.lightened(0.4))
