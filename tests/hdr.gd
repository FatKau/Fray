extends SceneTree
## The HDR setting: off until it is chosen, remembered, and without it no colour is touched.
class Hand extends LocalInput:
	func connected() -> bool: return true
	func frame(_m := false, _f := Vector2.ZERO, _o := Vector2.ZERO) -> SimInput: return SimInput.new()

var failed := 0

func ok(good: bool, what: String) -> void:
	if not good:
		failed += 1
		print("FAIL: ", what)

func _init() -> void: go.call_deferred()

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	ok(ProjectSettings.get_setting("application/config/project_settings_override") == "user://renderer.cfg", "the game reads the choice as it starts")
	ok(not Hdr.linear() and Hdr.gain == 1.0, "off to begin with")
	Hdr.path_ = "user://test_renderer.cfg"
	DirAccess.remove_absolute(Hdr.path_)
	ok(not Hdr.wanted() and Hdr.shown() == "Off" and not Hdr.waiting(), "and says so")
	for c in [Color(0.2, 0.7, 1.0, 0.4), Color.WHITE]:
		for same in [Hdr.beam(c), Hdr.veil(c), Hdr.wash(c)]: ok(same == c, "without it colours are left alone, %s" % same)
	ok(Hdr.glow() == Color.WHITE, "lights too")
	Hdr.set_peak(4.0)
	ok(Hdr.gain == 1.0, "even on a screen that could do more")
	var hub := Hub.new()
	hub.home = root
	root.add_child(hub)
	await process_frame
	var hand := Hand.new("mouse")
	hub._devices.append(hand)
	hub.join(hand)
	var s: Dictionary = hub.humans()[0]
	s.opt = Hub.SETTINGS.find(Hub.HDR_ROW)
	ok(s.opt >= 0, "it is in the settings")
	var press := func(x: float) -> void: hub._settings_input(s, SimInput.make(Vector2(x, 0), Vector2.RIGHT, 0), SimInput.new())
	press.call(1.0)
	ok(Hdr.wanted() and Hdr.waiting() and Hdr.shown() == "On after a restart", "chosen: %s" % Hdr.shown())
	ok("restarts" in Hdr.help("Space"), "with a way to do that: %s" % Hdr.help("Space"))
	var file := ConfigFile.new()
	ok(file.load(Hdr.path_) == OK and file.get_value("rendering", "renderer/rendering_method") == "forward_plus" and file.get_value("rendering", "viewport/hdr_2d") and file.get_value("display", "window/hdr/request_hdr_output"), "what Godot needs is in the file")
	press.call(-1.0)
	ok(not Hdr.wanted() and Hdr.shown() == "Off", "and off again")
	print("hdr: %d failed" % failed)
	quit(failed)
