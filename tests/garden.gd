extends SceneTree
## The garden: gate flames answer to players, the Mirror Pool changes character and outfit, and the lobby loops.
## godot --path . -s tests/garden.gd [-- <folder for pictures>]
var bad := 0
func _init() -> void: run.call_deferred()

func ok(b: bool, what: String) -> void:
	print(("  ok    " if b else "  FAIL  ") + what)
	if not b: bad += 1

class Hand extends LocalInput:
	var at := Vector2.ZERO
	var held := 0
	func connected() -> bool: return true
	func frame(_menu := false, _from := Vector2.ZERO, _mouse := Vector2.ZERO) -> SimInput: return SimInput.make(at, Vector2.RIGHT, held)

func shot(name_: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0] + "/" + name_ + ".png")

func press(h: Hand, dir: Vector2, held := 0) -> void:
	h.at = dir
	h.held = held
	for i in 3: await process_frame
	h.at = Vector2.ZERO
	h.held = 0
	for i in 3: await process_frame

func run() -> void:
	Achievements.path_ = "user://test_achievements.json"
	Lobby.prefs_path = "user://test_characters.json"
	if FileAccess.file_exists(Lobby.prefs_path): DirAccess.remove_absolute(Lobby.prefs_path)
	root.size = Vector2i(1600, 900)
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var hub = m.lobby
	var hands := []
	for i in 4:
		var h := Hand.new("mouse")
		hands.append(h)
		hub._devices.append(h)
		hub.join(h)
	hub._build()
	ok(hub.opts.jumps == 2, "double jump is on to begin with")
	hub._change_opt(2, 1)
	ok(hub.opts.jumps == 1, "and can be switched off")
	hub._change_opt(2, 1)
	var f: Array = hub.view.sim.fighters
	var garden: Garden = hub.view._world.get_child(0)
	await create_timer(1.0).timeout
	ok(garden._heat.ffa < 0.03 and garden._heat.teams < 0.03, "both gates start unlit")
	await shot("garden_off")
	# The angel's waterfall: silent from afar, louder as you come, and on the side it is on.
	var falls: AudioStreamPlayer2D = garden._cascade._p
	var stood := range(4).map(func(n): return f[n].pos)
	for n in 4: f[n].pos = Vector2(1500 + n * 60, 550)
	await create_timer(1.5).timeout
	ok(not falls.playing, "no waterfall to be heard from the far side")
	var heard := []
	var sides := []
	for x in [-900.0, -250.0, 250.0, 900.0]:
		var at: float = Garden.nearest(garden._cascade.position.x, hub.view._cam.position.x) + x
		for n in 4: f[n].pos = Vector2(at + n, 400)
		await create_timer(1.5).timeout
		heard.append(falls.volume_db)
		sides.append(signf(falls.get_global_transform_with_canvas().origin.x - root.get_visible_rect().size.x * 0.5))
	ok(falls.playing and heard[1] > heard[0] + 6.0 and heard[2] > heard[3] + 6.0 and heard.max() <= Cascade.LOUD, "it swells as you come near: %s dB" % [heard.map(func(v): return roundi(v))])
	ok(sides == [1.0, 1.0, -1.0, -1.0], "from the side it is on: %s" % [sides])
	# A crowd behind each gate, heard the same way, and never the same crowd.
	for id in ["ffa", "teams"]:
		var gate: Cascade = garden._crowds[id]
		var crowd: AudioStreamPlayer2D = gate._p
		for n in 4: f[n].pos = Vector2(500 + n * 60, 400)
		await create_timer(1.5).timeout
		ok(crowd.stream != null and not crowd.playing, id + ": no crowd to be heard from far away")
		heard.clear()
		sides.clear()
		for x in [-600.0, -200.0, 200.0, 600.0]:
			var at: float = Garden.nearest(gate.position.x, hub.view._cam.position.x) + x
			for n in 4: f[n].pos = Vector2(at + n, 550)
			await create_timer(1.5).timeout
			heard.append(crowd.volume_db)
			sides.append(signf(crowd.get_global_transform_with_canvas().origin.x - root.get_visible_rect().size.x * 0.5))
		ok(crowd.playing and heard[1] > heard[0] + 6.0 and heard[2] > heard[3] + 6.0 and heard.max() <= Garden.CHEER, "%s: the cheers swell as you come near: %s dB" % [id, heard.map(func(v): return roundi(v))])
		ok(sides == [1.0, 1.0, -1.0, -1.0], "%s: from the side they are on: %s" % [id, sides])
	ok(garden._crowds.ffa._p.stream.data != garden._crowds.teams._p.stream.data, "the two gates have crowds of their own")
	# The observatory's motor, the same way.
	var whirr: AudioStreamPlayer2D = garden._whirr._p
	heard = []
	sides = []
	for x in [1500.0, -500.0, -60.0, 60.0, 500.0]:
		var at: float = Garden.nearest(garden._whirr.position.x, hub.view._cam.position.x) + x
		for n in 4: f[n].pos = Vector2(at + n, 550)
		await create_timer(1.5).timeout
		heard.append(whirr.volume_db if whirr.playing else Cascade.HUSH)
		sides.append(signf(whirr.get_global_transform_with_canvas().origin.x - root.get_visible_rect().size.x * 0.5))
	ok(heard[0] == Cascade.HUSH and heard[1] > heard[0] + 6.0 and heard[2] > heard[1] + 6.0 and heard[3] > heard[4] + 6.0 and heard.max() <= -20.0, "the observatory whirrs as you come near: %s dB" % [heard.map(func(v): return roundi(v))])
	ok(sides[1] == 1.0 and sides[4] == -1.0, "from the side it is on: %s" % [sides])
	for n in 4: f[n].pos = stood[n]
	await create_timer(1.0).timeout
	var last := 0.0
	for n in 4:
		f[n].pos = Vector2(2140 + n * 90, 550)
		await create_timer(1.6).timeout
		ok(garden._heat.ffa > last + 0.8, "%d at the gate: %.2f" % [n + 1, garden._heat.ffa])
		last = garden._heat.ffa
		if n in [0, 3]: await shot("garden_ffa%d" % (n + 1))
	for n in 4: f[n].pos = Vector2(3085 + n * 90, 550)
	await create_timer(1.6).timeout
	ok(garden._heat.ffa < 0.1 and garden._heat.teams > 3.5, "the flame follows them to the temple")
	await shot("garden_teams")
	for n in 4: f[n].pos = Vector2(4010 + n * 80, 70)
	await create_timer(1.6).timeout
	ok(f.slice(0, 4).all(func(o): return hub._venue_at(o).get("id", "") == "range"), "the pagoda is the firing range")
	await shot("garden_range")
	# The pool.
	for n in 4: f[n].pos = Vector2(-1040 + n * 145, 420)
	await create_timer(1.8).timeout
	ok(f.slice(0, 4).all(func(o): return hub._venue_at(o).get("id", "") in ["skin", "class"]), "everyone stands on the water")
	await shot("garden_pool")
	var s: Dictionary = hub.slots[0]
	var was: int = s["class"]
	await press(hands[0], Vector2.DOWN)
	ok(s.skin != "" and s["class"] == was, "the left half changes the outfit only: " + s.skin)
	f[0].pos.x = Garden.nearest(-620.0, f[0].pos.x)
	for i in 5: await process_frame
	await press(hands[0], Vector2.DOWN)
	ok(s["class"] == posmod(was + 1, 4), "the right half changes the class")
	await create_timer(1.2).timeout
	await shot("garden_mirror")
	# All the way round, both ways, without a single jump.
	for n in 4: f[n].pos = Vector2(n * 60, 430)
	await create_timer(0.8).timeout
	for way in [Vector2.RIGHT, Vector2.LEFT]:
		var gone := 0.0
		var seen := {}
		var x: float = f[0].pos.x
		var jump := 0.0
		var rise := 0.0
		var y: float = f[0].pos.y
		var air := 0
		for h in hands: h.at = way
		for i in 1000:
			await physics_frame
			var d: float = Garden.nearest(f[0].pos.x, x) - x
			jump = maxf(jump, absf(d))
			gone += d
			x = f[0].pos.x
			rise = maxf(rise, absf(f[0].pos.y - y))
			y = f[0].pos.y
			if not f[0].grounded: air += 1
			seen[hub._venue_at(f[0]).get("id", "")] = true
			if absf(gone) > Garden.LAP * 1.1: break
			if way == Vector2.RIGHT and i % 60 == 0: await shot("lap_%02d" % (i / 60))
		for h in hands: h.at = Vector2.ZERO
		ok(gone * way.x > Garden.LAP and jump < 60.0, "a lap to the %s: %.0f px, longest step %.0f" % ["right" if way.x > 0 else "left", gone, jump])
		ok(rise < 7.0 and air == 0, "the steps are smooth: %.1f px at most in a tick, %d ticks off the ground" % [rise, air])
		ok(["skin", "class", "menu", "ffa", "teams"].all(func(v): return seen.has(v)), "passes every place: %s" % [seen.keys()])
		ok(absf(f[0].pos.x - hub.view._cam.position.x) < 900.0 and absf(hub.view._cam.position.x - Garden.MIDDLE) < Garden.LAP * 0.6, "the camera comes round too")
	# Four players spread evenly are all still on screen, as near each other as the ring allows.
	for n in 4: f[n].pos = Vector2(-1400 + n * 1480, 380)
	await create_timer(2.5).timeout
	var xs: Array = f.slice(0, 4).map(func(o): return o.pos.x)
	ok(xs.max() - xs.min() < 4600.0, "spread out, they span %.0f px" % (xs.max() - xs.min()))
	await shot("garden_spread")
	f[1].pos.x = f[0].pos.x + 5640.0
	f[2].pos.x = f[0].pos.x + 100.0
	f[3].pos.x = f[0].pos.x + 200.0
	for i in 4: await physics_frame
	ok(absf(f[1].pos.x - f[0].pos.x) < 700.0, "someone nearly a lap ahead is really just behind")
	# The pagoda's stones, with one plain jump each, for the slowest character.
	hub.view.sim.config.jumps = 1
	f[0].class_id = "duffel"
	hub.view.sim._recompute(f[0])
	for n in range(1, 4): f[n].pos = Vector2(4060, 430)
	for hop in [[Vector2(3795, 440), 360.0], [Vector2(3810, 315), 245.0], [Vector2(3850, 200), 130.0]]:
		f[0].pos = Vector2(Garden.nearest(hop[0].x, hub.view._cam.position.x), hop[0].y)
		f[0].vel = Vector2.ZERO
		for i in 25: await physics_frame
		hands[0].held = SimInput.JUMP
		hands[0].at = Vector2(0.6, 0) if hop[1] == 130.0 else Vector2.ZERO
		for i in 50: await physics_frame
		hands[0].held = 0
		hands[0].at = Vector2.ZERO
		for i in 25: await physics_frame
		ok(f[0].pos.y + f[0].half.y < hop[1] + 3.0, "a plain jump reaches the stone at %d: feet at %.0f" % [hop[1], f[0].pos.y + f[0].half.y])
	# Free-for-All starts without bots, and alone you have to add one.
	for n in range(1, 4): hub.slots[n] = null
	hub._build()
	await process_frame
	hub.view.sim.fighters[0].pos = Vector2(2300, 550)
	await create_timer(0.8).timeout
	await press(hands[0], Vector2.DOWN)
	ok(s.get("gate", "") == "ffa" and hub.opts.bots == 0, "Free-for-All opens with %d bots" % hub.opts.bots)
	ok(not hub.can_start() and "Needs another player or a bot" in hub._sheet_text.text, "alone, it says what is missing")
	await shot("garden_ffa_panel")
	await press(hands[0], Vector2.RIGHT)
	ok(hub.opts.bots == 1 and hub.can_start(), "one step right adds a bot, and the match can start")
	await press(hands[0], Vector2.LEFT)
	ok(hub.opts.bots == 0, "and one step left takes it away")
	print("garden: %d failed" % bad)
	quit(1 if bad else 0)
