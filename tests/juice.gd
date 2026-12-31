extends SceneTree
## Ghost blocks, the new effects, shakes and sounds. godot --headless --path . -s tests/juice.gd
var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func room(ghosts: Array, crates: Array, block := []) -> Dictionary:
	return {"title": "", "bounds": Rect2(-1500, -1000, 3000, 1600), "blocks": [{"rect": Rect2(-1400, 200, 2800, 100), "one_way": false}] + block,
		"ghosts": ghosts, "crates": crates, "spawns": [Vector2(-600, 200), Vector2(600, 200)], "powerups": []}

func start(a: Dictionary) -> Sim:
	var ps := [{"name": "", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "", "class_id": "duffel", "team": 1, "handicap": 100}]
	var s := Sim.new(Content.match_config(ps, {"opening_pick": false, "powerups": "off", "arenas": [a]}))
	s._set_phase(Sim.Phase.FIGHT)
	return s

func go() -> void:
	Lobby.prefs_path = "user://test_characters.json"
	Achievements.path_ = "user://test_achievements.json"
	var idle := SimInput.make(Vector2.ZERO, Vector2.RIGHT, 0)
	var ghost := {"rect": Rect2(-100, 0, 200, 30), "one_way": false}
	var s := start(room([ghost], [{"rect": Rect2(-35, -200, 70, 70), "hung": false}]))
	ok(s.fighters[0].stats.ammo == 3.0, "three bullets to start with")
	for i in 90: s.step([idle, idle])
	ok(is_equal_approx(s.crates[0].rect().end.y, 0.0), "a loose block rests on a ghost block")
	s.fighters[0].pos = Vector2(-300, 20)
	s.fighters[0].vel = Vector2(600, -300)
	var free := true
	for i in 30:
		s.fighters[0].pos.y = 60.0
		s.fighters[0].vel.y = 0.0
		s.step([SimInput.make(Vector2.RIGHT, Vector2.RIGHT, 0), idle])
	ok(s.fighters[0].pos.x > -100.0, "a player walks straight through it, x %.0f" % s.fighters[0].pos.x)
	s = start(room([{"rect": Rect2(-100, 100, 200, 100), "one_way": false}], []))
	s.fighters[0].pos = Vector2(-300, 164)
	s.fighters[1].pos = Vector2(300, 164)
	s.step([SimInput.make(Vector2.ZERO, Vector2(1, -0.12), SimInput.SHOOT), idle])
	for i in 40: s.step([idle, idle])
	ok(s.fighters[1].hp < s.fighters[1].stats.max_hp, "and so does a bullet")
	var maps := (Content.arena_data() + Content.graveyard()).filter(func(d): return not d.ghosts.is_empty() and d.path.begins_with("res://"))
	ok(maps.size() == 5, "%d maps have them" % maps.size())
	for m in maps:
		s = start(m)
		var low: Array = s.crates.map(func(c): return c.pos)
		for i in 240: s.step([idle, idle])
		var held: int = range(s.crates.size()).filter(func(i): return s._ghosts().any(func(g): return absf(s.crates[i].rect().end.y - g.rect.position.y) < 1.0)).size()
		var want: int = {"Box Fort": 3, "Layer Cake": 2, "Wrecking Yard": 1, "Drop Yard": 2}.get(m.title, 0)
		ok(held == want, "%s: %d blocks held up" % [m.title, held])
		if m.title == "Drawbridge":
			for c in s.crates: if c.hung: s._unhang(c)
			for i in 120: s.step([idle, idle])
			held = s.crates.filter(func(c): return absf(c.rect().end.y - 610.0) < 1.0).size()
			ok(held == 4, "Drawbridge: %d of 4 dropped bridges caught" % held)
	# Shakes: tiny for everyday things, and a hit goes by its damage.
	var hit := func(d: float) -> float: return FxHub.jolt({"type": "hit", "damage": d})
	ok(hit.call(70.0) > hit.call(35.0) and hit.call(35.0) > hit.call(10.0), "a harder hit shakes more")
	ok(FxHub.jolt({"type": "shoot"}) < 2.0 and FxHub.jolt({"type": "shot_wall", "damage": 35.0}) < 2.0 and FxHub.jolt({"type": "bump"}) < 2.0 and hit.call(35.0) < 4.0, "all of them small")
	# On screen.
	var v := MatchView.new()
	var ps := [{"name": "a", "class_id": "cosy", "team": 0, "handicap": 100}, {"name": "b", "class_id": "duffel", "team": 1, "handicap": 100}]
	var srcs := [Dummy.new(0), Dummy.new(1)]
	v.setup(Content.match_config(ps, {"opening_pick": false, "powerups": "off"}), srcs, Content.COLOURS)
	root.add_child(v)
	await process_frame
	v.running = false
	var fx: FxHub = v._fx
	for c in ["cosy", "duffel", "mitten", "pincushion"]: ok(fx._sound("jump_" + c) != null, c + " has a jump sound")
	whoosh()
	rumble()
	for n in ["gun", "gun_hit", "shield_ready", "obliterate"]: ok(fx._sound(n) != null, n + " is there")
	var heard := func(name_: String) -> Array: return fx._voices.filter(func(p): return p.stream != null and p.stream.resource_path.get_file() == name_ + ".wav")
	v.sim._set_phase(Sim.Phase.FIGHT)
	v._on_event({"type": "shoot", "id": 0, "class": "cosy", "pos": Vector2(-900, 50), "dir": Vector2.RIGHT, "power": 35.0})
	ok(heard.call("gun").size() == 1 and heard.call("shot_cosy").size() == 1 and heard.call("gun")[0].global_position.x == -900.0, "a shot: the gun and the character's own, both from the left")
	v._on_event({"type": "shot_wall", "by": 0, "face": Vector2.LEFT, "damage": 35.0, "pos": Vector2(500, 50)})
	ok(heard.call("gun_hit").size() == 1 and heard.call("gun_hit")[0].global_position.x == 500.0, "the bullet lands on the right, and is heard there")
	ok(v._hits.size() == 1 and fx.get_children().any(func(n): return n is Splash), "and lights the ground and sprays")
	v._on_event({"type": "air_jump", "id": 1, "pos": Vector2(0, 0)})
	ok(heard.call("jump_duffel").size() == 1, "David's leap sounds like David")
	v._on_event({"type": "land", "id": 1, "speed": 1200.0, "pos": Vector2(0, 0)})
	ok(fx.get_children().filter(func(n): return n is Splash).size() == 2, "landing splatters")
	v.sim.fighters[0].block_cd = 1
	v._notice()
	v.sim.fighters[0].block_cd = 0
	v._notice()
	v._notice()
	ok(heard.call("shield_ready").size() == 1, "the shield says when it is back, once")
	v._on_event({"type": "burst", "id": 1, "by": 0, "pos": Vector2(100, 0), "dir": Vector2.RIGHT})
	var bits: Array = fx.get_children().filter(func(n): return n is Burst)
	ok(heard.call("obliterate").size() == 1 and not bits.is_empty() and bits[0].get_child_count() > 40, "death: %d pixels and its own sound" % (bits[0].get_child_count() if not bits.is_empty() else 0))
	for i in 150: await process_frame
	print("juice: %d failed" % fails)
	quit(1 if fails else 0)

## A bullet's rush of air goes along with it, and only a few are heard at once.
func rumble() -> void:
	ok(LocalInput.buzz_for("shot", 35.0) > 0.0 and LocalInput.buzz_for("crush", 125.0) <= 0.4, "a hit buzzes the controller, gently")
	ok(["zone", "burn", "poison", "decay", "fray", "drown"].all(func(k): return LocalInput.buzz_for(k, 50.0) == 0.0) and LocalInput.buzz_for("crush", 7.0) == 0.0, "but nothing that goes on and on does")

func whoosh() -> void:
	var ps := range(2).map(func(i): return {"name": str(i), "class_id": "duffel", "team": i})
	var s := Sim.new(Content.match_config(ps, {"arena": 0, "opening_pick": false, "seed": 5}))
	var w := Whoosh.new()
	root.add_child(w)
	if w._free.is_empty(): w._ready()
	for i in 10:
		var o := SimShot.new()
		o.id = 100 + i
		o.pos = s.fighters[1].pos - Vector2(900, 0)
		o.vel = Vector2(1900, 0)
		s.shots.append(o)
	w.follow(s, [1], 1.0)
	ok(w._on.size() == Whoosh.VOICES, "a few whooshes at a time")
	var p: AudioStreamPlayer2D = w._on.values()[0]
	var far := p.volume_db
	var high := p.pitch_scale
	for o in s.shots: o.pos.x += 850.0
	w.follow(s, [1], 1.0)
	ok(p.position == s.shots[0].pos and p.volume_db > far + 10.0 and p.pitch_scale > high, "it follows the bullet, louder up close")
	for o in s.shots: o.pos.x += 100.0
	high = p.pitch_scale
	w.follow(s, [1], 1.0)
	ok(p.pitch_scale < high, "and drops in pitch once past")
	s.shots.clear()
	w.follow(s, [1], 1.0)
	ok(w._on.is_empty(), "then stops")
	w.free()
