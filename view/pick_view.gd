class_name PickView extends Control
## One column per player. Reads the pick state; choosing happens in the simulation.
var cols := []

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
	for f in sim.fighters:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(420, 800)
		col.add_theme_constant_override("separation", 12)
		h.add_child(col)
		var name_ := _label(names[f.id], "Heading", col)
		name_.add_theme_color_override("font_color", colours[f.id].lightened(0.3))
		var status := _label("", "Label", col)
		status.custom_minimum_size.y = 70
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cards := []
		for i in Tuning.HAND:
			var c: Node = load(Content.asset("res://content/ui/card.tscn")).instantiate()
			col.add_child(c)
			cards.append(c)
		var owned := HFlowContainer.new()
		owned.alignment = FlowContainer.ALIGNMENT_CENTER
		owned.add_theme_constant_override("h_separation", 14)
		col.add_child(owned)
		cols.append({"status": status, "cards": cards, "owned": owned, "key": null})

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
	for f in sim.fighters:
		var c: Dictionary = cols[f.id]
		var key := [f.stage, f.cursor, f.give, f.hand, f.cards.size()]
		if c.key == key: continue
		c.key = key.duplicate(true)
		for i in c.cards.size():
			var card: PatchCard = c.cards[i]
			card.visible = i < f.hand.size() and (f.stage == 1 or i == f.cursor)
			if card.visible: _show(sim, card, f, i)
		match f.stage:
			1: c.status.text = "Up / down, jump to choose"
			2: c.status.text = "Who gets it?   ◀ %s ▶\nJump to give, block to go back" % names[sim.teammates(f)[f.give].id]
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
		_label(count if tally.size() > 6 else Content.patches()[id].name + count, "Small", chip)
		box.add_child(chip)

## While choosing who gets it, the card describes that teammate.
func _show(sim: Sim, card: PatchCard, f: SimFighter, i: int) -> void:
	var who: SimFighter = sim.teammates(f)[f.give] if f.stage == 2 else f
	var with := sim.links(f.hand[i], who).map(func(o): return Content.classes()[o].name if Content.classes().has(o) else Content.patches()[o].name)
	card.show_card(f.hand[i], i == f.cursor, who.cards.count(f.hand[i]), with)
