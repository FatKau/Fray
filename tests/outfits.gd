extends SceneTree
## Every outfit exists, is worn properly, belongs to one character, and works in the menus and a real match.
## godot --path . -s tests/outfits.gd [-- <folder for pictures>]
var bad := 0
func _init() -> void: run.call_deferred()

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
	Achievements.path_ = "user://test_achievements.json"
	Lobby.prefs_path = "user://test_characters.json"
	for p in [Achievements.path_, Lobby.prefs_path]: DirAccess.remove_absolute(p)
	var ids := Content.classes().keys()
	var names := {}
	for c in ids:
		var mine := Achievements.outfits(c)
		ok(mine.size() == 13, "%s has %d outfits" % [c, mine.size()])
		ok(mine.filter(func(k): return Achievements.unlocked(k, {})).size() == 3, c + " starts with three")
		var skin: FighterSkin = load(Content.asset("res://content/classes/%s/skin.tscn" % c)).instantiate()
		root.add_child(skin)
		skin.set_dye(Color.RED)
		var plain := skin.weapon.texture
		for id in mine:
			skin.dress(id)
			names[Achievements.skins()[id].name] = true
			ok(skin.gear.size() > 0, id + " has clothes")
			ok(skin.weapon.texture != plain, id + " has its own weapon")
			for aim in [Vector2.RIGHT, Vector2(0.5, 0.5), Vector2.UP, Vector2.LEFT]:
				for t in 20: skin.animate("run", Vector2(400, 0), aim, 0.016)
				for g in skin.gear: ok(g.texture != null and g.flip_h == skin.body.flip_h, id + " turns with the body")
			skin.taunt()
			skin.animate("idle", Vector2.ZERO, Vector2.RIGHT, 0.016)
			for g in skin.gear: ok(g.material.get_shader_parameter("dye") == Color.RED, id + " knows the player's colour")
		jacket(c, skin)
		skin.dress("")
		ok(skin.gear.is_empty() and skin.weapon.texture == plain, c + " can take it all off")
		skin.queue_free()
	ok(names.size() == 52, "52 different names")
	secret()
	# Changing character keeps each one's own outfit.
	var s := {"class": 0, "skin": Achievements.outfits(ids[0])[1]}
	Lobby.change_class(s, 1)
	ok(s.skin == "", "nothing carried over to another character")
	s.skin = Achievements.outfits(ids[1])[2]
	Lobby.change_class(s, 0)
	ok(s.skin == Achievements.outfits(ids[0])[1], "the first outfit is back")
	Lobby.change_class(s, 1)
	ok(s.skin == Achievements.outfits(ids[1])[2], "and the second")
	# The garden: change outfit and character where you stand. An old saved skin must do no harm.
	FileAccess.open(Lobby.prefs_path, FileAccess.WRITE).store_string('{"mouse0": {"class": 2, "skin": "top_hat"}}')
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var seat: Dictionary = m.lobby.join(LocalInput.new("mouse"))
	ok(seat.skin == "", "a retired skin is dropped")
	for i in 5: await process_frame
	for i in 4:
		m.lobby._use("skin", seat, 0)
		await process_frame
	ok(seat.skin == "", "three open outfits, then none")
	m.lobby._use("skin", seat, 0)
	m.lobby._use("class", seat, 0)
	ok(Achievements.fits(seat.skin, ids[seat["class"]]), "changing character in the garden")
	# Real matches with everyone dressed, three outfits each time round.
	for n in 3:
		var ps := []
		var src := []
		for i in 4:
			ps.append({"name": ["Ada", "Bo", "Cy", "Di"][i], "class_id": ids[i], "team": i, "handicap": 100, "skin": Achievements.outfits(ids[i])[[11, 8, 5][n]]})
			src.append(Bot.new(i, 0.6, n))
		m.start_match(ps, {"seed": 5 + n, "rounds_to_win": 1, "opening_pick": false, "arena": [0, 5, 9][n]}, src, Content.COLOURS)
		var v: MatchView = m.match_view
		v.replays = false
		await create_timer(0.8).timeout
		await shot("dressed_%d" % n)
		while v.sim.phase != Sim.Phase.MATCH_END: v.advance()
		await process_frame
	for p in [Achievements.path_, Lobby.prefs_path]: DirAccess.remove_absolute(p)
	print("outfits: %d failed" % bad)
	quit(1 if bad else 0)

## The same leather jacket for everyone: its art is there, fits the sheet, and glows in the player's colour.
func jacket(c: String, skin: FighterSkin) -> void:
	var its := Achievements.outfits(c).filter(func(k): return Achievements.skins()[k].stat == "scandals")
	ok(its.size() == 1, c + " has one leather jacket")
	skin.dress(its[0])
	ok(skin._gear_views.size() == 1 and skin._gear_views.values()[0].size() == (3 if c == "mitten" else 1), c + "'s jacket is drawn for every view")
	for view in skin._gear_views.values()[0]:
		var art: Image = view[0].get_image()
		ok(view[0].get_size() == Vector2(384, 384) and art.get_used_rect().size.x > 100 and art.get_used_rect().end.x < 384 and art.get_used_rect().position.x > 0, c + "'s jacket fits its sheet")
		ok(view[1] != null, c + "'s jacket has lights")
	ok(skin.gear[0].material.get_shader_parameter("skin_trim").a == 0.0, c + "'s jacket glows in the player's colour")

## Until the jackets are open, nothing says how to get them, and they come last in the lists.
func secret() -> void:
	var all := Achievements.skins()
	ok(Achievements.nearest({}, 99).size() > 5 and all[Achievements.nearest({}, 99)[-1]].has("hint"), "secrets are listed last")
	ok(not Achievements.nearest({}, 3).any(func(k): return all[k].has("hint")), "and not among the next three")
	for k in all:
		if not all[k].has("hint"): continue
		ok(Achievements.how(k, {}) == all[k].hint and Achievements.so_far(k, {}) == "", k + " only hints")
		ok(Achievements.how(k, {"scandals": 1.0}) == all[k].how, k + " says how once open")
	var rest := {}
	for k in all: if not all[k].has("hint"): rest[all[k].stat] = 1e6
	ok(Achievements.nearest(rest, 3).size() == 1, "with all else open, one line for the lot")
	ok(Achievements.nearest(rest.merged({"scandals": 1.0}), 3).is_empty(), "and then none")
