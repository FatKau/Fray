class_name Prompts extends RefCounted
## Names buttons the way the player's own controller or keyboard does.
## Pass a player's device, or nothing for "whatever was touched last".
const NAMES := {
	"ps": {"jump": "X", "block": "Circle", "shoot": "R2", "menu": "Triangle", "dash": "Square", "start": "Options", "back": "Share"},
	"xbox": {"jump": "A", "block": "B", "shoot": "RT", "menu": "Y", "dash": "X", "start": "Menu", "back": "View"},
	"mouse": {"jump": "Space", "block": "right click", "shoot": "left click", "menu": "Tab", "dash": "a double tap", "start": "Esc", "back": "Q"},
	"arrows": {"jump": "/", "block": ",", "shoot": ".", "menu": "Tab", "dash": "a double tap", "start": "Esc", "back": "Q"},
}
static var last := ""           # style of the last thing touched

## "ps" or "xbox", from what the controller calls itself.
static func pad_style(id: int) -> String:
	var n := Input.get_joy_name(id).to_lower()
	for k in ["ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "playstation"]:
		if n.contains(k): return "ps"
	return "ps" if n == "wireless controller" else "xbox"

static func style(dev: LocalInput = null) -> String:
	if dev != null: return pad_style(dev.pad) if dev.kind == "pad" else dev.kind
	if last == "":
		var pads := Input.get_connected_joypads()
		return "mouse" if pads.is_empty() else pad_style(pads[0])
	return last

static func btn(action: String, dev: LocalInput = null) -> String:
	var look := style(dev)
	var kind := "pad" if look in ["ps", "xbox"] else look
	var bound: Array = Binds.of(kind).get(action, [])
	return Binds.name_of(bound[0], look) if bound.size() > 0 else NAMES[look][action]

static func is_pad(dev: LocalInput = null) -> bool:
	return style(dev) in ["ps", "xbox"]

## Remembers whether the keyboard or a controller was used most recently.
static func note(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.5): last = pad_style(ev.device)
	elif ev is InputEventKey or ev is InputEventMouseButton: last = "mouse"

## Class descriptions say "{dash}" where the control differs.
static func blurb(text: String, dev: LocalInput = null) -> String:
	return text.replace("{dash}", "Press %s to dash" % btn("dash", dev) if is_pad(dev) else "Double tap to dash")
