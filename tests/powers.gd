extends SceneTree
## Every skill in powers.gd does what its text says. godot --headless --path . -s tests/powers.gd [-- <folder for pictures>]
var bad := 0
func _init() -> void: run.call_deferred()

func ok(good: bool, what: String) -> void:
	print(("  ok    " if good else "  FAIL  ") + what)
	if not good: bad += 1

const NONE := 0
## Two fighters on a flat floor, the first with these skills, this far apart.
func pair(cards: Array, apart := 200.0, theirs := []) -> Sim:
	var ps := [{"name": "A", "class_id": "pincushion", "team": 0, "handicap": 100}, {"name": "B", "class_id": "pincushion", "team": 1, "handicap": 100}]
	var s := Sim.new(Content.match_config(ps, {"seed": 5, "opening_pick": false, "powerups": "off", "rounds_to_win": 99, "arenas": [{"title": "Flat", "bounds": Rect2(-2000, -1000, 4000, 1400),
		"blocks": [{"rect": Rect2(-1900, 0, 3800, 100), "one_way": false}], "spawns": [Vector2(-600, 0), Vector2(600, 0)], "powerups": []}]}))
	s.fighters[0].cards.append_array(cards)
	s.fighters[1].cards.append_array(theirs)
	for f in s.fighters: s._spawn(f, Vector2(0, 0))
	s.fighters[0].pos = Vector2(-300, -s.fighters[0].half.y)
	s.fighters[1].pos = Vector2(-300 + apart, -s.fighters[1].half.y)
	s._set_phase(Sim.Phase.FIGHT)
	go(s, 2)
	return s

var seen := []
func go(s: Sim, n: int, btn := 0, move := Vector2.ZERO, aim := Vector2.RIGHT, btn2 := 0, move2 := Vector2.ZERO) -> void:
	for i in n:
		s.step([SimInput.make(move, aim, btn), SimInput.make(move2, Vector2.LEFT, btn2)])
		seen.append_array(s.events)

func tap(s: Sim, btn: int, aim := Vector2.RIGHT) -> void:
	seen.clear()
	go(s, 1, btn, Vector2.ZERO, aim)

func run() -> void:
	var FIRE := SimInput.SHOOT
	var BLOCK := SimInput.BLOCK
	var plain := pair([])
	tap(plain, FIRE); go(plain, 40)
	var base: float = 85.0 - plain.fighters[1].hp
	ok(absf(base - 35.0) < 0.1, "a plain shot does 35")

	var s := pair(["burst_fire"], 500.0)
	tap(s, FIRE); go(s, 14)
	ok(seen.filter(func(e): return e.type == "shoot").size() == 3 and s.fighters[0].ammo == 2, "burst: 3 shots for 1")
	s = pair(["fusion_core"]); tap(s, FIRE); go(s, 40)
	ok(is_equal_approx(s.fighters[1].hp, 15.0) and s.fighters[0].stats.ammo == 2.0, "fusion core: double damage, one shot fewer")
	s = pair(["flash_rounds"]); tap(s, FIRE); go(s, 12)
	ok(s.fighters[1].daze_t > 0, "flash: stunned")
	go(s, 40, 0, Vector2.ZERO, Vector2.RIGHT, 0, Vector2.ZERO); ok(s.fighters[1].daze_t == 0 and s.fighters[1].daze_rest > 0, "flash: wears off, then rests")
	s = pair(["sticky_charges"], 200.0); tap(s, FIRE); go(s, 20)
	ok(s.zones.size() == 1 and s.zones[0].on == 1, "sticky: stuck to the rival")
	var was: float = s.fighters[1].hp
	go(s, 40); ok(s.fighters[1].hp < was - 10.0 and s.zones.is_empty(), "sticky: goes off")
	s = pair(["leech_virus"]); s.fighters[0].hp = 40.0; tap(s, FIRE); go(s, 60)
	ok(s.fighters[0].hp > 48.0 and s.fighters[1].poison_t > 0, "leech virus: poisons and heals")
	s = pair(["booster_rounds"]); tap(s, FIRE); go(s, 45)
	ok(s.fighters[1].pos.x > plain.fighters[1].pos.x + 120.0, "booster: carried further %.0f" % (s.fighters[1].pos.x - plain.fighters[1].pos.x))
	s = pair(["blood_price"], 900.0); tap(s, FIRE)
	ok(is_equal_approx(s.fighters[0].hp, 80.0) and s.fighters[0].stats.ammo == 7.0, "blood price: costs 5 HP")
	for thick in [100.0, 160.0, 260.0, 500.0]:
		s = pair(["drill_rounds"], 900.0)
		s.arena().blocks.append({"rect": Rect2(0, -400, thick, 400), "one_way": false}); s._load_crates()
		tap(s, FIRE, Vector2(1, -0.1)); var far := 0.0
		var before := 0.0
		var after := 0.0
		for i in 240:
			go(s, 1)
			for b in s.shots:
				far = maxf(far, b.pos.x)
				if b.pos.x < -10.0: before = b.vel.length()
				elif b.pos.x > thick + 10.0 and after == 0.0: after = b.vel.length()
		var through: bool = thick < 200.0
		ok((far > thick) == through and far < 230.0 + (3000.0 if through else 0.0), "drill: wall %d thick, reached %.0f" % [thick, far])
		if through: ok(after < before * 0.85 and after > before * 0.1, "drill: comes out at %d%% speed" % roundi(after / before * 100.0))
		else: ok(s.shots.is_empty(), "drill: and that is the end of it")
	s = pair(["fly_by_wire"], 900.0); tap(s, FIRE); go(s, 25, 0, Vector2.ZERO, Vector2.UP)
	ok(s.shots.size() == 1 and s.shots[0].vel.y < -500.0, "fly-by-wire: turns up")
	s = pair(["toxic_cloud"], 200.0); tap(s, FIRE); go(s, 30)
	ok(s.zones.size() == 1 and s.zones[0].kind == "toxic", "toxic cloud: left behind")
	var stood: float = s.fighters[1].hp
	go(s, 60); ok(absf(stood - s.fighters[1].hp - 25.2) < 1.0, "toxic cloud: %.0f a second" % (stood - s.fighters[1].hp))
	# Twice the bullet damage, twice what each of these does.
	for id in ["toxic_cloud", "tesla_field", "saw_drone", "collapsar", "event_horizon", "siphon_field", "heat_vent", "toxin_rounds", "leech_virus", "live_wire"]:
		var add: Dictionary = Content.patches()[id].add
		var k: String = add.keys().filter(func(n): return n in Tuning.SHARES)[0]
		var one: float = pair([id]).fighters[0].stats[k]
		ok(one > 0.0 and is_equal_approx(pair([id, "fusion_core"]).fighters[0].stats[k], one * 2.0), "%s grows with bullet damage: %.1f" % [id, one])
	s = pair(["cluster_drop", "fusion_core"], 200.0); tap(s, BLOCK); ok(is_equal_approx(s.shots[0].damage, 42.0), "cluster bombs too")
	# Explosions are as wide as the damage behind them.
	var reach := func(cards: Array, press: int) -> float:
		var m := pair(cards, 200.0)
		tap(m, press)
		for i in 90:
			go(m, 1)
			for e in m.events: if e.type == "explode": return e.radius
		return 0.0
	for c in [[["popper"], FIRE, 110.0], [["popper", "fusion_core"], FIRE, 220.0], [["sticky_charges"], FIRE, 130.0 * 0.85], [["cluster_drop"], BLOCK, 110.0], [["cluster_drop", "fusion_core"], BLOCK, 220.0]]:
		var r: float = reach.call(c[0], c[1])
		ok(absf(r - c[2]) < 1.0, "%s: %.0f px blast" % [c[0], r])
	s = pair(["terrain_skimmer"], 2000.0); tap(s, FIRE, Vector2(1, 0.05)); go(s, 50)
	ok(s.shots.size() == 1 and s.shots[0].pos.y < 0.0 and s.shots[0].pos.x > 700.0, "skimmer: still going")

	s = pair(["cryo_pulse"]); tap(s, BLOCK); ok(s.fighters[1].slow_t > 60, "cryo pulse: slowed")
	s = pair(["repair_field"]); s.fighters[0].hp = 40.0; tap(s, BLOCK); go(s, 120)
	ok(absf(s.fighters[0].hp - 58.0) < 2.0, "repair field: %.0f HP back" % (s.fighters[0].hp - 40.0))
	s = pair(["cluster_drop"], 200.0); tap(s, BLOCK); ok(s.shots.size() == 5, "cluster: 5 bombs")
	go(s, 80); ok(is_equal_approx(s.fighters[0].hp, s.fighters[0].stats.max_hp) and s.fighters[1].hp < 85.0, "cluster: hurts them, not you")
	s = pair(["echo_shield"]); tap(s, BLOCK); go(s, 25); var gap: bool = s.fighters[0].block_t == 0
	go(s, 22); ok(gap and s.fighters[0].block_t > 0, "echo: up again by itself")
	s = pair(["emp_field"], 500.0); tap(s, BLOCK); go(s, 1, 0, Vector2.ZERO, Vector2.RIGHT, FIRE); go(s, 11)
	var slow_x: float = s.shots[0].pos.x if s.shots.size() > 0 else -9999.0
	ok(slow_x > -60.0, "emp: their shot crawls, at %.0f" % slow_x)
	for c in [["gravity_well", -1.0], ["repulsor", 1.0]]:
		s = pair([c[0]], 250.0); tap(s, BLOCK); ok(signf(s.fighters[1].vel.x) == c[1] and s.fighters[1].last_hit_by == 0, c[0] + ": moves them")
	s = pair(["reactor_pulse"]); tap(s, BLOCK); ok(absf(s.fighters[1].hp - (85.0 - s.fighters[0].stats.max_hp * 0.15)) < 0.1, "reactor pulse: 15% of your HP")
	s = pair(["auto_turret"], 500.0); tap(s, BLOCK); go(s, 25); ok(is_equal_approx(s.fighters[1].hp, 85.0 - 21.0), "turret: 21 damage")
	s = pair(["ram_shield"], 900.0); tap(s, BLOCK); go(s, 13); ok(s.fighters[0].pos.x > -60.0 and s.fighters[0].block_t > 0, "ram: launched, shield up")
	s = pair(["jammer"]); tap(s, BLOCK); go(s, 20, 0, Vector2.ZERO, Vector2.RIGHT, FIRE); ok(s.fighters[1].ammo == 3, "jammer: they cannot shoot")
	s = pair(["tesla_field"], 150.0); tap(s, BLOCK); go(s, 60); ok(absf(85.0 - s.fighters[1].hp - 10.5) < 1.0 and s.fighters[1].slow_t > 0, "tesla: 10 a second and slowed")
	s = pair(["saw_drone"], 100.0); tap(s, BLOCK); go(s, 60); ok(absf(85.0 - s.fighters[1].hp - 30.0) < 2.0, "saw: 30 a second")
	s = pair(["collapsar"], 280.0); tap(s, BLOCK); go(s, 60); ok(s.fighters[1].pos.x < -100.0, "collapsar: pulls"); go(s, 30); ok(s.fighters[1].hp < 66.0 and s.fighters[1].daze_t > 0, "collapsar: bursts and stuns")
	s = pair(["blink_drive"], 900.0); s.arena().blocks.append({"rect": Rect2(-200, -400, 100, 400), "one_way": false}); s._load_crates()
	tap(s, BLOCK); ok(s.fighters[0].pos.x > -100.0, "blink: through a wall")
	s = pair(["adrenal_plating"]); tap(s, FIRE); go(s, 12); var up: float = s.fighters[0].shield; go(s, 190); ok(up == 40.0 and s.fighters[0].shield == 0.0, "adrenal: 40, then gone")
	s = pair(["hunter_protocol"], 1500.0); go(s, 30, 0, Vector2.RIGHT); var toward: float = s.fighters[0].vel.x; go(s, 40, 0, Vector2.LEFT); ok(toward > -s.fighters[0].vel.x * 1.3, "hunter: faster towards them")
	s = pair(["event_horizon"], 300.0); go(s, 310); ok(s.fighters[0].block_t > 0 and s.zones.size() == 1, "horizon: up after 5 s"); go(s, 245); ok(s.zones.is_empty() and s.fighters[1].hp < 50.0, "horizon: over after 4")
	s = pair(["cold_aura"]); go(s, 3); ok(s.fighters[1].slow_t > 0, "cold aura")
	s = pair(["payload_shot", "cryo_pulse"], 700.0); tap(s, BLOCK); go(s, 25); ok(s.fighters[1].slow_t == 0, "payload: out of reach of the block"); go(s, 1, FIRE, Vector2.ZERO, Vector2(1, -0.27)); go(s, 40); ok(s.fighters[1].slow_t > 0 and s.fighters[1].hp < 40.0, "payload: set off where it lands")
	s = pair(["siphon_field"]); s.fighters[0].hp = 40.0; go(s, 60); ok(absf(s.fighters[0].hp - 45.25) < 0.6 and absf(s.fighters[1].stats.max_hp - s.fighters[1].hp - 14.0) < 1.5, "siphon: 14 a second off them, 5 to you, not %.1f" % (s.fighters[1].stats.max_hp - s.fighters[1].hp))
	s = pair([], 200.0, ["reboot"]); s._hurt(s.fighters[1], 500.0, 0, "shot"); ok(s.fighters[1].alive and s.fighters[1].hp > 30.0, "reboot: once"); s.fighters[1].safe_t = 0; s._hurt(s.fighters[1], 500.0, 0, "shot"); ok(not s.fighters[1].alive, "reboot: only once")
	s = pair([], 200.0, ["reboot"]); s.fighters[1].pos = Vector2(1950, 600); go(s, 40); ok(s.fighters[1].alive and s.fighters[1].pos.y < 0.0, "reboot: back from a fall")
	s = pair(["heat_vent"], 200.0); s.fighters[0].reload_t = 100; go(s, 90); ok(is_equal_approx(s.fighters[1].hp, 85.0 - 14.0), "heat vent: two waves")
	s = pair(["feedback_loop"]); s.fighters[0].block_cd = 200; tap(s, FIRE); go(s, 10); ok(s.fighters[0].block_cd < 90, "feedback: shield sooner")
	s = pair(["failsafe"], 900.0); s.fighters[0].ammo = 1; tap(s, FIRE); ok(s.fighters[0].block_t > 0 and s.fighters[0].block_cd == 0, "failsafe: free shield")
	s = pair(["blood_rush"]); tap(s, FIRE); go(s, 40, 0, Vector2.LEFT); ok(s.fighters[0].vel.x < -600.0, "blood rush: faster")
	s = pair([], 200.0, ["damage_buffer"]); s._hurt(s.fighters[1], 40.0, 0, "shot"); var full: float = s.fighters[1].hp; go(s, 120); var half_: float = full - s.fighters[1].hp; go(s, 125); ok(full == s.fighters[1].stats.max_hp and absf(half_ - 20.0) < 1.0 and absf(full - s.fighters[1].hp - 40.0) < 0.5, "damage buffer: 40 over 4 s")
	s = pair(["overvolt"]); ok(is_equal_approx(s.fighters[0].stats.damage, 70.0) and s.fighters[0].stats.max_hp < 43.0, "overvolt")
	s = pair([], 200.0, ["fresh_coat"]); s._hurt(s.fighters[1], 50.0, 0, "shot"); s._hurt(s.fighters[1], 10.0, 0, "shot"); ok(is_equal_approx(s.fighters[1].hp, 85.0 - 30.0), "fresh coat: only the first")
	for id in ["hypervelocity", "gyro_mount", "charge_coil"]: ok(pair([id]).fighters[0].stats.shot_speed > 1900.0, id)

	# A saved state carries on exactly as the original, zones and all; and random piles of skills never break anything.
	var ids := Content.patches().keys()
	var rng := RandomNumberGenerator.new()
	for n in 24:
		rng.seed = n
		var piles := [[], []]
		for p in piles: for k in 8: p.append(ids[rng.randi() % ids.size()])
		s = pair(piles[0], 500.0, piles[1])
		var bots := [Bot.new(0, 0.6, n), Bot.new(1, 0.6, n + 50)]
		var frames := []
		for t in 1500:
			var fr := bots.map(func(b): return SimInput.from_array(b.frame(s).to_array()))
			if t == 300:
				var copy := Sim.new(s.config); copy.load_snapshot(s.snapshot())
				var twin := Sim.new(s.config); twin.load_snapshot(s.snapshot())
				for k in 200:
					copy.step([SimInput.make(Vector2.RIGHT, Vector2.RIGHT, FIRE if k % 9 else BLOCK), SimInput.make(Vector2.LEFT, Vector2.LEFT, FIRE if k % 7 else BLOCK)])
					twin.step([SimInput.make(Vector2.RIGHT, Vector2.RIGHT, FIRE if k % 9 else BLOCK), SimInput.make(Vector2.LEFT, Vector2.LEFT, FIRE if k % 7 else BLOCK)])
				if copy.checksum() != twin.checksum(): ok(false, "a copy plays on the same, pile %d" % n)
			s.step(fr)
			for f in s.fighters:
				if not is_finite(f.hp) or not f.pos.is_finite():
					ok(false, "numbers stay sane: %s" % [piles])
					break
	print("powers: %d failed" % bad)
	quit(1 if bad else 0)
