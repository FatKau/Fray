extends SceneTree
## A weak bot against a strong one, with the draft leant by different amounts. Args: seed, seconds, output file.
const GAINS := [0.0, 0.5, 1.0, 2.0, 3.5, 6.0]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var classes := Content.classes().keys()
	var out := {}              # gain -> [matches, weak match wins, rounds, weak round wins]
	var n := 0
	while Time.get_ticks_msec() < until:
		var gain: float = GAINS[n % GAINS.size()]
		var seed_ := int(a[0]) * 1000 + n / GAINS.size()
		n += 1
		var weak := seed_ % 2
		var cls: String = classes[seed_ % 4]
		var ps := []
		for i in 2: ps.append({"name": "", "class_id": cls, "team": i, "handicap": 100, "favour": 1.0 if i == weak else -1.0})
		var s := Sim.new(Content.match_config(ps, {"seed": seed_, "rounds_to_win": 5, "skill_handicap": "elo", "gain": gain}))
		var bots := range(2).map(func(i): return Bot.new(i, 0.25 if i == weak else 0.95, seed_))
		var ticks := 0
		while s.phase != Sim.Phase.MATCH_END and ticks < 60 * 600:
			s.step(bots.map(func(b): return b.frame(s)))
			ticks += 1
		if s.phase != Sim.Phase.MATCH_END: continue
		var t: Array = out.get(str(gain), [0, 0, 0, 0])
		t[0] += 1
		t[1] += int(s.match_winner == weak)
		t[2] += s.fighters[0].wins + s.fighters[1].wins
		t[3] += s.fighters[weak].wins
		out[str(gain)] = t
		# Save as we go, so a time limit loses nothing.
		FileAccess.open(a[2], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
