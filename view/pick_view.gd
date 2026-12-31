class_name PickView extends Control
## One column per player, or in a duel the whole screen for whoever is choosing. Reads the pick state; choosing happens in the simulation.
var cols := []
var _duel := false
var _turn := 0                   # in a duel, whose screen it is
var sources: Array = []          # who plays each fighter, to name their buttons

func _dev(f: SimFighter) -> LocalInput:
	return sources[f.id] as LocalInput if f.id < sources.size() and sources[f.id] is LocalInput else null

func setup(sim: Sim, names: Array, colours: Array) -> void:
	var dim := ColorRect.new()
	dim.color = Color("1d1226d0")
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.offset_top = 110
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	add_child(v)
	var head := _label(Content.word("pick_title", "Pick a patch"), "Heading", v)
	head.name = "Head"
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 30)
	v.add_child(h)
	_duel = sim.duel()
	for f in sim.fighters:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(1800 if _duel else 420, 800)
		col.add_theme_constant_override("separation", 24 if _duel else 10)
		h.add_child(col)
		var title := HBoxContainer.new()
		title.alignment = BoxContainer.ALIGNMENT_CENTER
		title.add_theme_constant_override("separation", 14)
		col.add_child(title)
		title.add_child(_badge(f.class_id, colours[f.id]))
		var name_ := _label(names[f.id], "Heading", title)
		name_.add_theme_color_override("font_color", colours[f.id].lightened(0.3))
		var status := _label("", "Label", col)
		status.custom_minimum_size.y = 70 if sim.is_teams() else 36
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cards := []
		var row: Container = col
		if _duel:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 22)
			row.custom_minimum_size.y = 460
			col.add_child(row)
		for i in Tuning.HAND:
			var c: Node = load(Content.asset("res://content/ui/card.tscn")).instantiate()
			row.add_child(c)
			c.shape(_duel)
			cards.append(c)
		var owned := HFlowContainer.new()
		owned.alignment = FlowContainer.ALIGNMENT_CENTER
		owned.add_theme_constant_override("h_separation", 14)
		col.add_child(owned)
		cols.append({"col": col, "status": status, "cards": cards, "owned": owned, "key": null})

## The class picture: its body in the player's colour with the face on top.
func _badge(class_id: String, c: Color) -> Control:
	var skin: Node = load(Content.asset("res://content/classes/%s/skin.tscn" % class_id)).instantiate()
	var box := Control.new()
	box.custom_minimum_size = Vector2(72, 66)
	for path in ["Body", "Body/Face"]:
		var part := AtlasTexture.new()
		part.atlas = skin.get_node(path).texture
		var size_: Vector2 = part.atlas.get_size()
		part.region = Rect2(size_ * Vector2(0.0625, 0.047), size_ * Vector2(0.875, 0.797))
		var pic := TextureRect.new()
		pic.texture = part
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if path == "Body": pic.self_modulate = c.lightened(0.25)
		box.add_child(pic)
	skin.free()
	return box

func _label(t: String, style: String, on: Node) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = style
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	on.add_child(l)
	return l

func sync(sim: Sim, names: Array) -> void:
	visible = sim.phase == Sim.Phase.PICK
	if not visible: return
	if _duel:
		for f in sim.fighters:
			# When neither is choosing any more, the last hand stays up until the round begins.
			if f.stage in [1, 2]: _turn = f.id
		for f in sim.fighters: cols[f.id].col.visible = f.id == _turn
	for f in sim.fighters:
		var c: Dictionary = cols[f.id]
		var key := [f.stage, f.cursor, f.give, f.hand, f.cards.size()]
		if c.key == key: continue
		c.key = key.duplicate(true)
		for i in c.cards.size():
			var card: PatchCard = c.cards[i]
			card.visible = i < f.hand.size() and (f.stage == 1 or i == f.cursor)
			# Once chosen, the card keeps what it said: redrawn, it would count itself and read "x2".
			if card.visible and f.stage != 3: _show(sim, card, f, i)
		match f.stage:
			1: c.status.text = ("Left / right, %s to choose" if _duel else "Up / down, %s to choose") % Prompts.btn("jump", _dev(f)) + "".join(sim.fighters.filter(func(o): return o.stage == 4).map(func(o): return ".  %s is next" % names[o.id]))
			2: c.status.text = "Who gets it?   ◀ %s ▶\n%s to give, %s to go back" % [names[sim.teammates(f)[f.give].id], Prompts.btn("jump", _dev(f)), Prompts.btn("block", _dev(f))]
			3: c.status.text = "Won the round" if f.hand.is_empty() else "Chosen"
		_show_owned(c.owned, f.cards)

## What this player already has, as logo and name.
func _show_owned(box: Control, cards: Array) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()
	var tally := {}
	for id in cards: tally[id] = tally.get(id, 0) + 1
	for id in tally:
		var chip := HBoxContainer.new()
		var pic := TextureRect.new()
		pic.texture = Content.icon(id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(36, 36)
		pic.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		chip.add_child(pic)
		var count := " x%d" % tally[id] if tally[id] > 1 else ""
		_label(count if tally.size() > (6 if _duel else 2) else Content.patches()[id].name + count, "Small", chip)
		box.add_child(chip)

## While choosing who gets it, the card describes that teammate.
func _show(sim: Sim, card: PatchCard, f: SimFighter, i: int) -> void:
	var who: SimFighter = sim.teammates(f)[f.give] if f.stage == 2 else f
	var with := sim.links(f.hand[i], who).map(func(o): return Content.classes()[o].name if Content.classes().has(o) else Content.patches()[o].name)
	card.show_card(f.hand[i], i == f.cursor, who.cards.count(f.hand[i]), with)
