extends SceneTree
## Adaptive triggers: the effects themselves, then on whatever PS5 controllers are plugged in.
## godot --path . -s tests/triggers.gd            (needs a window to see controllers)
var bad := 0

func _init() -> void: run.call_deferred()

func ok(good: bool, what: String) -> void:
	if not good: bad += 1
	print("  ok    " if good else "  FAIL  ", what)

## What each controller says its right trigger is doing.
func told() -> String:
	var out := []
	OS.execute(ProjectSettings.globalize_path(Triggers.HELPER), ["--list"], out)
	return "".join(out).strip_edges()

func run() -> void:
	ok(Triggers.snap(2, 4, 4) == "2514000300000000000000", "a snap")
	ok(Triggers.shake(3, 1, 28) == "26f803000000000000001c00".substr(0, 18) + "1c00", "a shake")
	for i in 20: await process_frame
	var pads := Input.get_connected_joypads().filter(func(p): return str(Input.get_joy_info(p).get("product_id", "")) in Triggers.SONY)
	var ids := Content.classes().keys()
	var ps := []
	for i in 2: ps.append({"name": "P%d" % i, "class_id": ids[i], "team": i, "handicap": 100})
	var v := MatchView.new()
	var src := []
	for i in 2: src.append(LocalInput.new("pad", pads[i]) if i < pads.size() else Bot.new(i, 0.0, 1))
	v.setup(Content.match_config(ps, {"seed": 4, "arena": 0, "opening_pick": false, "powerups": "off"}), src, Content.COLOURS)
	root.add_child(v)
	while v.sim.phase != Sim.Phase.FIGHT: await process_frame
	var f := v.sim.fighters[0]
	ok(Triggers.feel(f) != Triggers.feel(v.sim.fighters[1]), "different guns feel different")
	ok(Triggers.feel(f).begins_with("25") and Triggers.feel(f, true).begins_with("26"), "snaps, and kicks when it fires")
	ok(Triggers.wall(3, 6) == "21f80300dab62d00000000", "a wall")
	for g in v.sim.fighters: print("%s pulls %s" % [g.class_id, Triggers.feel(g)])
	print("%d PS5 controller(s)" % pads.size())
	if pads.size() > 0:
		await create_timer(0.7).timeout
		var loaded := told()
		print(loaded)
		ok(not "right effect 0" in loaded.split("\n")[0], "loaded: the trigger resists")
		ok(not "left effect 0" in loaded.split("\n")[0], "shield ready: the other one is firm")
		f.block_cd = 600
		f.ammo = 0
		f.reload_t = 600
		await create_timer(0.5).timeout
		ok(told() != loaded, "empty: it changes")
		print(told())
		ok("left effect 0" in told().split("\n")[0], "shield spent: loose")
		f.block_t = 600
		await create_timer(0.4).timeout
		ok(not "left effect 0" in told().split("\n")[0], "shield up: it hums")
	v.queue_free()
	await create_timer(0.7).timeout
	if pads.size() > 0:
		print(told())
		ok(told().count("right effect 0") == told().split("\n").size(), "over: every trigger lets go")
	print("triggers: %d failed" % bad)
	quit(1 if bad else 0)
