class_name Lovers extends Node2D
## Two people who came down here to be alone. They stroll about the room together and stop to kiss. Anyone who comes across
## them finds them kissing; come close and they spring apart, then wander off somewhere quieter.
## Either can be shot dead, and the other runs off alone. They are back on the next visit.
## A recording in content/hub/voices/lovers is played along with their line. The Lair keeps them from one rebuild to the next.
const LINE := "How did you find us down here???"
const FROM := -540.0           # their stretch of the floor: clear of the lift and the end wall
const TO := 980.0
const PACE := 62.0             # px a second
const SIGHT := 430.0           # someone this close is about to find them, so they had better be kissing
const NEAR := 150.0            # and this close, they notice
const HP := 100.0
const FLEE := 210.0
const LINGER := 1.4            # seconds the kiss lasts with someone right there
enum { KISS, STROLL, CAUGHT }
var visitors: Array = []       # where the players are along the floor
var doing := KISS
var words := ""
var hp := [HP, HP]             # his and hers
var fx: Node                   # where they burst
var _flash := [0.0, 0.0]
var _him := Sprite2D.new()
var _her := Sprite2D.new()
var _feet: Array[Sprite2D] = []           # two of his, then two of hers
var _bubble := Node2D.new()
var _left := 6.0               # seconds more of this
var _kissed := 0.0
var _shy := 0.0                # seconds before they can be caught again
var _seen := false
var _goal := 0.0
var _way := 1.0
var _apart := 30.0             # how far each is from the middle
var _hop := 1.0                # 0 to 1 through the jump they give
var _t := 0.0
var _voice := AudioStreamPlayer.new()
var _chatter := Chatter.new("lovers")
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	position = Vector2(_rng.randf_range(0.0, TO), 300)

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	for i in 4:
		var s := Sprite2D.new()
		s.texture = load("res://themes/neon/folk/%s/foot.png" % ("wizard" if i < 2 else "sage"))
		s.scale = Vector2(0.4, 0.4)
		add_child(s)
		_feet.append(s)
	for s in [_him, _her]:
		s.scale = Vector2(0.5, 0.5)
		add_child(s)
	add_child(_voice)
	add_child(_chatter)
	var heard := Folk.recordings("lovers").values()
	if not heard.is_empty(): _voice.stream = heard[0]
	_bubble.position = Vector2(0, -140)
	_bubble.z_index = 6
	_bubble.draw.connect(func(): if doing == CAUGHT: Folk.speech(_bubble, words, _left, Style.PINK))
	add_child(_bubble)
	_pose("kiss")

func _pose(mood: String) -> void:
	_him.texture = load("res://themes/neon/folk/lovers/him_%s.png" % mood)
	_her.texture = load("res://themes/neon/folk/lovers/her_%s.png" % mood)

func alive(i: int) -> bool: return hp[i] > 0.0
func both() -> bool: return alive(0) and alive(1)

## Where one of them can be hit: him, then her.
func body(i: int) -> Rect2: return Rect2(position + Vector2((i * 2.0 - 1.0) * _apart - 24.0, -92.0), Vector2(48, 92))

func hurt(i: int, damage: float, dir: Vector2) -> void:
	hp[i] -= damage
	_flash[i] = 1.0
	if alive(i):
		if both() and doing == KISS: stroll()
		return
	for s in [[_him, _her][i], _feet[i * 2], _feet[i * 2 + 1]]:
		if fx != null: Burst.spawn(fx, s, dir)
		s.visible = false
	_voice.stop()
	_chatter.stop()
	words = ""
	doing = STROLL
	if not (alive(0) or alive(1)): return queue_redraw()
	stroll()
	_pose("caught")
	_hop = 0.0

func kiss() -> void:
	doing = KISS
	_kissed = 0.0
	_left = _rng.randf_range(4.0, 8.0)
	_pose("kiss")

func stroll() -> void:
	doing = STROLL
	words = ""
	_goal = _spot()
	_pose("stroll" if both() else "caught")

func _caught(side: float) -> void:
	doing = CAUGHT
	words = LINE
	_left = 4.0
	_hop = 0.0
	if side != 0.0: _way = side
	_pose("caught")
	if _voice.stream != null: _voice.play()

## The best of a few places: a fair walk from here, and away from company.
func _spot() -> float:
	var best := position.x
	var most := -INF
	for i in 6:
		var at := _rng.randf_range(FROM, TO)
		var room := minf(absf(at - position.x), 500.0)
		for v in visitors: room = minf(room, absf(at - v))
		if room > most:
			most = room
			best = at
	return best

func _process(dt: float) -> void:
	_t += dt
	for i in 2:
		_flash[i] = move_toward(_flash[i], 0.0, dt * 6.0)
		[_him, _her][i].modulate = Color.WHITE * (1.0 + _flash[i] * 2.0)
	if not (alive(0) or alive(1)): return
	_left -= dt
	_shy = maxf(0.0, _shy - dt)
	var closest := INF
	var side := 0.0
	for v in visitors:
		if absf(v - position.x) < closest:
			closest = absf(v - position.x)
			side = signf(v - position.x)
	var came := closest < SIGHT and not _seen
	_seen = closest < SIGHT
	match doing:
		KISS:
			_kissed += dt
			if came: _left = maxf(_left, 4.0)
			if closest < NEAR and _shy == 0.0:
				if _kissed > LINGER: _caught(side)
			elif _left <= 0.0: stroll()
		STROLL:
			_way = signf(_goal - position.x) if _goal != position.x else _way
			position.x = move_toward(position.x, _goal, (PACE if both() else FLEE) * dt)
			if not both():
				if position.x == _goal: stroll()
			elif position.x == _goal or _shy == 0.0 and (came or closest < NEAR): kiss()
		CAUGHT:
			if _left <= 0.0:
				_shy = 8.0
				stroll()
	_chatter.mouth(doing == CAUGHT and _left > 0.5 and _voice.stream == null and Chatter.flap(_t), closest)
	_stand(dt)
	_bubble.queue_redraw()
	queue_redraw()

func _stand(dt: float) -> void:
	_apart = move_toward(_apart, [30.0, 36.0, 58.0][doing], dt * (200.0 if doing == CAUGHT else 60.0))
	_hop = minf(1.0, _hop + dt * 5.0)
	var walking := doing == STROLL
	for i in 2:
		var s := i * 2.0 - 1.0
		var body: Sprite2D = [_him, _her][i]
		var step := _t * (9.0 if both() else 20.0) + i * 0.9
		body.flip_h = i == 1 if doing == KISS else _way < 0.0
		body.position = Vector2(s * _apart, -44.0 - sin(_hop * PI) * 16.0 - (absf(sin(step)) * 3.0 if walking else 0.0))
		body.rotation = -s * 0.09 + sin(_t * 2.2) * 0.03 if doing == KISS else 0.0
		for k in 2:
			var foot := _feet[i * 2 + k]
			var turn := step + k * PI
			foot.flip_h = body.flip_h
			foot.position = Vector2(s * _apart + (k * 2.0 - 1.0) * 10.0, -6.0 - sin(_hop * PI) * 16.0)
			if walking: foot.position += Vector2(-cos(turn) * 6.0 * _way, -maxf(0.0, sin(turn)) * 6.0)

## Small hearts drift up while they kiss.
func _draw() -> void:
	if doing != KISS: return
	var k := fposmod(_t / 1.8, 1.0)
	var at := Vector2(snappedf(sin(_t * 2.0) * 8.0, 3), snappedf(-125.0 - k * 80.0, 3))
	for r in [[-9, -6, 6, 6], [3, -6, 6, 6], [-12, 0, 24, 6], [-9, 6, 18, 3], [-6, 9, 12, 3], [-3, 12, 6, 3]]:
		draw_rect(Rect2(at + Vector2(r[0], r[1]), Vector2(r[2], r[3])), Color(Style.PINK, sin(k * PI)))
