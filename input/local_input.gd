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
	return {"mouse": "Space jump, click shoot, Shift block",
		"arrows": "/ jump, . shoot, , block. Aim with arrows",
		"pad": "A jump, RT or X shoot, LT or B block"}[kind]

func connected() -> bool:
	return kind != "pad" or pad in Input.get_connected_joypads()

func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

## origin is where this player's fighter is on screen, for mouse aim. In menus, up never means jump.
func frame(menu := false, origin := Vector2.ZERO, mouse := Vector2.ZERO) -> SimInput:
	var m := Vector2.ZERO
	var b := 0
	match kind:
		"mouse":
			m = Vector2(int(_key(KEY_D)) - int(_key(KEY_A)), int(_key(KEY_S)) - int(_key(KEY_W)))
			if _key(KEY_SPACE) or (not menu and _key(KEY_W)): b |= SimInput.JUMP
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): b |= SimInput.SHOOT
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _key(KEY_SHIFT): b |= SimInput.BLOCK
			if mouse.distance_to(origin) > 4.0: _aim = (mouse - origin).normalized()
		"arrows":
			m = Vector2(int(_key(KEY_RIGHT)) - int(_key(KEY_LEFT)), int(_key(KEY_DOWN)) - int(_key(KEY_UP)))
			if _key(KEY_SLASH): b |= SimInput.JUMP
			if _key(KEY_PERIOD): b |= SimInput.SHOOT
			if _key(KEY_COMMA): b |= SimInput.BLOCK
			if m != Vector2.ZERO: _aim = m.normalized()
		"pad":
			m = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.2)
			var d := Vector2(int(_btn(JOY_BUTTON_DPAD_RIGHT)) - int(_btn(JOY_BUTTON_DPAD_LEFT)),
				int(_btn(JOY_BUTTON_DPAD_DOWN)) - int(_btn(JOY_BUTTON_DPAD_UP)))
			if d != Vector2.ZERO: m = d
			var a := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, 0.35)
			if a != Vector2.ZERO: _aim = a.normalized()
			elif m.length() > 0.5: _aim = m.normalized()
			if _btn(JOY_BUTTON_A) or _btn(JOY_BUTTON_LEFT_SHOULDER): b |= SimInput.JUMP
			if _btn(JOY_BUTTON_X) or _btn(JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.4: b |= SimInput.SHOOT
			if _btn(JOY_BUTTON_B) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.4: b |= SimInput.BLOCK
	return SimInput.make(m, _aim, b)

func _btn(b: JoyButton) -> bool:
	return Input.is_joy_button_pressed(pad, b)

func _stick(x: JoyAxis, y: JoyAxis, dead: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, x), Input.get_joy_axis(pad, y))
	return Vector2.ZERO if v.length() < dead else v.limit_length(1.0)
