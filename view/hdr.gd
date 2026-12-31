class_name Hdr
## HDR output, for screens that have it. Lights get brighter than white by as much as the screen can manage; on any other
## screen the gain is 1 and nothing is brightened. It needs another renderer, which Godot picks before anything else as it
## starts, so the setting is a file that project.godot tells it to read (project_settings_override), and takes a restart.
## Without the file Fray runs exactly as it does without any of this.
const FILE := """[rendering]
renderer/rendering_method="forward_plus"
rendering_device/driver.windows="d3d12"
viewport/hdr_2d=true
[display]
window/hdr/request_hdr_output=true
"""
static var path_ := "user://renderer.cfg"
const MOST := 3.5              # times white: more is glaring in a fight
static var gain := 1.0

## Follows the screen: HDR switched on in Windows, the window dragged to another monitor, the brightness turned.
static func follow(w: Window) -> void:
	w.output_max_linear_value_changed.connect(set_peak)
	set_peak(w.get_output_max_linear_value())

static func set_peak(v: float) -> void:
	var was := gain
	gain = clampf(v, 1.0, MOST) if linear() else 1.0
	RenderingServer.global_shader_parameter_set("hdr_gain", gain)
	# What is drawn once and kept has its old brightness.
	if gain != was and Engine.get_main_loop() is SceneTree: (Engine.get_main_loop() as SceneTree).root.propagate_call("queue_redraw")

static func wanted() -> bool: return FileAccess.file_exists(path_)

static func choose(on: bool) -> void:
	if on == wanted(): return
	if not on:
		DirAccess.remove_absolute(path_)
		return
	var f := FileAccess.open(path_, FileAccess.WRITE)
	if f != null: f.store_string(FILE)

## The choice is not what is running yet.
static func waiting() -> bool: return wanted() != linear()

static func shown() -> String:
	if waiting(): return "%s after a restart" % ("On" if wanted() else "Off")
	return "On" if wanted() else "Off"

## A line for the settings.
static func help(button: String) -> String:
	if waiting(): return "%s restarts Fray now" % button
	if not wanted(): return "Makes lights brighter than white, on a screen that can show HDR"
	if gain > 1.0: return "This screen shows lights up to %.1f times as bright as white" % gain
	return "This screen is not showing HDR. Turn on Use HDR in Windows: Settings, System, Display. Or move Fray to a screen that has it"

## The same game again, where it was.
static func restart(w: Window) -> void:
	var args := PackedStringArray()
	if OS.has_feature("editor"): args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	if w.mode == Window.MODE_FULLSCREEN: args.append("--fullscreen")
	else: args.append_array(["--windowed", "--resolution", "%dx%d" % [w.size.x, w.size.y], "--position", "%d,%d" % [w.position.x, w.position.y]])
	OS.set_restart_on_exit(true, args)
	w.get_tree().quit()

## A colour that gives off light: brighter than white at lit 1, by as much as the screen allows. Without HDR, just the colour.
static func beam(c: Color, lit := 1.0) -> Color:
	if gain <= 1.0: return c
	var l := c.srgb_to_linear() * lerpf(1.0, gain, lit)
	return Color(Color(l.r, l.g, l.b).linear_to_srgb(), c.a)

## For things drawn without a shader of their own: a modulate that makes them shine. lit: 0 to 1.
static func glow(lit := 1.0) -> Color:
	var g := lerpf(1.0, gain, lit)
	return Color(g, g, g).linear_to_srgb()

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
