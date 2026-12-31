class_name Lobby extends Control
## Join, set up each player and the match. Everything works from any device.
signal start(players: Array, options: Dictionary, sources: Array, colours: Array)
signal practice(crew: Array)           # every seated player, the one who asked first

const MODES := ["ffa", "2v2"]
const POWER := ["off", "normal", "lots"]
const HANDICAPS := ["off", "elo", "score"]
var slots: Array = []          # null or a Dictionary per seat
var opts := {"mode": 0, "rounds": 5, "jumps": 2, "power": 1, "opening": true, "map": -1, "bots": 0, "skill": 1, "handicap": 0, "bo2": false}
var records := {}
var progress := {}            # achievement counts, for which skins are open
var _devices: Array[LocalInput] = [LocalInput.new("mouse"), LocalInput.new("arrows")]
var _prev := {}
var _panels := []
var _opts_label: RichTextLabel
var _foot: Label
var _count := 0.0
var _maps: Array
## Each device's last class and skin, so they are still yours next time.
static var prefs_path := "user://characters.json"
var _sheet: PanelContainer      # the settings menu, shown over the seats
var _sheet_text: RichTextLabel

static func _device_key(d: LocalInput) -> String: return "%s%d" % [d.kind, d.pad]

func remember() -> void:
	var all: Dictionary = Content.json(prefs_path) if FileAccess.file_exists(prefs_path) else {}
	for s in humans(): all[_device_key(s.device)] = {"class": s["class"], "skin": s.skin, "kept": s.get("kept", {}), "name": s.name}
	var file := FileAccess.open(prefs_path, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(all))

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_setup()
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.material = ShaderMaterial.new()
	bg.material.shader = load(Content.asset("res://shaders/backdrop.gdshader"))
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Hdr.veil(Color(0.04, 0.02, 0.14, 0.55))
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	var decor := Decor.new()
	decor.city = true
	add_child(decor)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	add_child(v)
	var title := _label("FRAY" if Content.theme != "" else "Fray", "Title", v)
	var shine := Content.asset("res://shaders/title.gdshader")
	if shine != "res://shaders/title.gdshader":
		title.material = ShaderMaterial.new()
		title.material.shader = load(shine)
	if Content.theme != "": _label(Content.word("subtitle", ""), "Small", v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	for i in 4:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(420, 620)
		h.add_child(p)
		# Each seat glows in its player's colour.
		var box: StyleBoxFlat = p.get_theme_stylebox("panel", "PanelContainer").duplicate() if p.has_theme_stylebox("panel", "PanelContainer") else load(Content.asset("res://content/ui/theme.tres")).get_stylebox("panel", "PanelContainer").duplicate()
		box.border_color = Content.COLOURS[i]
		box.shadow_color = Hdr.wash(Color(Content.COLOURS[i], 0.35))
		box.shadow_size = 16
		p.add_theme_stylebox_override("panel", box)
		var stage := Control.new()
		stage.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(stage)
		var t := RichTextLabel.new()
		t.bbcode_enabled = true
		t.scroll_active = false
		t.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(t)
		_panels.append({"stage": stage, "text": t, "skin": null, "class": ""})
	_opts_label = RichTextLabel.new()
	_opts_label.bbcode_enabled = true
	_opts_label.fit_content = true
	_opts_label.custom_minimum_size = Vector2(1200, 40)
	_opts_label.size_flags_horizontal = SIZE_SHRINK_CENTER
	_opts_label.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_opts_label)
	_foot = _label("", "Heading", v)
	_label("%s: go back or leave your seat     %s: sky garden     %s: quit" % [Prompts.btn("block"), Prompts.btn("menu"), Prompts.btn("back")], "", v)
	_build_sheet()

## Seats, records and devices. Whatever is held down now does not count as a press.
func _setup() -> void:
	records = Records.load_all()
	progress = Achievements.load_stats()
	_list_maps()
	if slots.is_empty(): slots = [null, null, null, null]
	for s in slots:
		if s == null: continue
		s.merge({"ready": false, "edit": null, "in_opts": false}, true)
		# Seats kept from the last match hold their own device objects. Listen to those, not to new copies.
		_devices = _devices.filter(func(d): return d.kind != s.device.kind or d.pad != s.device.pad)
		_devices.append(s.device)
	_scan_pads()
	resume()

func _list_maps() -> void:
	_maps = Content.arena_data().map(func(a): return ("Legacy: " if a.path.begins_with(Content.GRAVEYARD) else "") + a.title + Ratings.tag(a.path))
	if opts.map >= _maps.size(): opts.map = -1

## Starts listening again. Anything already held down does not count as a press.
func resume() -> void:
	for d in _devices: _prev[d] = d.frame(true)
	set_process(true)

## Closes match options for keyboard players. False if none were open.
func close_options() -> bool:
	var open := humans().filter(func(s): return s.in_opts and s.device.kind != "pad")
	for s in open: s.in_opts = false
	return not open.is_empty()

func _label(t: String, style: String, on: Node) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = style
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	on.add_child(l)
	return l

func _scan_pads() -> void:
	for id in Input.get_connected_joypads():
		if not _devices.any(func(d): return d.kind == "pad" and d.pad == id): _devices.append(LocalInput.new("pad", id))

func _process(dt: float) -> void:
	_scan_pads()
	# An unplugged controller gives up its seat, or nobody could start.
	for i in 4:
		if slots[i] != null and not slots[i].device.connected(): slots[i] = null
	for d in _devices:
		if d.connected(): _handle(d)
	_refresh(dt)
	if can_start() and humans().all(func(s): return s.ready):
		_count += dt
		if _count > 1.0:
			set_process(false)
			_launch()
	else: _count = 0.0

func humans() -> Array: return slots.filter(func(s): return s != null)
func teams() -> bool: return MODES[opts.mode] == "2v2"
func total() -> int: return 4 if teams() else mini(4, humans().size() + opts.bots)

func can_start() -> bool:
	if humans().is_empty() or total() < 2: return false
	return not teams() or (humans().filter(func(s): return s.team == 0).size() <= 2 and humans().filter(func(s): return s.team == 1).size() <= 2)

func rows(s: Dictionary) -> Array:
	return ["class", "skin", "name"] + (["team"] if teams() else []) + ["options"] + ([] if Main.use_garden else ["practice"]) + ["ready"]

func join(d: LocalInput) -> Dictionary:
	var i := slots.find(null)
	if i < 0: return {}
	var team := 0 if humans().filter(func(s): return s.team == 0).size() < 2 else 1
	slots[i] = {"device": d, "name": "", "class": i, "team": team, "skin": "", "handicap": 100, "row": 0, "ready": false, "edit": null, "in_opts": false, "opt": 0}
	if FileAccess.file_exists(prefs_path):
		var last: Dictionary = Content.json(prefs_path).get(_device_key(d), {})
		slots[i]["class"] = posmod(int(last.get("class", i)), 4)
		slots[i].skin = last.get("skin", "")
		slots[i]["kept"] = last.get("kept", {})
		# Still the same person as last time, unless someone else is already playing under that name.
		var known: String = last.get("name", "")
		if records.has(known) and not humans().any(func(o): return o.name == known): slots[i].name = known
		if not Achievements.fits(slots[i].skin, _class_of(slots[i])): slots[i].skin = ""
	return slots[i]

func _handle(d: LocalInput) -> void:
	var f := d.frame(true)
	var p: SimInput = _prev.get(d, f)
	_prev[d] = f
	var dx := int(f.mx > 64 and p.mx <= 64) - int(f.mx < -64 and p.mx >= -64)
	var dy := int(f.my > 64 and p.my <= 64) - int(f.my < -64 and p.my >= -64)
	var hit := f.buttons & ~p.buttons
	# Only the jump button confirms, so a stray mouse click does nothing.
	var ok := (hit & SimInput.JUMP) != 0
	var back := (hit & SimInput.BLOCK) != 0
	var found := slots.filter(func(s): return s != null and s.device == d)
	if found.is_empty():
		if ok: join(d)
		return
	var s: Dictionary = found[0]
	# Someone typing a name on a shared keyboard must not steer the other keyboard player.
	if d.kind != "pad" and slots.any(func(o): return o != null and o != s and o.edit != null and o.device.kind != "pad"): return
	if s.edit != null:
		if d.kind == "pad": _edit_pad(s, dx, dy, ok, back)
		return
	if s.in_opts:
		s.opt = posmod(s.opt + dy, 10)
		if dx != 0 or ok: _change_opt(s.opt, dx if dx != 0 else 1)
		if back: s.in_opts = false
		return
	var r := rows(s)
	if back:
		if s.ready: s.ready = false
		else: slots[slots.find(s)] = null
		return
	if s.ready: return
	s.row = posmod(s.row + dy, r.size())
	match r[s.row]:
		"name":
			if dx != 0: _cycle_name(s, dx)
			if ok: s.edit = "A" if d.kind == "pad" else ""
		"class": if dx != 0: change_class(s, posmod(s["class"] + dx, 4))
		"skin":
			if dx != 0:
				var all := [""] + Achievements.outfits(_class_of(s))
				s.skin = all[posmod(all.find(s.skin) + dx, all.size())]
		"team": if dx != 0: s.team = 1 - s.team
		"handicap": s.handicap = clampi(s.handicap + dx * 10, 50, 200)
		"options": if ok: s.in_opts = true
		"practice":
			if ok:
				set_process(false)
				practice.emit(crew(s))
		"ready": if ok: s.ready = true

## Everyone seated, for the firing range, with `first` at the front.
func crew(first: Dictionary) -> Array:
	var who := [first]
	for s in slots:
		if s != null and s != first: who.append(s)
	return who.map(func(s): return {"dev": s.device, "class_id": Content.classes().keys()[s["class"]], "colour": Content.COLOURS[slots.find(s)], "skin": worn(s)})

func _cycle_name(s: Dictionary, dx: int) -> void:
	var free := [""] + records.keys().filter(func(n): return n == s.name or not slots.any(func(o): return o != null and o.name == n))
	s.name = free[posmod(free.find(s.name) + dx, free.size())]
	remember()

func _edit_pad(s: Dictionary, dx: int, dy: int, ok: bool, back: bool) -> void:
	var e: String = s.edit
	if dy != 0 and e != "":
		e = e.left(-1) + char(65 + posmod(e.unicode_at(e.length() - 1) - 65 + dy, 26))
	if dx > 0 and e.length() < 10: e += "A"
	if dx < 0: e = e.left(-1)
	s.edit = e
	if ok: _finish_name(s)
	elif back: s.edit = null

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed: return
	for s in slots:
		if s == null or s.edit == null or s.device.kind == "pad": continue
		if ev.keycode in [KEY_ENTER, KEY_KP_ENTER]: _finish_name(s)
		elif ev.keycode == KEY_ESCAPE: s.edit = null
		elif ev.keycode == KEY_BACKSPACE: s.edit = s.edit.left(-1)
		elif ev.unicode > 32 and s.edit.length() < 10 and not char(ev.unicode) in "[]": s.edit += char(ev.unicode)
		get_viewport().set_input_as_handled()
		return

func _finish_name(s: Dictionary) -> void:
	var n: String = s.edit.strip_edges()
	s.edit = null
	if n == "" or slots.any(func(o): return o != null and o != s and o.name == n): return
	s.name = n
	if not records.has(n):
		records[n] = Records.fresh()
		Records.save_all(records)
	remember()

func _change_opt(i: int, d: int) -> void:
	match i:
		0: opts.mode = 1 - opts.mode
		1: opts.rounds = wrapi(opts.rounds + d, 1, 16)
		2: opts.jumps = 1 if opts.jumps > 1 else 2
		3: opts.power = posmod(opts.power + d, 3)
		4: opts.opening = not opts.opening
		5: opts.map = wrapi(opts.map + d, -1, _maps.size())
		6: opts.bots = posmod(opts.bots + d, 4)
		7: opts.skill = posmod(opts.skill + d, 3)
		8: opts.handicap = posmod(opts.get("handicap", 0) + d, 3)
		10: opts.bo2 = not opts.get("bo2", false)
		9:
			var who := humans().filter(func(o): return o.in_opts)
			for o in who: o.handicap = clampi(o.handicap + d * 10, 50, 200)
	for s in humans(): s.row = mini(s.row, rows(s).size() - 1)

static func _class_of(s: Dictionary) -> String: return Content.classes().keys()[s["class"]]

## Outfits are made for one character, so each keeps the one it last wore.
static func change_class(s: Dictionary, to: int) -> void:
	if not s.has("kept"): s["kept"] = {}
	s.kept[_class_of(s)] = s.skin
	s["class"] = to
	s.skin = s.kept.get(_class_of(s), "")
	if not Achievements.fits(s.skin, _class_of(s)): s.skin = ""

func option_text() -> Array:
	return [["Mode", "2v2 teams" if teams() else "Free-for-all"], ["Rounds to win", str(opts.rounds)], ["Double jump", "On" if opts.jumps > 1 else "Off"],
		["Power-ups", POWER[opts.power].capitalize()], ["Opening pick", "On" if opts.opening else "Off"],
		["Map", "Random" if opts.map < 0 else _maps[opts.map]],
		["Bots", "Fill to 4" if teams() else str(opts.bots)], ["Bot skill", ["Easy", "Fair", "Sharp"][opts.skill]],
		["Skill handicap", "Off in ranked games" if opts.get("handicap", 0) > 0 and is_ranked() else ["Off", "By Elo", "By score"][opts.get("handicap", 0)]]]

func _refresh(dt: float) -> void:
	for i in 4:
		var p: Dictionary = _panels[i]
		var s = slots[i]
		var want: String = "" if s == null else Content.classes().keys()[s["class"]]
		if p["class"] != want:
			p["class"] = want
			if p.skin != null: p.skin.queue_free()
			p.skin = null
			p["extra"] = null
			if want != "":
				p.skin = load(Content.asset("res://content/classes/%s/skin.tscn" % want)).instantiate()
				p.stage.add_child(p.skin)
				p.skin.position = Vector2(192, 130)
				p.skin.scale = Vector2(2.3, 2.3)
				p.skin.set_dye(Content.COLOURS[i])
				# A change of class gleams; the first appearance does not.
				if p.get("shown", false): Shimmer.play(p.stage, Rect2(62, 0, 260, 260))
				p["shown"] = true
		if p.skin != null and s != null and p.get("extra") != s.skin:
			p["extra"] = s.skin
			p.skin.dress(s.skin)
		if s == null:
			p.text.text = "\n\n\n\n\n[center]Press jump to join\n\n[font_size=22][color=#cdbad6]Space, / or %s[/color][/font_size][/center]" % Prompts.btn("jump", null if Prompts.is_pad() else LocalInput.new("pad"))
			continue
		p.skin.animate("win" if s.ready else "idle", Vector2.ZERO, Vector2(0.96, 0.28 if not s.ready else -0.28), dt)
		p.text.text = "\n\n\n\n\n\n\n\n" + _slot_text(s, i)
	var line := [option_text()[0][1], "First to %d" % opts.rounds, "Bots: fill to 4" if teams() else "Bots: %d" % opts.bots, "Map: %s" % option_text()[5][1]]
	_opts_label.text = "[center][color=#cdbad6]%s[/color][/center]" % "   ·   ".join(line)
	_refresh_sheet()
	if humans().is_empty(): _foot.text = "2 to 4 players, bots can fill in"
	elif total() < 2: _foot.text = "Needs another player or a bot"
	elif not can_start(): _foot.text = "Teams can have two players at most"
	elif _count > 0.0: _foot.text = "Starting..."
	else: _foot.text = "Ranked" if is_ranked() else "Unranked: " + why_unranked()

func is_ranked() -> bool: return why_unranked() == ""

func why_unranked() -> String:
	if total() > humans().size(): return "bots are playing"
	if humans().any(func(s): return s.name == ""): return "guests are playing, name everyone to keep records"
	if humans().any(func(s): return s.handicap != 100): return "someone's health and damage is not 100%"
	return ""

func shown_name(s: Dictionary, i: int) -> String:
	return s.name if s.name != "" else "Guest %d" % (i + 1)

## The settings menu: one setting a line, over a dimmed screen.
func _build_sheet() -> void:
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	_sheet = PanelContainer.new()
	_sheet.custom_minimum_size = Vector2(720, 0)
	_sheet.visible = false
	centre.add_child(_sheet)
	_sheet_text = RichTextLabel.new()
	_sheet_text.bbcode_enabled = true
	_sheet_text.fit_content = true
	_sheet_text.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.add_child(_sheet_text)

func _refresh_sheet() -> void:
	var who := humans().filter(func(s): return s.in_opts)
	_sheet.visible = not who.is_empty()
	if who.is_empty(): return
	var rows_ := option_text() + [["Your health and damage", "%d%%" % who[0].handicap]]
	var lines := ["[font_size=40]Settings[/font_size]", ""]
	for i in rows_.size():
		var on: bool = who.any(func(s): return s.opt == i)
		var text := "%s     %s" % [rows_[i][0], "◀ %s ▶" % rows_[i][1] if on else rows_[i][1]]
		lines.append("[bgcolor=#ff4fd833][color=#%s]  %s  [/color][/bgcolor]" % [Content.accent().to_html(false), text] if on else "[color=#e8ddff]%s[/color]" % text)
	lines.append_array(["", "[font_size=20][color=#cdbad6]Up and down to choose, left and right to change, %s to close[/color][/font_size]" % Prompts.btn("block", who[0].device)])
	_sheet_text.text = "[center]%s[/center]" % "\n".join(lines)

func _slot_text(s: Dictionary, i: int) -> String:
	var c: Dictionary = Content.classes().values()[s["class"]]
	var lines := []
	var r := rows(s)
	for k in r.size():
		var t := ""
		match r[k]:
			"name": t = shown_name(s, i) if s.edit == null else s.edit + "_"
			"class": t = "[font_size=40]%s[/font_size]" % c.name
			"skin": t = "No outfit" if s.skin == "" else Achievements.skins()[s.skin].name + ("" if Achievements.unlocked(s.skin, progress) else " (locked)")
			"team": t = "Team " + ["A", "B"][s.team]
			"handicap": t = "Health and damage %d%%" % s.handicap
			"options": t = "Settings"
			"practice": t = "Firing range"
			"ready": t = "READY" if s.ready else "Ready?"
		var on: bool = k == s.row and not s.in_opts
		if on and r[k] in ["name", "class", "skin", "team", "handicap"] and not s.ready and s.edit == null: t = "◀ " + t + " ▶"
		if on: t = "[bgcolor=#ff4fd833]  %s  [/bgcolor]" % t
		lines.append("[color=%s]%s[/color]" % ["#" + Content.accent().to_html(false) if on else "#fff2de", t])
	var note := "%s. %s" % [c.role, Prompts.blurb(c.blurb, s.device)]
	if s.edit != null: note = "Type a name, then Enter" if s.device.kind != "pad" else "Up/down letter, right adds, left removes, %s saves" % Prompts.btn("jump", s.device)
	elif s.in_opts: note = "In the settings menu"
	elif r[s.row] == "name": note = "Jump to add a new name"
	elif r[s.row] == "skin": note = _skin_note(s.skin)
	elif r[s.row] == "practice": note = "Try guns and patches on dummies"
	elif s.name != "":
		var d: Dictionary = records[s.name]
		note = "Elo %s, won %d, lost %d" % [Records.shown(d), d.wins, d.losses]
		for o in humans():
			if o != s and o.name != "":
				var v := Records.versus(records, s.name, o.name)
				note += "\nvs %s: %d-%d" % [o.name, v.w, v.l]
	return "[center]%s\n[font_size=12]\n[/font_size][font_size=20][color=#cdbad6]%s\n%s[/color][/font_size][/center]" % ["\n".join(lines), note, s.device.help()]

## The skin this seat really wears: locked ones are only for looking at.
func worn(s: Dictionary) -> String:
	return s.skin if Achievements.unlocked(s.skin, progress) else ""

func _skin_note(id: String) -> String:
	var all := Achievements.skins()
	if id == "":
		var open := all.keys().filter(func(k): return Achievements.unlocked(k, progress)).size()
		return "%d of %d outfits unlocked, %d for each character" % [open, all.size(), all.size() / Content.classes().size()]
	if Achievements.unlocked(id, progress): return "Unlocked: " + all[id].how
	if all[id].has("hint"): return Achievements.how(id, progress)
	return "%s\n%d of %d so far" % [all[id].how, int(progress.get(all[id].stat, 0)), int(all[id].goal)]

## Who the "By Elo" handicap helps: +1 is 400 Elo or more below the table's average.
## Guests count as new players and bots are rated by their difficulty.
func _favour(players: Array, bot_skill: float) -> void:
	var elo := players.map(func(p):
		if records.has(p.name): return float(records[p.name].elo)
		if p.name.begins_with("Bot "): return 700.0 + bot_skill * 600.0
		return Records.START)
	var mean := 0.0
	for e in elo: mean += e / elo.size()
	for i in players.size(): players[i]["favour"] = clampf((mean - elo[i]) / 400.0, -1.0, 1.0)

func _launch() -> void:
	var players := []
	var sources := []
	var colours := []
	var skill: float = [0.1, 0.35, 0.95][opts.skill]
	for i in 4:
		if slots[i] == null: continue
		var s: Dictionary = slots[i]
		players.append({"name": shown_name(s, i), "class_id": Content.classes().keys()[s["class"]], "team": s.team, "handicap": s.handicap, "skin": worn(s)})
		sources.append(s.device)
		colours.append(Content.COLOURS[i])
	for i in 4:
		if slots[i] != null or players.size() >= total(): continue
		var team := 0 if players.filter(func(p): return p.team == 0).size() < 2 else 1
		players.append({"name": "Bot %d" % (i + 1), "class_id": Content.classes().keys()[randi() % 4], "team": team, "handicap": 100})
		sources.append(Bot.new(sources.size(), skill, randi()))
		colours.append(Content.COLOURS[i])
	_favour(players, skill)
	start.emit(players, {"seed": randi(), "skill_handicap": "off" if is_ranked() else HANDICAPS[opts.get("handicap", 0)], "mode": MODES[opts.mode], "rounds_to_win": opts.rounds, "jumps": opts.jumps,
		"powerups": POWER[opts.power], "opening_pick": opts.opening, "arena": opts.map, "halves": 2 if opts.get("bo2", false) else 1, "ranked": is_ranked()}, sources, colours)
