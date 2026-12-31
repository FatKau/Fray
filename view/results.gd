class_name Results extends Control
signal closed
var _age := 0.0
var _held := true
var sources: Array

func setup(sim: Sim, names: Array, colours: Array, sources_: Array, ranked: bool, opened := []) -> void:
	sources = sources_
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var teams := sim.is_teams()
	var table := sim.standings()
	var change := {}
	var d := {}
	if ranked:
		d = Records.load_all()
		change = Records.apply(d, table.map(func(r): return {"name": names[r.id], "team": r.team, "place": r.place}), teams)
		Records.save_all(d)
	table.sort_custom(func(a, b): return a.place < b.place)
	var dim := ColorRect.new()
	dim.color = Hdr.veil(Color("1d1226d8"))
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var champs := table.filter(func(r): return r.team == sim.match_winner).map(func(r): return names[r.id])
	var s := "[center][font_size=84]%s %s![/font_size]\n\n" % [" + ".join(champs), "win" if champs.size() > 1 else "wins"]
	for r in table:
		s += "[font_size=36][color=#%s]%d.  %s[/color]   rounds won: %d, %s: %d" % [colours[r.id].lightened(0.3).to_html(false), r.place, names[r.id], r.wins, Content.word("kills", "bursts"), r.kills]
		if ranked:
			s += "   Elo %s (%+d)" % [Records.shown(d[names[r.id]]), roundi(change[names[r.id]])]
			var vs := []
			for o in table:
				if o.team == r.team: continue
				var v := Records.versus(d, names[r.id], names[o.id])
				vs.append("%s %d-%d" % [names[o.id], v.w, v.l])
			s += "\n[font_size=22][color=#cdbad6]All time vs " + ", ".join(vs) + "[/color][/font_size]"
		s += "[/font_size]\n"
	if not ranked: s += "\n[color=#cdbad6]Unranked match: ratings stay as they are[/color]"
	if opened.size() > 0: s += "\n\n[color=#ff9be8]New outfits: %s[/color]" % ", ".join(opened.map(func(id): return Achievements.skins()[id].name))
	var stats := Achievements.load_stats()
	var soon := Achievements.nearest(stats, 3)
	if not soon.is_empty():
		s += "\n[font_size=24][color=#7df9ff]Next outfits:  %s[/color][/font_size]" % "     ".join(soon.map(func(o):
			return "%s, %s (%d/%d)" % [Achievements.skins()[o[0]].name, Achievements.skins()[o[0]].how.to_lower(), int(o[1]), int(o[2])]))
	t.text = s + "\n\n[color=#cdbad6]%s to go back to the lobby[/color][/center]" % Prompts.btn("jump")
	add_child(t)

func _process(dt: float) -> void:
	_age += dt
	var down := sources.any(func(x): return x is LocalInput and x.frame(true).buttons & SimInput.JUMP)
	if _age > 1.0 and down and not _held:
		set_process(false)
		closed.emit()
	_held = down
