class_name Binds extends RefCounted
## Which keys and buttons do what, per kind of device. Changed in Settings > Controls.
## A binding is "k:<physical key>", "m:<mouse button>", "j:<pad button>" or "a:<pad trigger axis>".
const PATH := "user://keybinds.json"
const LABELS := {"jump": "Jump", "shoot": "Shoot", "block": "Block", "dash": "Dash (Shinobi)", "taunt": "Taunt", "left": "Move left", "right": "Move right", "up": "Up", "down": "Down / squat"}
static var _map := {}

static func defaults(kind: String) -> Dictionary:
	var k := func(c: Key) -> String: return "k:%d" % c
	var j := func(b: JoyButton) -> String: return "j:%d" % b
	match kind:
		"mouse": return {"jump": [k.call(KEY_SPACE), k.call(KEY_W)], "shoot": ["m:%d" % MOUSE_BUTTON_LEFT], "block": ["m:%d" % MOUSE_BUTTON_RIGHT, k.call(KEY_SHIFT)], "dash": [], "taunt": [k.call(KEY_T)],
			"left": [k.call(KEY_A)], "right": [k.call(KEY_D)], "up": [k.call(KEY_W)], "down": [k.call(KEY_S)]}
		"arrows": return {"jump": [k.call(KEY_SLASH)], "shoot": [k.call(KEY_PERIOD)], "block": [k.call(KEY_COMMA)], "dash": [], "taunt": [k.call(KEY_M)],
			"left": [k.call(KEY_LEFT)], "right": [k.call(KEY_RIGHT)], "up": [k.call(KEY_UP)], "down": [k.call(KEY_DOWN)]}
	# Controllers move with the stick or pad arrows, so only the buttons change.
	return {"jump": [j.call(JOY_BUTTON_A), j.call(JOY_BUTTON_LEFT_SHOULDER)], "shoot": ["a:%d" % JOY_AXIS_TRIGGER_RIGHT, j.call(JOY_BUTTON_RIGHT_SHOULDER)],
		"block": [j.call(JOY_BUTTON_B), "a:%d" % JOY_AXIS_TRIGGER_LEFT], "dash": [j.call(JOY_BUTTON_X)], "taunt": [j.call(JOY_BUTTON_Y)]}

static func of(kind: String) -> Dictionary:
	if not _map.has(kind):
		var m := defaults(kind)
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		if saved is Dictionary:
			for a in saved.get(kind, {}):
				if m.has(a): m[a] = saved[kind][a]
		_map[kind] = m
	return _map[kind]

## One input for one action. If another action had it, the two swap.
static func assign(kind: String, action: String, code: String) -> void:
	var m := of(kind)
	var old: Array = m[action]
	for a in m:
		# Up and jump share W by default, and may go on sharing.
		if a == action or not code in m[a] or [a, action] in [["up", "jump"], ["jump", "up"]]: continue
		m[a] = m[a].filter(func(c): return c != code)
		if m[a].is_empty(): m[a] = old.duplicate()
	m[action] = [code]
	_save()

static func reset(kind: String) -> void:
	_map[kind] = defaults(kind)
	_save()

static func _save() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	var out: Dictionary = saved if saved is Dictionary else {}
	for kind in _map: out[kind] = _map[kind]
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(out, "\t"))

## Whether any binding of an action is held. In menus, a key that is also "up" does not count as jump.
static func held(kind: String, action: String, pad: int, menu := false) -> bool:
	for code in of(kind).get(action, []):
		if menu and action == "jump" and code in of(kind).get("up", []): continue
		var n := int(code.substr(2))
		match code[0]:
			"k": if Input.is_physical_key_pressed(n): return true
			"m": if Input.is_mouse_button_pressed(n): return true
			"j": if Input.is_joy_button_pressed(pad, n): return true
			"a": if Input.get_joy_axis(pad, n) > 0.4: return true
	return false

## The binding a press stands for, or "" if this device could not have made it.
static func code_of(ev: InputEvent, kind: String, pad: int) -> String:
	if kind == "pad":
		if ev is InputEventJoypadButton and ev.pressed and ev.device == pad and ev.button_index != JOY_BUTTON_START: return "j:%d" % ev.button_index
		if ev is InputEventJoypadMotion and ev.device == pad and ev.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and ev.axis_value > 0.6: return "a:%d" % ev.axis
		return ""
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode != KEY_ESCAPE: return "k:%d" % ev.physical_keycode
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]: return "m:%d" % ev.button_index
	return ""

## The binding's name, as printed on this kind of controller ("ps" or "xbox") or keyboard.
static func name_of(code: String, style: String) -> String:
	var n := int(code.substr(2))
	var ps := style == "ps"
	match code[0]:
		"m": return {MOUSE_BUTTON_LEFT: "left click", MOUSE_BUTTON_RIGHT: "right click", MOUSE_BUTTON_MIDDLE: "middle click"}.get(n, "mouse button %d" % n)
		"a": return ("L2" if ps else "LT") if n == JOY_AXIS_TRIGGER_LEFT else ("R2" if ps else "RT")
		"j":
			var names: Array = ["X", "Circle", "Square", "Triangle", "Share", "PS", "Options", "L3", "R3", "L1", "R1"] if ps else ["A", "B", "X", "Y", "View", "Guide", "Menu", "LS", "RS", "LB", "RB"]
			names += ["D-pad up", "D-pad down", "D-pad left", "D-pad right", "Mic" if ps else "Share"]
			return names[n] if n < names.size() else "button %d" % n
	var words := {KEY_SLASH: "/", KEY_PERIOD: ".", KEY_COMMA: ",", KEY_SPACE: "Space"}
	return words.get(n, OS.get_keycode_string(n))
