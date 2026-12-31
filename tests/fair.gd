extends SceneTree
## Every map, one against one: both start level and equally far out, and bullets show against the backdrop.
## godot --path . -s tests/fair.gd            (add --headless to check only the starts)
var bad := 0

func _init() -> void: run.call_deferred()

func ok(good: bool, what: String) -> void:
	if not good:
		bad += 1
		print("  FAIL ", what)

func light(c: Color) -> float:
	var l := c.srgb_to_linear()
	return l.r * 0.2126 + l.g * 0.7152 + l.b * 0.0722

func run() -> void:
	var ps := []
	for i in 2: ps.append({"name": "P%d" % i, "class_id": "duffel", "team": i, "handicap": 100})
	# In a duel each picks alone from five, one after the other.
	var t := Sim.new(Content.match_config(ps, {"seed": 3}))
	ok(t.fighters.all(func(f): return f.hand.size() == 5), "five to choose from")
	ok(t.fighters[0].stage == 1 and t.fighters[1].stage == 4, "one at a time")
	var press := SimInput.make(Vector2.ZERO, Vector2.RIGHT, SimInput.JUMP)
	for i in 30: t.step([SimInput.new(), press if i == 25 else SimInput.new()])
	ok(t.fighters[1].cards.is_empty(), "no picking out of turn")
	t.step([press, press])
	t.step([SimInput.new(), SimInput.new()])
	ok(t.fighters[0].cards.size() == 1 and t.fighters[1].stage == 1, "then the other")
	for i in 30: t.step([SimInput.new(), SimInput.new()])
	t.step([press, press])
	t.step([SimInput.new(), SimInput.new()])
	ok(t.fighters[1].cards.size() == 1 and t.phase == Sim.Phase.COUNTDOWN, "and then the fight")
	var maps := Content.arena_data()
	var worst := INF
	for m in maps.size():
		var mid: float = maps[m].bounds.get_center().x
		for seed_ in 40:
			var s := Sim.new(Content.match_config(ps, {"seed": seed_, "arena": m, "opening_pick": false}))
			while s.phase == Sim.Phase.PICK: s.step([SimInput.new(), SimInput.new()])
			var a := s.fighters[0].pos
			var b := s.fighters[1].pos
			ok(absf(a.y - b.y) < 1.0 and absf(a.x + b.x - 2.0 * mid) < 1.0 and absf(a.x - b.x) > 900.0, "%s starts %s %s" % [maps[m].title, a, b])
		if DisplayServer.get_name() == "headless": continue
		var v := MatchView.new()
		v.setup(Content.match_config(ps, {"seed": 1, "arena": m, "opening_pick": false}), [Bot.new(0, 0.5, 1), Bot.new(1, 0.5, 2)], Content.COLOURS)
		root.add_child(v)
		v.running = false
		v._hud.visible = false
		for i in 6: await process_frame
		v._pick.visible = false
		v.set_process(false)
		for c in v._world.get_children(): if c != v._cam and c != v._arena and not c in v._backdrops: c.visible = false
		for c in v._arena.get_children(): c.visible = c is ArenaScenery
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if Hdr.linear(): img.convert(Image.FORMAT_RGBAF)
		var seen := []
		for y in range(0, img.get_height(), 7): for x in range(0, img.get_width(), 7): seen.append(light(img.get_pixel(x, y).linear_to_srgb() if Hdr.linear() else img.get_pixel(x, y)))
		seen.sort()
		# The bright end of the backdrop, leaving out stray sparkles.
		var behind: float = seen[int(seen.size() * 0.99)]
		var low := INF
		for c in Content.COLOURS: low = minf(low, (light(c.lightened(0.35)) + 0.05) / (behind + 0.05))
		worst = minf(worst, low)
		print("%-22s bullet body %.1f, core %.1f times its brightest backdrop" % [maps[m].title, low, 1.05 / (behind + 0.05)])
		ok(low >= 1.8 and 1.05 / (behind + 0.05) >= 4.0, maps[m].title + " hides bullets")
		v.queue_free()
		await process_frame
	# Every character's plain shot is the same shot.
	var plain := {}
	for c in Content.classes():
		var one := Sim.new(Content.match_config([{"name": "A", "class_id": c, "team": 0, "handicap": 100}, {"name": "B", "class_id": "cosy", "team": 1, "handicap": 100}], {"opening_pick": false}))
		var st: Dictionary = one.fighters[0].stats
		plain[[st.damage, st.shot_speed, st.range]] = c
	ok(plain.size() == 1, "same damage, speed and range for all: %s" % [plain.keys()])
	print("%d failed" % bad)
	quit(1 if bad else 0)
