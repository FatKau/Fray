extends SceneTree
## Bot-only class balance, 15 matches from an offset: -s tests/balance.gd -- 0  (also 15, 30, 45 in parallel)
## Bots don't play like people, so read this as a hint only.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var from := int(a[0]) if a.size() else 0
	var wins := {}
	var ids := Content.classes().keys()
	for n in range(from, from + 15):
		var ps := []
		for i in 4: ps.append({"name": "", "class_id": ids[(i + n) % 4], "team": i, "handicap": 100})
		var s := Sim.new(Content.match_config(ps, {"seed": 500 + n, "rounds_to_win": 3}))
		var bots := range(4).map(func(i): return Bot.new(i, 0.6, n))
		while s.phase != Sim.Phase.MATCH_END: s.step(bots.map(func(b): return b.frame(s)))
		var c: String = s.fighters[s.match_winner].class_id
		wins[c] = wins.get(c, 0) + 1
	print("Wins in 15 four-player bot matches: ", wins)
	quit()
