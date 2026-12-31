class_name PickupView extends Node2D
## A power-up on the map: its icon with its name under it. The name jumps out when it arrives.
const INFO := {
	"heal": ["HEALTH", Color("ff7a9a")],
	"damage": ["POWER SHOTS", Color("ff9a4a")],
	"rapid": ["RAPID FIRE", Color("ff9be8")],
	"shield": ["EXTRA SHIELD", Color("5cefff")],
	"chain": ["CHAIN SHOTS", Color("c9a0ff")],
	"jump": ["EXTRA JUMP", Color("b6ff5c")],
	"gift": ["PATCH", Color("ff4f9a")]}
var pickup: SimPickup
var _t := 0.0

static var _icons := {}

## Kept hold of: a texture that nothing keeps is gone before it is drawn, and shows as a white square.
static func icon(kind: String) -> Texture2D:
	if not _icons.has(kind): _icons[kind] = Content.find("res://content/pickups/" + kind, [".png"])
	return _icons[kind]

static func text(on: CanvasItem, s: String, at: Vector2, size_: int, c: Color, a := 1.0) -> void:
	var font: Font = load(Content.asset("res://content/ui/theme.tres")).get_font("font", "Label")
	on.draw_string_outline(font, at - Vector2(300, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 600, size_, 10, Color(Style.INK, a))
	on.draw_string(font, at - Vector2(300, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 600, size_, Color(c, a))

func _ready() -> void:
	z_index = 3
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	var info: Array = INFO[pickup.kind]
	var pop := 1.0 - smoothstep(0.7, 1.0, _t)
	draw_circle(Vector2.ZERO, 42.0, Hdr.veil(Color(Style.INK, 0.6)))
	draw_arc(Vector2.ZERO, 42.0 + sin(_t * 4.0) * 3.0, 0, TAU, 32, Hdr.beam(Color(info[1], 0.8), 0.9), 3.0)
	draw_texture_rect(icon(pickup.kind), Rect2(-34, -34, 68, 68), false)
	text(self, info[0], Vector2(0, 72 + pop * 8.0), int(24 + pop * 16.0), info[1].lightened(0.35))
