class_name MatchView extends Node2D
## Collects one input frame per player per tick, steps the simulation, and shows the result.
## Online play would replace the sources array and feed in snapshots; nothing else here changes.
signal finished(sim: Sim)
signal stepped(events: Array)

var sim: Sim
var sources: Array = []        # LocalInput or Bot, one per fighter
var names: Array = []
var colours: Array = []
var running := true
var _prev := {}
var _fighters: Array[FighterView] = []
var _shots := {}
var _pickups := {}
var _arena: Arena
var _arena_round := -1
var _backdrops := []
# Skylines take turns. The bag outlives a match, so a new one does not start on the same city.
const CITIES := ["", "city_london", "city_paris", "city_shanghai", "city_new_york", "city_tokyo"]   # "" = Hong Kong, the arena's own
# How far matches turn their backdrops down, so bullets stand out: everything a little, bright skies a lot.
const SHADE := 0.78
const CAP := 0.27
const STRIDE := 105.0           # px walked between footsteps
var _walked := {}
var _glides := {}               # fighter id -> the looping player for one that slides rather than steps
static var _bag: Array = []

static func _next_city() -> String:
	if _bag.is_empty():
		_bag = CITIES.duplicate()
		_bag.shuffle()
	return _bag.pop_back()

var unframed: Array = []        # fighters the camera need not keep in view
var frozen := {}               # source index -> true while a menu has that player's controls
var _crates := {}
var _city := ""
var _city_for := -1            # the map it was drawn for
var _faders: Array = []
var _parts: Array = []         # rolls, pendulums and cannons, which the simulation moves
var _shot_iron := Node2D.new()  # cannonballs
var _ground_was := 0
var _shark := SharkView.new()
var _trails := Trails.new()
var _sky: ShaderMaterial
var _decor: Decor
var _cam := Camera2D.new()
var _fx := FxHub.new()
var _whoosh := Whoosh.new()
var _world := Node2D.new()
var _hud := Hud.new()
var _pick := PickView.new()
var _done := false
var achievements: Achievements
var tally: Tally               # what each named player does, for their profile
var hub := false
var _shot_mat := ShaderMaterial.new()
var _ground: ShaderMaterial    # shared by every block of the map, so rings run on from one to the next
var _graves := {}              # fighter id -> [where they burst, seconds the camera still stays for it]
var _hits := []                # bullets that struck the ground lately: [place, seconds since, strength]
var _cooling := {}             # fighter id -> the shield was still recharging last tick
var _pressed := {}             # fighter id -> the wall they were against last tick
var _groaned := {}             # fighter id -> when it last cried out, in ms
var _taunting := {}            # fighter id -> held the taunt button last tick
var _rate := RateView.new()
var _tape: ReplayTape
var replays := true            # show the winning blow again before the results
var replaying := false
var _real: Sim                 # the finished match, while its last moments play again
var _skip_held := true
var _replay_t := 0.0           # presses left over from the fight don't skip it

func setup(cfg: Dictionary, sources_: Array, colours_: Array) -> void:
	sources = sources_
	colours = colours_
	names = cfg.players.map(func(p): return p.name)
	sim = Sim.new(cfg)
	_shot_mat.shader = load("res://shaders/shot_rim.gdshader")
	if not cfg.get("sandbox", false):
		achievements = Achievements.new(range(sources.size()).filter(func(i): return sources[i] is LocalInput))
		_tape = ReplayTape.new()

func _ready() -> void:
	var back := CanvasLayer.new()
	back.layer = -10
	add_child(back)
	var sky := ColorRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.material = ShaderMaterial.new()
	sky.material.shader = load(Content.asset("res://shaders/backdrop.gdshader"))
	back.add_child(sky)
	var decor := Decor.new()
	decor.quiet = hub
	if hub:
		# A veil over the sky only, under the skyline and scenery.
		var dim := ColorRect.new()
		dim.color = Hdr.veil(Color(0.04, 0.02, 0.14, 0.45))
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(dim)
	decor.city = hub
	back.add_child(decor)
	_sky = sky.material
	_decor = decor
	if hub:
		sky.material.set_shader_parameter("dream", 1.0)
		_hud.visible = false
	else:
		sky.material.set_shader_parameter("shade", SHADE)
		sky.material.set_shader_parameter("cap", CAP)
		decor.modulate = Color(SHADE, SHADE, SHADE)
	add_child(_world)
	_trails.z_index = 1
	_world.add_child(_trails)
	for f in sim.fighters:
		var v := FighterView.new()
		_world.add_child(v)
		v.setup(f.class_id, colours[f.id], Hud.tagged(sim, f, names), sim.config.players[f.id].get("skin", ""))
		v.visible = false
		_fighters.append(v)
	var zones := ZoneView.new()
	zones.sim = sim
	zones.fighters = _fighters
	zones.z_index = 3
	_world.add_child(zones)
	var breeze := Breeze.new()
	breeze.sim = sim
	breeze.z_index = 4
	_world.add_child(breeze)
	if not hub and not sim.config.get("sandbox", false):
		var edge := EdgeView.new()
		edge.sim = sim
		edge.colours = colours
		_world.add_child(edge)
	_shark.sim = sim
	_shark.z_index = 2
	_world.add_child(_shark)
	_shot_iron.z_index = 3
	_shot_iron.draw.connect(_draw_balls)
	_world.add_child(_shot_iron)
	_world.add_child(_fx)
	_world.add_child(_whoosh)
	_fx.z_index = 5
	_world.add_child(_cam)
	_fx.cam = _cam
	_cam.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	for c in [_hud, _pick, _rate]:
		c.theme = load(Content.asset("res://content/ui/theme.tres"))
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.add_child(c)
	_hud.sim = sim
	_hud.names = names
	_hud.colours = colours
	_rate.sim = sim
	_rate.names = names
	_rate.colours = colours
	_rate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Only real levels are rated: not the garden, the range, or a map being tried out from the editor.
	if _tape != null and sim.config.arenas.all(func(a): return a.path.begins_with("res://")):
		for i in sources.size(): if sources[i] is LocalInput: _rate.devices[i] = sources[i]
	if not _rate.devices.is_empty(): sim.config.round_end = RateView.TIME
	_pick.sources = sources
	_pick.setup(sim, names, colours)
	_sync_arena()

func _physics_process(_dt: float) -> void:
	if replaying: _replay_step()
	elif running: advance()

## Draws one fighter afresh, after its class or skin changed.
func remake(i: int) -> void:
	_fighters[i].queue_free()
	var f := sim.fighters[i]
	var v := FighterView.new()
	_world.add_child(v)
	v.setup(f.class_id, colours[i], Hud.tagged(sim, f, names), sim.config.players[i].get("skin", ""))
	v.position = f.pos
	_fighters[i] = v
	Shimmer.on_fighter(v, f.stats.size)

## Moves one fighter sideways without it showing as movement.
func carry(i: int, dx: float) -> void:
	if dx == 0.0: return
	sim.fighters[i].pos.x += dx
	if _prev.has(-1 - i): _prev[-1 - i].x += dx

## Moves everything sideways at once, camera and all, so that nothing on screen changes.
func slide(dx: float) -> void:
	for i in sim.fighters.size(): carry(i, dx)
	for s in sim.shots:
		s.pos.x += dx
		if _prev.has(s.id): _prev[s.id].x += dx
	for z in sim.zones: z.pos.x += dx
	_cam.position.x += dx
	_cam.reset_smoothing()
	for n in _fx.get_children(): if n is Node2D: n.position.x += dx
	_trails.clear()

func _remember() -> void:
	_prev.clear()
	_ground_was = sim.ground_t
	_prev["shark"] = sim.shark.get("pos")
	for f in sim.fighters: _prev[-1 - f.id] = f.pos
	for s in sim.shots: _prev[s.id] = s.pos
	for c in sim.crates: _prev["c%d" % c.id] = [c.pos, c.half]

func advance() -> void:
	_remember()
	var frames := []
	var to_screen := get_viewport().get_canvas_transform()
	var mouse := get_viewport().get_mouse_position()
	for i in sources.size():
		var s = sources[i]
		if frozen.has(i): frames.append(SimInput.make(Vector2.ZERO, sim.fighters[i].aim, 0))
		elif s is Bot: frames.append(s.frame(sim))
		else: frames.append(s.frame(sim.phase == Sim.Phase.PICK, to_screen * sim.fighters[i].pos, mouse))
	if _rate.done(): frames[0].buttons |= SimInput.DONE
	if _tape != null: _tape.before(sim, frames)
	sim.step(frames)
	if _tape != null: _tape.after(sim)
	if _rate.step(frames): _fx.play({"type": "pick_move", "pos": sim.fighters[0].pos})
	_show_step(frames)
	if tally != null: tally.step(sim, sim.events)
	if achievements != null:
		# One feat can open an outfit for several characters.
		var opened := {}
		for id in achievements.step(sim, sim.events):
			var s: Dictionary = Achievements.skins()[id]
			opened[s.how] = opened.get(s.how, []) + ["%s (%s)" % [s.name, Content.classes()[s["class"]].name]]
		for how in opened: _hud.toast("%s! New outfit: %s" % [how, ", ".join(opened[how])])
	stepped.emit(sim.events)

func _show_step(frames: Array) -> void:
	_taunts(frames)
	_sync_arena()
	_trails.record(sim, colours)
	_footsteps()
	_notice()
	for e in sim.events: _on_event(e)

# --- Action replay -----------------------------------------------------------

func _start_replay() -> void:
	if not replays or _tape == null or not _tape.ready():
		finished.emit(sim)
		return
	_real = sim
	_swap(_tape.rewind(sim.config))
	replaying = true
	_hud.replay = "%s feeds %s to the shark" % [names[_tape.winner], names[_tape.loser]] if _tape.eaten and _tape.winner >= 0 else "%s is eaten by the shark" % names[_tape.loser] if _tape.eaten \
		else "%s takes out %s" % [names[_tape.winner], names[_tape.loser]] if _tape.winner >= 0 else "%s goes down" % names[_tape.loser]
	_camera(10.0)                 # a straight cut, no drifting over

## Everything on screen follows another copy of the game.
func _swap(to: Sim) -> void:
	sim = to
	_hud.sim = to
	for n in _world.get_children(): if n is Breeze or n is ZoneView or n is SharkView: n.sim = to
	for nodes in [_shots, _pickups, _crates]:
		for n in nodes.values(): n.queue_free()
		nodes.clear()
	_trails.clear()
	_whoosh.hush()
	_prev.clear()
	_walked.clear()
	_taunting.clear()

func _replay_step() -> void:
	if _tape.over():
		skip_replay()
		return
	# Slows the whole scene, sparks and all, and the ticks are smoothed in between.
	Engine.time_scale = _tape.speed()
	_remember()
	var frames := _tape.next()
	sim.step(frames)
	_show_step(frames)

func skip_replay() -> void:
	if not replaying: return
	replaying = false
	Engine.time_scale = 1.0
	_hud.replay = ""
	_swap(_real)
	finished.emit(sim)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Triggers.stop()

## A smug face and a laugh on a fresh press. In the practice range a controller's button opens the menu instead.
func _taunts(frames: Array) -> void:
	var ranged: bool = sim.config.get("sandbox", false) and not hub
	for f in sim.fighters:
		var b: int = frames[f.id].buttons
		var on := b & SimInput.TAUNT != 0 and not (ranged and b & SimInput.PAD != 0)
		if on and not _taunting.get(f.id, false) and f.alive and sim.phase != Sim.Phase.PICK and _fighters[f.id].skin.taunt():
			_fx.play({"type": "taunt", "class": f.class_id, "pos": f.pos})
		_taunting[f.id] = on

## Things the simulation has no event for: a shield that is ready again, and running or flying into a wall.
func _notice() -> void:
	for f in sim.fighters:
		var cooling := f.block_cd > 0
		if _cooling.get(f.id, false) and not cooling and f.alive and sim.phase == Sim.Phase.FIGHT:
			_fx.play({"type": "shield_ready", "pos": f.pos})
		_cooling[f.id] = cooling and f.alive
		var was: float = _pressed.get(f.id, 0.0)
		# How fast it was going sideways a tick ago; nothing now, and a wall there, means it ran into it.
		if f.alive and f.wall != 0 and absf(was) > 380.0 and absf(f.vel.x) < 40.0 and signf(was) == f.wall:
			_fx.play({"type": "bump", "pos": f.pos + Vector2(f.half.x * f.wall, 0)})
		_pressed[f.id] = f.vel.x

func _strike_ground(at: Vector2, power: float) -> void:
	if _ground == null: return
	_hits.push_front([at, 0.0, clampf(sqrt(power), 0.45, 1.6)])
	if _hits.size() > 10: _hits.pop_back()

func _light_ground(dt: float) -> void:
	if _ground == null: return
	for h in _hits: h[1] += dt
	_hits = _hits.filter(func(h): return h[1] < 0.7)
	var out := PackedVector4Array()
	for i in 10: out.append(Vector4(_hits[i][0].x, _hits[i][0].y, _hits[i][1], _hits[i][2]) if i < _hits.size() else Vector4.ZERO)
	_ground.set_shader_parameter("hits", out)

## Footsteps go by ground covered, so faster legs patter faster.
func _footsteps() -> void:
	for f in sim.fighters:
		var moved: float = absf(f.pos.x - _prev.get(-1 - f.id, f.pos).x)
		if f.class_id == "mitten":
			_glide(f, moved)
			continue
		if _glides.has(f.id): _glides[f.id].volume_db = -80.0
		# Standing still (or in the air) leaves the next step ready, so setting off is heard at once.
		if not f.alive or not f.grounded or moved < 1.0 or moved > 60.0:
			_walked[f.id] = STRIDE * 0.7
			continue
		_walked[f.id] = _walked.get(f.id, 0.0) + moved
		if _walked[f.id] >= STRIDE:
			_walked[f.id] -= STRIDE
			_fx.play({"type": "step", "class": f.class_id, "pos": f.pos})

## One steady swish that swells with speed and dies away on stopping.
func _glide(f: SimFighter, moved: float) -> void:
	if not _glides.has(f.id):
		var s: AudioStreamWAV = Content.find("res://content/sfx/glide_mitten", [".wav"])
		if s == null: return
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 100000.0
		p.attenuation = 0.0
		p.panning_strength = FxHub.PAN
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_glides[f.id] = p
	_glides[f.id].global_position = f.pos
	var going := f.alive and f.grounded and sim.phase != Sim.Phase.PICK and moved < 60.0
	var want: float = clampf(moved / 10.0, 0.0, 1.0) if going else 0.0
	var now := db_to_linear(_glides[f.id].volume_db + 14.0)
	_glides[f.id].volume_db = linear_to_db(maxf(0.0001, lerpf(now, want, 0.15))) - 14.0

func _on_event(e: Dictionary) -> void:
	var c: Color = colours[e.id] if e.has("id") else colours[e.by] if e.get("by", -1) >= 0 else Color.WHITE
	if e.type in ["jump", "air_jump", "wall_jump"]: e["class"] = sim.fighters[e.id].class_id
	if e.type in ["shot_wall", "bounce"] and e.has("face"): _strike_ground(e.pos - e.face * 6.0, FxHub.weight(e))
	_fx.play(e, c)
	if not e.has("id"):
		if e.type == "match_end" and not _done:
			_done = true
			get_tree().create_timer(0.4).timeout.connect(_start_replay)
		return
	var v := _fighters[e.id]
	match e.type:
		"damage":
			var who: Variant = sources[e.id] if e.id < sources.size() else null
			if not replaying and who is LocalInput: who.buzz(LocalInput.buzz_for(e.kind, e.amount))
		"spring":
			v.skin.squash(-0.6)
			for n in _arena.find_children("*", "ArenaSpring", true, false):
				if n.position.distance_to(e.pos) < 60.0: n.bounce()
		"teleport", "save", "reboot": v.skin.squash(-0.7)
		"shoot":
			v.skin.kick()
			if not replaying: Triggers.kick(sources[e.id] if e.id < sources.size() else null)
		"jump", "air_jump", "wall_jump": v.skin.squash(-0.45)
		"land": v.skin.squash(clampf(e.speed / 2200.0, 0.15, 0.6))
		"reflect":
			if not replaying: Triggers.bump(sources[e.id] if e.id < sources.size() else null)
		"hit":
			v.skin.squash(0.3)
			# One groan at a time, however many pellets land.
			var now := Time.get_ticks_msec()
			if now - _groaned.get(e.id, -1000) > 280:
				_groaned[e.id] = now
				_fx.play({"type": "hurt", "class": sim.fighters[e.id].class_id, "pos": e.pos})
		"burst":
			v.position = e.pos
			_graves[e.id] = [e.pos, 1.0]
			v.skin.set_flash(0.0)
			v.skin.set_wear(0.35)
			Burst.spawn(_fx, v.skin.body, e.dir)
			for g in v.skin.gear: Burst.spawn(_fx, g, e.dir, 9)
			# The shock of it: two rings a beat apart, and one through the ground below.
			Puff.ring(_fx, e.pos, Style.CYAN, 190.0)
			Puff.ring(_fx, e.pos, Style.PINK, 120.0)
			_strike_ground(e.pos + Vector2(0, 40), 2.5)

## The look for one map (themes/<theme>/moods.json). Anything it leaves out stays at the default.
func _mood(id: String) -> Dictionary:
	var path := "res://themes/%s/moods.json" % Content.theme
	if hub or not FileAccess.file_exists(path): return {}
	var mood: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).get(id, {})
	var sky: Array = mood.get("sky", [])
	var values := {"sun_size": null, "clouds": null, "smog": null, "rain": null, "stars": null, "moon": null,
		"sun_top": null, "sun_low": null, "sea_near": null, "sea_far": null, "cloud_colour": null, "dream": null, "smog_colour": null}
	for key in values:
		var v: Variant = mood.get(key)
		_sky.set_shader_parameter(key, Color(v) if v is String else v)
	_sky.set_shader_parameter("glint_colour", Color(mood.glint) if mood.has("glint") else null)
	for i in 4: _sky.set_shader_parameter("sky%d" % (i + 1), Color(sky[i]) if sky.size() == 4 else null)
	_sky.set_shader_parameter("cap", mood.get("cap", CAP))
	_arena.modulate = _tint(mood.get("blocks", [1, 1, 1]))
	_decor.visible = mood.get("decor", true)
	return mood

## The backdrop shaders' darkening, for plain colours.
static func tame(c: Color) -> Color:
	c = c.clamp() * Color(SHADE, SHADE, SHADE)
	var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	if l <= CAP: return c
	var k := (CAP + (l - CAP) * 0.3) / l
	var dusk := Color.WHITE.lerp(Color(0.86, 0.86, 1.3), smoothstep(CAP, CAP + 0.3, l))
	return Color(c.r * k * dusk.r, c.g * k * dusk.g, c.b * k * dusk.b)

func _tint(c: Array) -> Color:
	return Color(c[0], c[1], c[2], c[3] if c.size() > 3 else 1.0)

func _sync_arena() -> void:
	if sim.arena_idx < 0 or _arena_round == sim.round_no: return
	_arena_round = sim.round_no
	_trails.clear()
	if _arena != null: _arena.queue_free()
	for b in _backdrops: b.queue_free()
	_backdrops.clear()
	_prev.clear()
	_arena = load(sim.arena().path).instantiate()
	_world.add_child(_arena)
	_faders = _arena.find_children("*", "Node2D", true, false).filter(func(n): return n is ArenaBlock and not n.ghost)
	_hits.clear()
	if Content.theme == "neon" and not hub:
		if _ground == null:
			_ground = ShaderMaterial.new()
			_ground.shader = load("res://shaders/terrain.gdshader")
		for n in _arena.find_children("*", "Node2D", true, false): if n is ArenaBlock and n.look == "rock": n.material = _ground
	_parts = _arena.find_children("*", "Node2D", true, false).filter(func(n): return n is ArenaRound or n is ArenaPendulum or n is ArenaCannon or n is ArenaRazor or n is ArenaBubble or n is ArenaSlope or n is ArenaGift)
	_world.move_child(_arena, 0)
	var mood := _mood(sim.arena().path.get_file().get_basename())
	# The same map again keeps the city behind it.
	if _city_for != sim.arena_idx:
		_city_for = sim.arena_idx
		_city = "" if hub or Content.theme != "neon" else _next_city()
	var city := _city
	for i in _arena.backdrop.size():
		if i == 0 and not mood.get("city", true): continue
		var s := Sprite2D.new()
		s.texture = Content.skinned(_arena.backdrop[i])
		if i == 0 and city != "": s.texture = load("res://themes/neon/arenas/%s.png" % city)
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, s.texture.get_width() * 5, s.texture.get_height())
		s.scale = Vector2(2.2, 2.2)
		s.z_index = -5
		var look: Array = mood.get("far" if i == 0 else "near", [1, 1, 1])
		s.material = ShaderMaterial.new()
		s.material.shader = load("res://shaders/haze.gdshader")
		s.material.set_shader_parameter("tint", _tint(look.slice(0, 3)))
		if not hub:
			s.material.set_shader_parameter("shade", SHADE)
			s.material.set_shader_parameter("cap", CAP)
		if look.size() > 3:
			# A faded layer is hazed, not see-through: the boats pass behind it.
			s.material.set_shader_parameter("haze", Color(mood.sky[2]))
			s.material.set_shader_parameter("amount", 1.0 - look[3])
		s.set_meta("layer", i)
		_world.add_child(s)
		# Carry the bottom colour on down, for tall views.
		var fill := ColorRect.new()
		var edge := s.texture.get_height() - 40
		fill.color = s.texture.get_image().get_pixel(s.texture.get_width() / 2, edge)
		fill.color = fill.color * _tint(look.slice(0, 3))
		if look.size() > 3: fill.color = fill.color.lerp(Color(mood.sky[2]), 1.0 - look[3])
		if not hub: fill.color = tame(fill.color)
		fill.size = Vector2(s.region_rect.size.x, 1200)
		fill.position = Vector2(-fill.size.x * 0.5, s.texture.get_height() * 0.5 - 40)
		s.add_child(fill)
		_backdrops.append(s)
	_cam.position = _arena.bounds.get_center()
	_cam.zoom = Vector2.ONE * 0.62

func _process(dt: float) -> void:
	if replaying:
		var down := sources.any(func(s): return s is LocalInput and s.frame(true).buttons & SimInput.JUMP)
		_replay_t += dt
		if down and not _skip_held and _replay_t > 0.8: skip_replay()
		_skip_held = down
	Triggers.follow(sim, sources, frozen, not running or replaying)
	if not running:
		for p in _glides.values(): p.volume_db = -80.0
		_whoosh.hush()
	else: _whoosh.follow(sim, range(sources.size()).filter(func(i): return sources[i] is LocalInput), dt)
	var k := Engine.get_physics_interpolation_fraction() if running else 1.0
	for f in sim.fighters:
		var v := _fighters[f.id]
		var from: Vector2 = _prev.get(-1 - f.id, f.pos)
		# Don't slide across the map when teleporting.
		v.position = f.pos if from.distance_to(f.pos) > 200.0 else from.lerp(f.pos, k)
		v.sea = sim.arena_idx >= 0 and sim.arena().get("underwater", false)
		v.sync(f, dt if running else 0.0, sim.phase == Sim.Phase.ROUND_END and f.team == sim.round_winner)
		if sim.round_no == 0: v.visible = false
	_sync_sprites(sim.shots, _shots, _new_shot)
	_sync_sprites(sim.crates, _crates, _new_crate)
	for i in mini(_faders.size(), sim.fades.size()):
		var n: ArenaBlock = _faders[i]
		if not n.fades: continue
		var t: int = sim.fades[i]
		var heat := clampf(t / float(Tuning.FADE_WARN), 0.0, 1.0)
		if heat != n.fade:
			n.fade = heat
			n.queue_redraw()
		# About to go: it flickers. Then nothing is left.
		n.modulate.a = 0.0 if t > Tuning.FADE_WARN else 0.45 if t > Tuning.FADE_WARN * 2 / 3 and t / 4 % 2 == 0 else 1.0
	_move_ground(k)
	for c in sim.crates:
		var n: CrateView = _crates[c.id]
		n.crate = c
		var was: Array = _prev.get("c%d" % c.id, [c.pos, c.half])
		# Lying down moves its centre without moving the block, so there is nothing to slide between.
		var from: Vector2 = was[0] if was[1] == c.half and was[0].distance_to(c.pos) < 200.0 else c.pos
		n.position = from.lerp(c.pos, k)
		n.queue_redraw()
	for s in sim.shots:
		var n: Sprite2D = _shots[s.id]
		var from: Vector2 = _prev.get(s.id, s.pos)
		n.position = s.pos if from.distance_to(s.pos) > 200.0 else from.lerp(s.pos, k)
		# A harder hit is a bigger bullet, in step with its damage (the hitbox is unchanged).
		n.scale = Vector2.ONE * s.radius * 3.8 * clampf(s.damage / Tuning.BASE.damage, 0.6, 3.0) / n.texture.get_width()
		n.modulate = colours[s.owner].lightened(0.35)
		var t: float = sim.tick + s.id * 7.0
		match sim.fighters[s.owner].class_id:
			"pincushion": n.rotation = t * 0.45                       # spins
			"duffel": n.rotation = t * 0.12 * (1.0 if s.vel.x >= 0.0 else -1.0)    # tumbles the way it flies
			"mitten": n.scale *= Vector2(1.0 + sin(t * 0.25) * 0.08, 1.0 - sin(t * 0.25) * 0.08)    # wobbles
	_sync_sprites(sim.pickups, _pickups, _new_pickup)
	for p in sim.pickups:
		var n: PickupView = _pickups[p.id]
		n.pickup = p
		n.position = p.pos + Vector2(0, sin(Time.get_ticks_msec() / 300.0) * 6.0)
		n.modulate.a = 0.4 if p.life < 180 and p.life % 20 < 10 else 1.0
	_pick.sync(sim, names)
	_light_ground(dt)
	_shark.follow(_prev.get("shark"), k, dt if running else 0.0)
	_camera(dt)

func _draw_balls() -> void:
	for b in sim.balls:
		_shot_iron.draw_circle(b[0], 25.0, Hdr.beam(Style.GOLD, 0.8))
		_shot_iron.draw_circle(b[0], 20.0, Style.INK)
		_shot_iron.draw_circle(b[0] + Vector2(-6, -7), 5.0, Style.LIGHT)

## Puts the map's moving parts where the simulation has them.
func _move_ground(k: float) -> void:
	if sim.arena_idx < 0: return
	_shot_iron.queue_redraw()
	var a := sim.arena()
	var t := lerpf(mini(_ground_was, sim.ground_t), sim.ground_t, k)
	for i in mini(_faders.size(), sim.cuts.size()):
		if not a.blocks[i].has("move"): continue
		var n: ArenaMover = _faders[i]
		n.position = Ground.block_at(a.blocks[i], t, sim.cuts[i]).position
		n.cut = sim.cuts[i] > 0
		n.hold = clampf(1.0 - sim.worn[i] / Tuning.ROPE_HP, 0.0, 1.0)
		n.anchor = a.blocks[i].rect.position - Vector2(0, n.rope) - n.position
		var stir := Ground.stirring(a.blocks[i].move, t)
		if n.motion == ArenaMover.Motion.SWING or stir or stir != n.stir: n.queue_redraw()
		n.stir = stir
		n.z_index = 1 if stir else 0      # it warns from in front of the hedge it hides in
	var rolls: Array = a.get("rounds", []).filter(func(r): return not r.has("slope"))
	var slopes: Array = a.get("rounds", []).filter(func(r): return r.has("slope"))
	var seen := {}
	for n in _parts:
		if n is ArenaSlope:
			var s: int = seen.get("slope", 0)
			seen["slope"] = s + 1
			n.position = Ground.round_at(slopes[s], t).pos - n.reach * 0.5
			continue
		if n is ArenaGift:
			var g: int = seen.get("gift", 0)
			seen["gift"] = g + 1
			n.visible = not sim.gifts.is_empty()
			if not n.visible: continue
			n.position = sim.gift_at(g, t)
			n.wait = sim.gifts[g] / (60.0 * n.every)
			continue
		if n is ArenaRazor:
			n.turn = n.turns * TAU * t * Ground.DT
			n.queue_redraw()
			continue
		if n is ArenaBubble:
			var spot: int = seen.get("air", 0)
			seen["air"] = spot + 1
			n.air = 0.0
			for b in sim.bubbles:
				if b[0] != spot or b[1] <= 0: continue
				n.air = 1.0 - pow(1.0 - minf(1.0, (b[2] + k) / 24.0), 3.0)
				n.leaving = b[1] < Tuning.BUBBLE_WARN
			n.z_index = 2
			n.queue_redraw()
			continue
		var kind: String = "round" if n is ArenaRound else "ball" if n is ArenaPendulum else "gun"
		var i: int = seen.get(kind, 0)
		seen[kind] = i + 1
		if n is ArenaRound:
			n.turn = Ground.roll_angle(rolls[i], t)
			if n.roll != 0.0 or n.roll_max != 0.0: n.queue_redraw()
		elif n is ArenaPendulum:
			n.ball = Ground.ball_at(a.pendulums[i], t) - a.pendulums[i].pos
			n.queue_redraw()
		else:
			n.position = sim.cannon_at(i, t)
			n.aim = sim.guns[i]
			if a.cannons[i].slope >= 0: n.tilt = atan(a.rounds[a.cannons[i].slope].slope)
			n.hot = clampf(1.0 - sim.cannon_wait(i) / float(Tuning.CANNON_FUSE), 0.0, 1.0) if sim.phase == Sim.Phase.FIGHT else 0.0

func _new_crate(c: SimCrate) -> CrateView:
	var n := CrateView.new()
	n.crate = c
	n.roof = sim.arena().bounds.position.y
	return n

## Ninja stars, rocks, coins and bubbles, each rimmed in its owner's colour.
func _new_shot(s: SimShot) -> Sprite2D:
	var n := Sprite2D.new()
	n.texture = Content.find("res://content/fx/shot_" + sim.fighters[s.owner].class_id, [".png"])
	if n.texture == null: n.texture = load(Content.asset("res://content/fx/shot.png"))
	n.texture_filter = TEXTURE_FILTER_NEAREST
	n.material = _shot_mat
	n.z_index = 6                 # over everything it flies past
	return n

func _new_pickup(p: SimPickup) -> PickupView:
	var n := PickupView.new()
	n.pickup = p
	return n

func _sync_sprites(items: Array, nodes: Dictionary, make: Callable) -> void:
	var live := {}
	for i in items:
		live[i.id] = true
		if not nodes.has(i.id):
			nodes[i.id] = make.call(i)
			_world.add_child(nodes[i.id])
	for id in nodes.keys():
		if not live.has(id):
			nodes[id].queue_free()
			nodes.erase(id)

func _camera(dt: float) -> void:
	if _arena == null: return
	var view := get_viewport_rect().size
	var box := Rect2()
	var first := true
	for f in sim.fighters:
		# A replay is about two people, and stays with the loser after they burst.
		if replaying and not f.id in [_tape.winner, _tape.loser]: continue
		if f.alive: _graves.erase(f.id)
		elif _graves.has(f.id): _graves[f.id][1] -= dt
		# Whoever just burst stays in the picture until the pixels have settled.
		var gone: bool = not f.alive and _graves.get(f.id, [f.pos, 0.0])[1] <= 0.0
		if not replaying and gone or f.id in unframed: continue
		var r := Rect2(f.pos if f.alive or replaying else _graves[f.id][0], Vector2.ZERO).grow_individual(420, 360, 420, 300)
		if hub: r = Rect2(f.pos, Vector2.ZERO).grow_individual(420, 560, 420, 290)      # more sky than soil
		# Close to the shark's water, look further down: it should be seen coming.
		var deep: float = sim.arena().get("shark_depth", 0.0)
		if deep != 0.0 and f.alive: r.size.y += 420.0 * clampf((f.pos.y - deep + 500.0) / 300.0, 0.0, 1.0)
		if replaying: r = r.grow_individual(0, 60, 0, 140)        # clear of the black bars
		box = r if first else box.merge(r)
		first = false
	var b := _arena.bounds.grow(120)
	if first: box = b
	if not replaying: box = box.intersection(b) if box.intersects(b) else b
	var z := clampf(minf(view.x / box.size.x, view.y / box.size.y), 0.38 if hub else clampf(minf(view.x / b.size.x, view.y / b.size.y), 0.38, 0.5), 1.4 if replaying else 1.05)
	var ease_ := 1.0 - exp(-4.0 * dt)
	var mid := box.get_center()
	if hub: mid.y = minf(mid.y, box.end.y - view.y * 0.5 / z)      # zoomed out, the extra goes to the sky
	_cam.zoom = _cam.zoom.lerp(Vector2(z, z), ease_)
	_cam.position = _cam.position.lerp(mid, ease_)
	_fx.shake = move_toward(_fx.shake, 0.0, dt * (9.0 + _fx.shake * 5.0))
	_cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _fx.shake
	for i in _backdrops.size():
		# Far layers follow the camera more closely, so they seem to move less.
		var layer: int = _backdrops[i].get_meta("layer")
		var follow: float = [0.75, 0.5, 0.3, 0.15][mini(layer, 3)]
		_backdrops[i].position = _cam.position * follow + Vector2(0, 330 + layer * 70)
