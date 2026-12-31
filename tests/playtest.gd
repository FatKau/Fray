extends SceneTree
## Bots play each map a few times. Reports how long fights last, and how people go out.
## godot --headless --path . -s tests/playtest.gd -- 5 10
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var maps := Content.arena_data()
	for i in range(int(a[0]), mini(int(a[1]), maps.size())):
		var ids := Content.classes().keys()
		var ps := range(4).map(func(n): return {"name": str(n), "class_id": ids[n], "team": n})
		var s := Sim.new(Content.match_config(ps, {"seed": 40 + i, "arena": i, "opening_pick": false, "rounds_to_win": 99, "powerups": "normal"}))
		var bots := range(4).map(func(n): return Bot.new(n, 0.7, i + 1))
		var rounds := 0
		var fight := 0
		var falls := 0
		var hits := {}
		var spread := {}
		while rounds < 6 and s.tick < 30000:
			s.step(bots.map(func(b): return b.frame(s)))
			if s.phase == Sim.Phase.FIGHT:
				fight += 1
				if s.tick % 20 == 0:
					for f in s.fighters:
						if f.alive: spread[Vector2i(f.pos / 200.0)] = true
			for e in s.events:
				if e.type == "fall": falls += 1
				if e.type == "hit": hits[e.get("kind", "?")] = hits.get(e.get("kind", "?"), 0) + 1
				if e.type == "round_end": rounds += 1
		print("%-20s %4.1f s a fight, %d falls in %d, ground covered %d, hits %s" % [maps[i].title, fight / 60.0 / maxi(1, rounds), falls, rounds, spread.size(), hits])
	quit()
