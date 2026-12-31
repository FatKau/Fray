extends SceneTree
## The practice target in the lobby walks its beat on the pagoda, and comes back when knocked off.
## godot --headless --path . -s tests/target.gd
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
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var hub = m.lobby
	var h := Hand.new("mouse")
	hub._devices.append(h)
	hub.join(h)
	hub._build()
	hub.view.sim.fighters[0].pos = Vector2(3000, 430)
	for i in 60: await physics_frame
	var t: SimFighter = hub.view.sim.fighters[hub._target]
	var low := INF
	var high := -INF
	var jump := 0.0
	var air := 0
	var turns := 0
	var way := 0.0
	var x := t.pos.x
	for i in 960:
		await physics_frame
		var off := t.pos.x - Garden.nearest(3400.0, t.pos.x)
		low = minf(low, off)
		high = maxf(high, off)
		jump = maxf(jump, absf(t.pos.x - x))
		if absf(t.pos.x - x) > 0.5 and signf(t.pos.x - x) != way:
			way = signf(t.pos.x - x)
			turns += 1
		x = t.pos.x
		if not t.grounded: air += 1
	ok(low < -150.0 and high > 150.0 and low > -215.0 and high < 215.0, "keeps to the platform: %.0f to %.0f" % [low, high])
	ok(jump < 6.0 and air == 0, "moves smoothly: %.1f px at most in a tick, %d ticks in the air" % [jump, air])
	ok(turns in range(3, 9), "turns at the ends, %d times" % turns)
	t.vel = Vector2(1500, -500)
	t.grounded = false
	for i in 200: await physics_frame
	ok(t.grounded and absf(t.pos.x - Garden.nearest(3400.0, t.pos.x)) < 230.0 and t.pos.y < 130.0, "back on the platform after being knocked off")
	# She is that fighter, to look at and to hear.
	var lady: Folk = hub._folk.filter(func(n): return n.id == "lady")[0]
	await process_frame
	ok(lady.host == t and lady.position.distance_to(t.pos + Vector2(0, t.half.y)) < 8.0 and not lady.skin.visible and "folk/lady" in lady.stand.skin.body.texture.resource_path, "the princess is the target, and no fox")
	hub.view.sim._hurt(t, 30.0, 0, "shot", Vector2.ZERO)
	for i in 4: await physics_frame
	await process_frame
	ok(lady.hp < 99.0 and lady.hp > 0.0, "she takes the damage: %.0f left" % lady.hp)
	hub.view.sim._hurt(t, 500.0, 0, "shot", Vector2.ZERO)
	for i in 4: await physics_frame
	await process_frame
	ok(not t.alive and lady.gone > 0.0 and not lady.visible, "she can be killed")
	var end := Time.get_ticks_msec() + 9000
	while not lady.visible and Time.get_ticks_msec() < end: await process_frame
	ok(lady.visible and t.alive, "and comes back")
	hub._build()
	await process_frame
	ok(lady.host == hub.view.sim.fighters[hub._target] and lady.often.size() == 1, "still her after a rebuild")
	print("target: %d failed" % fails)
	quit(1 if fails else 0)
