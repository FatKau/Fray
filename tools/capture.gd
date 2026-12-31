extends SceneTree
## Screenshots for checking the look: godot --path . -s tools/capture.gd -- <what> <folder>
## what: lobby, bench, ffa, teams or results
func _init() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var what := a[0]
	var out := a[1] + "/" + what
	if what == "bench":
		var b = load("res://tools/art_bench.tscn").instantiate()
		root.add_child(b)
		await wait(0.3)
		b.wear = 0.5
		await wait(0.3)
		await shot(out)
		b.state = "block"; b.wear = 0.8; b.play("burst"); b.play("chain")
		await wait(0.12)
		await shot(out + "2")
		quit()
		return
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await wait(0.2)
	if what == "lobby":
		m.lobby.join(LocalInput.new("mouse"))
		m.lobby.join(LocalInput.new("arrows")).ready = true
		m.lobby.opts.mode = 1
		m.lobby.slots[0].in_opts = true
		await wait(0.4)
		await shot(out)
		quit()
		return
	var teams := what == "teams"
	var ids := Content.classes().keys()
	var ps := []
	var src := []
	for i in 4:
		ps.append({"name": ["Ada", "Bo", "Cy", "Di"][i], "class_id": ids[i], "team": i / 2, "handicap": 100})
		src.append(Bot.new(i, 0.6, 5))
	m.start_match(ps, {"seed": 11 if teams else 4, "mode": "2v2" if teams else "ffa", "rounds_to_win": 1 if what == "results" else 3, "powerups": "lots"}, src, Content.COLOURS)
	await wait(0.4)
	await shot(out + "_pick")
	var v: MatchView = m.match_view
	v.replays = false
	var n := 0
	while v.sim.phase != Sim.Phase.MATCH_END and n < 3:
		for i in 30: v.advance()
		await process_frame
		if v.sim.phase == Sim.Phase.FIGHT and v.sim.phase_t > 90 * (1 + n % 2) and what != "results":
			await wait(0.25)
			await shot(out + "_%d" % n)
			n += 1
			while v.sim.phase == Sim.Phase.FIGHT and n % 2 == 0: v.advance()
	await wait(1.2)
	await shot(out + "_end")
	quit()

func wait(s: float) -> void: await create_timer(s).timeout

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path + ".png")
