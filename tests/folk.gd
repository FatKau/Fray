extends SceneTree
## The lobby's locals: they wander on the ground within their own stretch, stop for visitors, and say their recordings.
## godot --headless --path . -s tests/folk.gd
class Hand extends LocalInput:
	func connected() -> bool: return true
	func frame(_m := false, _f := Vector2.ZERO, _o := Vector2.ZERO) -> SimInput: return SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)

var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	Achievements.path_ = "user://test_achievements.json"
	# Two bubbles for all, and three short recordings for the frog, one of them named after a bubble.
	Folk.voices = "user://test_voices/"
	DirAccess.make_dir_recursive_absolute("user://test_voices/frog")
	FileAccess.open("user://test_voices/lines.json", FileAccess.WRITE).store_string('{"anyone": ["Good evening, all!", "Nice hat"], "frog": ["Ribbit"]}')
	for i in 3:
		var w := AudioStreamWAV.new()
		w.mix_rate = 8000
		w.data = PackedByteArray(range(3200 + i * 200).map(func(_n): return 0))
		w.save_to_wav("user://test_voices/frog/%s.wav" % ["good evening all", "line1", "line2"][i])
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var hub = m.lobby
	var h := Hand.new("mouse")
	hub._devices.append(h)
	hub.join(h)
	hub._build()
	var frog: Folk = hub._folk[0]
	var wizard: Folk = hub._folk[1]
	ok(hub._folk.size() == 5 and frog.lines.size() == 5 and wizard.lines.size() == 2, "five of them, with 5 lines for the frog and 2 for the wizard")
	ok(frog.lines[0].sound != null and frog.lines[1].sound == null and frog.lines[3].text == "", "a recording named after a bubble goes with it")
	# Next stops, many times over: rarely right beside somebody.
	var close := 0
	var free: Array = hub._folk.filter(func(o): return o.host == null)
	for i in 400:
		var n: Folk = free[i % 4]
		n.x = n._spot(n._anywhere)
		n._goal = n.x
		if hub._folk.any(func(o): return o != n and absf(o.x - n.x) < 110.0): close += 1
	ok(close < 24, "they spread out: %d of 400 stops are beside someone" % close)
	# Nobody about: they stroll.
	hub.view.sim.fighters[0].pos = Vector2(4040, 60)
	var span := {}
	var step := 0.0
	var grounded := true
	for n in free:
		n._rest = 0.0
		n._goal = Folk.WHO[n.id].to if n.x < (Folk.WHO[n.id].from + Folk.WHO[n.id].to) * 0.5 else Folk.WHO[n.id].from
	var until := Time.get_ticks_msec() + 9000
	var was := {}
	while Time.get_ticks_msec() < until:
		await process_frame
		for n in free:
			if was.has(n): step = maxf(step, absf(n.x - was[n]))
			was[n] = n.x
			span[n.id] = [minf(span.get(n.id, [n.x])[0], n.x), maxf(span.get(n.id, [n.x, n.x])[1], n.x)]
			if n.x < Folk.WHO[n.id].from - 1.0 or n.x > Folk.WHO[n.id].to + 1.0 or absf(n.position.y - Folk.ground(n.x)) > 1.0: grounded = false
	ok(span.values().all(func(s): return s[1] - s[0] > 60.0) and step < 25.0, "they wander without jumping about: %.1f px at most in a frame" % step)
	ok(grounded, "each keeps to its own stretch, feet on the ground")
	# A visitor.
	frog.x = 0.0
	frog._bored = 0.0
	frog._quiet = 0.0
	hub.view.sim.fighters[0].pos = Vector2(90, 440)
	for i in 12: await process_frame
	ok(frog.talking() and frog._way > 0.0 and frog._cheer > 0.0, "the frog turns to a visitor and speaks")
	while not frog.voice.playing: frog.say()
	hub._build()
	await process_frame
	ok(frog.voice.playing and frog.is_inside_tree(), "changing character does not cut it off")
	var said := {}
	frog._left.clear()
	Folk._lately.clear()
	for i in 5:
		frog.say()
		said[[frog._words, frog.voice.stream]] = true
	ok(said.size() == 5, "lines are not repeated until all are used")
	# A real shot, then enough to finish it off, then the way back.
	wizard.x = 400.0
	frog.x = -300.0
	for n in [wizard, frog]:
		n._goal = n.x
		n._rest = 99.0
	var sim: Sim = hub.view.sim
	var fire := func() -> void:
		var s := SimShot.new()
		s.owner = 0
		s.pos = Vector2(250, Folk.ground(400.0) - 40.0)
		s.vel = Vector2(1680, 0)
		s.damage = 35.0
		sim.shots.append(s)
		for i in 400:
			await process_frame
			if s.dead: return
	sim.fighters[0].pos = Vector2(4040, 60)
	await fire.call()
	ok(is_equal_approx(wizard.hp, 65.0) and wizard.gone <= 0.0, "a shot hurts whoever it reaches: %.0f left" % wizard.hp)
	await fire.call()
	await fire.call()
	ok(wizard.gone > 0.0 and not wizard.visible and frog.hp == Folk.HP, "three kill, and nobody else is hurt")
	sim._ev("explode", Vector2(-300, Folk.ground(-300.0) - 30.0), {"radius": 150.0})
	hub._hit_folk()
	ok(frog.hp < Folk.HP, "blasts hurt too")
	var lady: Folk = hub._folk[2]
	ok(lady.gone <= 0.0, "and the rest carry on")
	hub._build()
	var end := Time.get_ticks_msec() + 8000
	while wizard.gone > 0.0 and Time.get_ticks_msec() < end: await process_frame
	ok(wizard.visible and wizard.hp == Folk.HP, "it comes back whole, even if the lobby was rebuilt meanwhile")
	# He combusts, with company, and comes back from that as well.
	wizard.laters = [{"text": "Bye", "sound": null}]
	wizard._show = 0.0
	wizard.voice.stop()
	wizard._next_fuse = 0.0
	wizard.x = 400.0
	sim = hub.view.sim
	sim.fighters[0].pos = Vector2(200, Folk.ground(200.0) - 40.0)
	await process_frame
	await process_frame
	ok(wizard._fuse > 0.0 and wizard._words == "Bye", "the wizard says goodbye and catches fire")
	end = Time.get_ticks_msec() + 12000
	while wizard.gone <= 0.0 and Time.get_ticks_msec() < end: await process_frame
	ok(wizard.gone > 0.0 and sim.fighters[0].alive, "he goes up, and hurts nobody else")
	while wizard.gone > 0.0 and Time.get_ticks_msec() < end: await process_frame
	ok(wizard.visible and wizard._fuse <= 0.0, "and is back")
	# Parkour: up the steps and back to the ground, both ways it can go.
	var sage: Folk = hub._folk[4]
	hub.view.sim.fighters[0].pos = Vector2(0, 440)
	for start in [3690.0, 4390.0]:
		sage.x = start
		sage._goal = start
		sage._set_off()
		var top := INF
		var leap := 0.0
		var prev := Vector2(sage.x, Folk.ground(sage.x))
		var landed := {}
		end = Time.get_ticks_msec() + 12000
		while not sage._route.is_empty() and Time.get_ticks_msec() < end:
			await process_frame
			if sage._air == "": landed[roundi(sage._y)] = true
			top = minf(top, sage._y)
			leap = maxf(leap, Vector2(sage.x, sage._y).distance_to(prev))
			prev = Vector2(sage.x, sage._y)
		ok(sage._route.is_empty() and landed.has(360) and landed.has(245) and leap < 60.0 and absf(sage._y - Folk.ground(sage.x)) < 1.0, "she hops the steps from %.0f and lands back on the ground" % start)
	await chirps(hub)
	# With the real lines, no two in a row match, whoever speaks.
	Folk.voices = "res://content/hub/voices/"
	Folk._lately.clear()
	var heard: Array = []
	var echo := false
	for n in hub._folk:
		n.lines = Folk.repertoire(n.id).lines
		n._left.clear()
	for i in 80:
		var n: Folk = hub._folk[i % 5]
		n.say()
		if n._words in heard.slice(-6): echo = true
		heard.append(n._words)
	ok(not echo and hub._folk.all(func(n): return n.lines.size() >= 12), "plenty to say, and no echoes")
	ok(Folk.repertoire("sage").back.size() == Folk.repertoire("frog").back.size() - 1, "a shared line can be kept from one of them")
	Folk.voices = "user://test_voices/"
	for f in DirAccess.get_files_at("user://test_voices/frog"): DirAccess.remove_absolute("user://test_voices/frog/" + f)
	DirAccess.remove_absolute("user://test_voices/frog")
	DirAccess.remove_absolute("user://test_voices/lines.json")
	DirAccess.remove_absolute("user://test_voices")
	print("folk: %d failed" % fails)
	quit(1 if fails else 0)

## The little noises that go with a bubble.
func chirps(hub: Hub) -> void:
	var frog: Folk = hub._folk[0]
	var c: Chatter = frog.chatter
	var me: SimFighter = hub.view.sim.fighters[0]
	for n in hub._folk:
		n.set_process(false)
		n._bored = INF
		n._quiet = INF
		n._show = 0.0
		n.voice.stop()
	frog.gone = 0.0
	frog.hp = Folk.HP
	frog.visible = true
	frog.x = 0.0
	frog._goal = 0.0
	frog._rest = INF
	# Lets it say this from start to finish, and counts how often the mouth opened and how many chirps there were.
	var say := func(l: Dictionary, away: float) -> Array:
		me.pos = Vector2(frog.x + away, Folk.ground(frog.x) - 30.0)
		frog._speak(l)
		var flaps := 0
		var was := c.chirps
		var open := false
		var stray := 0
		for i in 60 * 6:
			var before := c.chirps
			frog._process(1.0 / 60.0)
			var now: bool = frog.skin._plain == frog._faces[1]
			if now and not open: flaps += 1
			elif c.chirps != before: stray += 1
			open = now
		return [flaps, c.chirps - was, stray]
	var line := {"text": "I had flies for breakfast. Again", "sound": null}
	var sum := [0, 0, 0]
	for i in 40:
		var got: Array = say.call(line, 100.0)
		for k in 3: sum[k] += got[k]
	ok(sum[2] == 0 and sum[1] > sum[0] * 0.7 and sum[1] < sum[0] * 0.95, "a chirp as the mouth opens, bar one in six or so: %.1f to a line, of %.1f" % [sum[1] / 40.0, sum[0] / 40.0])
	ok(say.call({"text": "", "sound": null}, 100.0)[1] == 0, "and none with nothing to say")
	ok(say.call(line, 1300.0)[1] == 0 and Chatter.level(1300.0) <= Chatter.HUSH and Chatter.level(700.0) < Chatter.level(150.0) - 6.0, "quieter further off, then silent")
	var w := AudioStreamWAV.new()
	w.mix_rate = 8000
	w.data = PackedByteArray(range(1600).map(func(_n): return 0))
	ok(say.call({"text": line.text, "sound": w}, 100.0)[1] == 0, "a recording is not talked over, nor chirped after")
	var pitches := []
	for n in hub._folk: pitches.append([Chatter.PITCH[n.id], n.id])
	pitches.sort()
	ok(pitches.map(func(p): return p[1]) == ["wizard", "frog", "sage", "lady", "mouse"] and range(4).all(func(i): return pitches[i + 1][0] > pitches[i][0] * 1.1), "each has a voice of its own, the wizard's lowest and the mouse's highest")
	# What really comes out of the speakers, left and right.
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Ear")
	var ear := AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus, ear)
	c.bus = "Ear"
	for side in [-1.0, 1.0]:
		me.pos = Vector2(-side * 300.0, Folk.ground(0.0) - 30.0)
		frog._process(0.0)
		hub.view._cam.position = Vector2(me.pos.x, 250)
		await process_frame            # the camera moves the picture on a drawn frame, however busy the computer is
		await physics_frame
		ear.clear_buffer()
		var had := c.chirps
		while c.chirps == had:
			c.mouth(false, 100.0)
			c.mouth(true, 100.0)
		await create_timer(0.3).timeout
		var loud := Vector2.ZERO
		for s in ear.get_buffer(ear.get_frames_available()): loud = loud.max(s.abs())
		ok((loud.y - loud.x) * side > 0.001, "heard from the %s: %.3f left, %.3f right" % ["right" if side > 0.0 else "left", loud.x, loud.y])
	c.bus = "Master"
	AudioServer.remove_bus(bus)
	# Killed or rebuilt in the middle of a chirp.
	c.play()
	frog._safe = 0.0
	frog.hurt(999.0, Vector2.RIGHT)
	ok(frog.gone > 0.0 and not c.playing, "the dead do not chirp")
	c.play()
	hub._build()
	ok(not c.playing and c.is_inside_tree(), "and a rebuilt lobby starts quiet")
	for n in hub._folk: n.set_process(true)
