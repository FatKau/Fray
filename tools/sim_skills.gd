extends SceneTree
## Bot rounds that isolate one patch: same class and bot skill all round, and only one side holds it.
## Patches that need rivals are played free-for-all, team ones 2v2, the rest 1v1. Args: seed, seconds, output file.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[0]) * 9973
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var all := Content.patches()
	var classes := Content.classes().keys()
	var ids := all.keys().filter(func(id): return not all[id].get("grave", false))     # retired ones are never offered
	var held := {}             # id -> [rounds held, wins, wins expected by chance]
	var rounds := 0
	var next := int(a[0]) * 7
	while Time.get_ticks_msec() < until:
		var id: String = ids[next % ids.size()]
		next += 1
		var c: Dictionary = all[id]
		var needs: String = c.get("needs", "")
		var n := 2 if needs == "" else 4
		var cls: String = classes[rng.randi() % 4]
		var ps := []
		for i in n: ps.append({"name": "", "class_id": cls, "team": i % 2 if needs == "team" else i, "handicap": 100})
		var s := Sim.new(Content.match_config(ps, {"seed": rng.randi(), "mode": "2v2" if needs == "team" else "ffa", "rounds_to_win": 1, "opening_pick": false}))
		var holder := rng.randi() % n
		# A payoff does nothing alone, so everyone gets what feeds it.
		var base := []
		if c.get("payoff", false):
			for o in all:
				if o != id and c.wants.any(func(t): return t in all[o].get("gives", [])):
					base.append(o)
					break
		for f in s.fighters:
			f.cards.append_array(base)
			if f.team == s.fighters[holder].team: f.cards.append(id)
		var bots := range(n).map(func(i): return Bot.new(i, 0.6, rng.randi() % 10000))
		var ticks := 0
		while s.phase != Sim.Phase.ROUND_END and s.phase != Sim.Phase.MATCH_END and ticks < 5400:
			s.step(bots.map(func(b): return b.frame(s)))
			ticks += 1
		rounds += 1
		if s.round_winner < 0: continue
		var h: Array = held.get(id, [0, 0, 0.0])
		h[0] += 1
		h[1] += int(s.fighters[holder].team == s.round_winner)
		h[2] += 0.25 if needs == "rivals" else 0.5
		held[id] = h
	FileAccess.open(a[2], FileAccess.WRITE).store_string(JSON.stringify({"rounds": rounds, "held": held}))
	quit()
