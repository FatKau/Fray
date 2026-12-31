class_name Lovers extends Node2D
## Two people who came down here to be alone. Caught, they spring apart; left in peace, they go back to it.
## A recording in content/hub/voices/lovers is played along with their line.
const LINE := "How did you find us down here???"
var found := false             # someone is behind the racks with them
var words := ""
var bubble := Node2D.new()     # added in front of the racks
var _him := Sprite2D.new()
var _her := Sprite2D.new()
var _apart := 0.0              # 0 kissing, 1 caught
var _calm := 0.0               # seconds until they dare again
var _show := 0.0
var _t := 0.0
var _voice := AudioStreamPlayer.new()

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	for s in [_him, _her]:
		s.scale = Vector2(0.5, 0.5)
		add_child(s)
	_her.flip_h = true
	add_child(_voice)
	var heard := Folk.recordings("lovers").values()
	if not heard.is_empty(): _voice.stream = heard[0]
	bubble.draw.connect(func(): if _show > 0.0: Folk.speech(bubble, words, _show, Style.PINK))
	_pose("kiss")

func _pose(mood: String) -> void:
	_him.texture = load("res://themes/neon/folk/lovers/him_%s.png" % mood)
	_her.texture = load("res://themes/neon/folk/lovers/her_%s.png" % mood)

func _process(dt: float) -> void:
	_t += dt
	_show = maxf(0.0, _show - dt)
	_calm = 3.0 if found else maxf(0.0, _calm - dt)
	if found and words == "":
		words = LINE
		_show = 4.0
		_pose("caught")
		if _voice.stream != null: _voice.play()
	elif _calm == 0.0 and words != "":
		words = ""
		_pose("kiss")
	_apart = move_toward(_apart, 1.0 if words != "" else 0.0, dt * (7.0 if words != "" else 1.5))
	var hop := sin(_apart * PI) * 16.0 if words != "" else 0.0
	var sway := sin(_t * 2.2) * 0.03 * (1.0 - _apart)
	for k in [[_him, -1.0], [_her, 1.0]]:
		k[0].position = Vector2(k[1] * lerpf(30.0, 58.0, _apart), -36.0 - hop)
		k[0].rotation = -k[1] * (0.09 * (1.0 - _apart)) + sway
	bubble.position = position + Vector2(0, -175)
	bubble.queue_redraw()
	queue_redraw()

## Now and then a small heart drifts up over the racks: the only hint.
func _draw() -> void:
	if words != "": return
	var k := fposmod(_t / 5.0, 1.0)
	if k > 0.4: return
	var at := Vector2(snappedf(sin(_t * 2.0) * 8.0, 3), snappedf(-330.0 - k * 200.0, 3))
	for r in [[-9, -6, 6, 6], [3, -6, 6, 6], [-12, 0, 24, 6], [-9, 6, 18, 3], [-6, 9, 12, 3], [-3, 12, 6, 3]]:
		draw_rect(Rect2(at + Vector2(r[0], r[1]), Vector2(r[2], r[3])), Color(Style.PINK, sin(k / 0.4 * PI)))
