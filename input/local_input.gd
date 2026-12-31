class_name LocalInput extends RefCounted
## One local device: "mouse" (WASD + mouse), "arrows" (arrow keys) or "pad" with a pad number.
var kind := "mouse"
var pad := 0
var _aim := Vector2.RIGHT

func _init(kind_: String, pad_ := 0) -> void:
	kind = kind_
	pad = pad_

func label() -> String:
	return {"mouse": "WASD + mouse", "arrows": "Arrow keys", "pad": "Controller %d" % (pad + 1)}[kind]

func help() -> String:
	var n := func(a: String) -> String: return Prompts.btn(a, self)
	return "%s jump, %s shoot, %s block" % [n.call("jump"), n.call("shoot"), n.call("block")] + (". Aim with arrows" if kind == "arrows" else "")

func connected() -> bool:
	return kind != "pad" or pad in Input.get_connected_joypads()

## origin is where this player's fighter is on screen, for mouse aim. In menus, up never means jump.
func frame(menu := false, origin := Vector2.ZERO, mouse := Vector2.ZERO) -> SimInput:
	var m := Vector2.ZERO
	var b := 0
	match kind:
		"mouse", "arrows":
			var on := func(a: String) -> int: return int(Binds.held(kind, a, pad, menu))
			m = Vector2(on.call("right") - on.call("left"), on.call("down") - on.call("up"))
			if on.call("jump"): b |= SimInput.JUMP
			if on.call("shoot"): b |= SimInput.SHOOT
			if on.call("block"): b |= SimInput.BLOCK
			if on.call("dash"): b |= SimInput.DASH
			if on.call("taunt"): b |= SimInput.TAUNT
			if kind == "arrows":
				if m != Vector2.ZERO: _aim = m.normalized()
			elif mouse.distance_to(origin) > 4.0: _aim = (mouse - origin).normalized()
		"pad":
			m = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.2)
			var d := Vector2(int(_btn(JOY_BUTTON_DPAD_RIGHT)) - int(_btn(JOY_BUTTON_DPAD_LEFT)),
				int(_btn(JOY_BUTTON_DPAD_DOWN)) - int(_btn(JOY_BUTTON_DPAD_UP)))
			if d != Vector2.ZERO: m = d
			var a := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, 0.35)
			if a != Vector2.ZERO: _aim = a.normalized()
			elif m.length() > 0.5: _aim = m.normalized()
			if Binds.held(kind, "jump", pad): b |= SimInput.JUMP
			if Binds.held(kind, "shoot", pad): b |= SimInput.SHOOT
			if Binds.held(kind, "block", pad): b |= SimInput.BLOCK
			if Binds.held(kind, "dash", pad): b |= SimInput.DASH
			if Binds.held(kind, "taunt", pad): b |= SimInput.TAUNT
			b |= SimInput.PAD
	return SimInput.make(m, _aim, b)

## A short, gentle buzz as they take a hit, a little firmer for a big one. Damage that runs on, like poison, gives none.
const STEADY := ["zone", "burn", "poison", "decay", "fray", "drown"]
static func buzz_for(kind_: String, amount: float) -> float:
	if kind_ in STEADY or amount < 10.0: return 0.0
	return lerpf(0.18, 0.4, clampf((amount - 10.0) / 70.0, 0.0, 1.0))

func buzz(strength: float) -> void:
	if kind == "pad" and strength > 0.0: Input.start_joy_vibration(pad, strength, strength * 0.4, 0.13)

func _btn(b: JoyButton) -> bool:
	return Input.is_joy_button_pressed(pad, b)

func _stick(x: JoyAxis, y: JoyAxis, dead: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, x), Input.get_joy_axis(pad, y))
	return Vector2.ZERO if v.length() < dead else v.limit_length(1.0)
