extends SceneTree
## The rating card and the action replay, in real matches. Needs a window: godot --path . -s tests/replay.gd [-- <folder for pictures>]
var bad := 0

## Plays like a bot, and taps block for a chosen number of stars once a round is over.
class Voter extends LocalInput:
	var bot: Bot
	var view: MatchView
	var want := 0
	func frame(_menu := false, _origin := Vector2.ZERO, _mouse := Vector2.ZERO) -> SimInput:
		var i := SimInput.from_array(bot.frame(view.sim).to_array())
		if view.replaying: return SimInput.new()
		if view.sim.phase == Sim.Phase.ROUND_END:
			var t := view.sim.phase_t - 40
			i.buttons = SimInput.BLOCK if t >= 0 and t / 10 < want and t % 10 < 5 else 0
		return i

func _init() -> void: run.call_deferred()

## Only a level with votes has a score to show.
func before_shot(view: MatchView) -> bool: return Ratings.votes(view.sim.arena().path) > 0

func ok(b: bool, what: String) -> void:
	if not b:
		bad += 1
		printerr("FAIL: " + what)

func shot(name_: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0] + "/" + name_ + ".png")

func run() -> void:
	Ratings.path_ = "user://test_ratings.json"
	Records.path_ = "user://test_ui.json"
	Achievements.path_ = "user://test_achievements.json"
	DirAccess.remove_absolute(Ratings.path_)
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	for seed_ in [4, 9, 16]:
		var ids := Content.classes().keys()
		var ps := []
		var src := []
		for i in 3:
			ps.append({"name": ["Ada", "Bo", "Cy"][i], "class_id": ids[(i + seed_) % 4], "team": i, "handicap": 100})
			var v := Voter.new(["mouse", "arrows", "pad"][i])
			v.bot = Bot.new(i, 0.7, seed_)
			v.want = [4, 3 if seed_ != 16 else 0, 0][i]
			src.append(v if i < 2 else v.bot)
		m.start_match(ps, {"seed": seed_, "rounds_to_win": 1, "powerups": "lots", "arena": 4 + seed_ % 7, "opening_pick": false}, src, Content.COLOURS)
		var view: MatchView = m.match_view
		for i in 2: src[i].view = view
		if before_shot(view):
			await create_timer(0.3).timeout
			await shot("score_%d" % seed_)
		var level: String = view.sim.arena().path
		var before := Ratings.votes(level)
		var rounds := 0
		var card := false
		var wait := 0
		while view.sim.phase != Sim.Phase.MATCH_END and view.sim.tick < 60 * 600:
			view.advance()
			if view.sim.phase == Sim.Phase.ROUND_END: wait = view.sim.phase_t
			if view.sim.phase == Sim.Phase.ROUND_END and view.sim.phase_t == 1: rounds += 1
			if view.sim.phase == Sim.Phase.ROUND_END and view.sim.phase_t == 90 and not card:
				card = true
				await create_timer(0.3).timeout
				ok(view._rate.visible, "rating card shows")
				await shot("rate_%d" % seed_)
		ok(Ratings.votes(level) == before + rounds * (2 if src[1].want > 0 else 1), "a vote each, %d in %d rounds" % [Ratings.votes(level) - before, rounds])
		ok(seed_ == 16 or is_equal_approx(Ratings.score(level), 3.5), "average of 4 and 3 is 3.5, got %f" % Ratings.score(level))
		# Bo does not vote in the last match, so that one waits the whole time.
		ok(wait >= RateView.TIME - 2 if src[1].want == 0 else wait < 230, "voting lasted %d ticks" % wait)
		var real := view.sim
		while not view.replaying: await process_frame
		var truth := real.checksum()
		var slow := false
		var pics := 0
		var t0 := Time.get_ticks_msec()
		var same := false
		while view.replaying:
			await process_frame
			var fell := view._tape._at - view._tape.ko
			if Engine.time_scale < 0.5: slow = true
			if fell == 1 and view.sim != real: same = not view.sim.fighters[view._tape.loser].alive and view.sim.phase == Sim.Phase.ROUND_END and view.sim.round_winner == real.round_winner
			if pics == 0 and fell > -14 or pics == 1 and fell > 8:
				await shot("replay_%d_%d" % [seed_, pics])
				pics += 1
			ok(Time.get_ticks_msec() - t0 < 20000, "replay ends by itself")
			if Time.get_ticks_msec() - t0 >= 20000: break
		print("seed %d: %d rounds, %s, replay %.1f s, '%s'" % [seed_, rounds, level.get_file(), (Time.get_ticks_msec() - t0) / 1000.0, view._tape.loser])
		ok(slow, "slow motion at the blow")
		ok(same, "the replay ends the round the same way")
		ok(Engine.time_scale == 1.0, "normal speed again")
		ok(view.sim == real and real.checksum() == truth, "the finished match is untouched")
		ok(m._ui.get_children().any(func(n): return n is Results), "results follow")
		await process_frame
	# Skipping, and leaving nothing slowed down.
	m.start_match([{"name": "A", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "B", "class_id": "cosy", "team": 1, "handicap": 100}],
		{"seed": 2, "rounds_to_win": 1, "opening_pick": false, "arena": 0}, [LocalInput.new("mouse"), Bot.new(1, 0.9, 3)], Content.COLOURS)
	var v2: MatchView = m.match_view
	while v2.sim.phase != Sim.Phase.MATCH_END: v2.advance()
	while not v2.replaying: await process_frame
	await create_timer(0.3).timeout
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	for i in 3: await process_frame
	ok(not v2.replaying and Engine.time_scale == 1.0, "Esc skips")
	ok(m._ui.get_children().any(func(n): return n is Results), "results after a skip")
	DirAccess.remove_absolute(Ratings.path_)
	print("replay: %d failed" % bad)
	quit(1 if bad else 0)
