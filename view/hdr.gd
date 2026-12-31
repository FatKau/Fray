class_name Hdr
## HDR output, for screens that have it. Lights get brighter than white by as much as the screen can manage; on any other
## screen the gain is 1 and nothing is brightened. F10 switches it off and on.
const MOST := 3.5              # times white: more is glaring in a fight
static var gain := 1.0

## Follows the screen: HDR switched on in Windows, the window dragged to another monitor, the brightness turned.
static func follow(w: Window) -> void:
	w.output_max_linear_value_changed.connect(set_peak)
	set_peak(w.get_output_max_linear_value())

static func set_peak(v: float) -> void:
	gain = clampf(v, 1.0, MOST)
	RenderingServer.global_shader_parameter_set("hdr_gain", gain)

## For things drawn without a shader of their own: a modulate that makes them shine. lit: 0 to 1.
static func glow(lit := 1.0) -> Color:
	var g := lerpf(1.0, gain, lit)
	return Color(g, g, g).linear_to_srgb()

static func status(w: Window, wanted: bool) -> String:
	if wanted and not w.hdr_output_requested: return "This PC cannot show HDR here."
	if not w.hdr_output_requested: return "HDR off"
	if gain > 1.0: return "HDR on: lights up to %.1f times white" % gain
	return "HDR asked for, but this screen is not showing it.\nTurn on Use HDR in Windows: Settings, System, Display."

## HDR mixes see-through things as light, not as paint: dark veils come out thinner, and glows over the dark stronger.
## These two put the strengths back to what they were chosen as. Without HDR they change nothing.
static func veil(c: Color) -> Color: return Color(c, 1.0 - pow(1.0 - c.a, 2.2)) if linear() else c
static func wash(c: Color) -> Color: return Color(c, pow(c.a, 1.7)) if linear() else c

static func linear() -> bool: return RenderingServer.get_current_rendering_method() != "gl_compatibility"

## The same for the panels of the shared theme. Done once; the theme stays loaded.
static var _theme: Theme
static func fit(t: Theme) -> void:
	if t == _theme or not linear(): return
	_theme = t
	var done := []
	for type in t.get_stylebox_type_list(): for name_ in t.get_stylebox_list(type):
		var box := t.get_stylebox(name_, type) as StyleBoxFlat
		if box == null or box in done: continue
		done.append(box)
		box.bg_color = veil(box.bg_color)
		box.shadow_color = wash(box.shadow_color)
