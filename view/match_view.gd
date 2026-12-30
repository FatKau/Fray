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
var _faders: Array = []
var _trails := Trails.new()
var _sky: ShaderMaterial
var _decor: Decor
var _cam := Camera2D.new()
var _fx := FxHub.new()
var _world := Node2D.new()
var _hud := Hud.new()
var _pick := PickView.new()
var _done := false
var achievements: Achievements
var hub := false
var _shot_mat := ShaderMaterial.new()

func setup(cfg: Dictionary, sources_: Array, colours_: Array) -> void:
	sources = sources_
	colours = colours_
	names = cfg.players.map(func(p): return p.name)
	sim = Sim.new(cfg)
	_shot_mat.shader = load(Content.asset("res://shaders/shot.gdshader"))
	if not cfg.get("sandbox", false):
		achievements = Achievements.new(range(sources.size()).filter(func(i): return sources[i] is LocalInput))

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
		dim.color = Color(0.04, 0.02, 0.14, 0.45)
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
	add_child(_world)
	_trails.z_index = 1
	_world.add_child(_trails)
	for f in sim.fighters:
		var v := FighterView.new()
		_world.add_child(v)
		v.setup(f.class_id, colours[f.id], Hud.tagged(sim, f, names), sim.config.players[f.id].get("skin", ""))
		v.visible = false
		_fighters.append(v)
	_world.add_child(_fx)
	_fx.z_index = 5
	_world.add_child(_cam)
	_cam.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	for c in [_hud, _pick]:
		c.theme = load(Content.asset("res://content/ui/theme.tres"))
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.add_child(c)
	_hud.sim = sim
	_hud.names = names
	_hud.colours = colours
	_pick.setup(sim, names, colours)
	_sync_arena()

func _physics_process(_dt: float) -> void:
	if running: advance()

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

func advance() -> void:
	_prev.clear()
	for f in sim.fighters: _prev[-1 - f.id] = f.pos
	for s in sim.shots: _prev[s.id] = s.pos
	for c in sim.crates: _prev["c%d" % c.id] = c.pos
	var frames := []
	var to_screen := get_viewport().get_canvas_transform()
	var mouse := get_viewport().get_mouse_position()
	for i in sources.size():
		var s = sources[i]
		if frozen.has(i): frames.append(SimInput.make(Vector2.ZERO, sim.fighters[i].aim, 0))
		elif s is Bot: frames.append(s.frame(sim))
		else: frames.append(s.frame(sim.phase == Sim.Phase.PICK, to_screen * sim.fighters[i].pos, mouse))
	sim.step(frames)
	_sync_arena()
	_trails.record(sim, colours)
	_footsteps()
	for e in sim.events: _on_event(e)
	if achievements != null:
		for id in achievements.step(sim, sim.events):
			_hud.toast("Skin unlocked: %s (%s)" % [Achievements.skins()[id].name, Achievements.skins()[id].how])
	stepped.emit(sim.events)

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
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_glides[f.id] = p
	var going := f.alive and f.grounded and sim.phase != Sim.Phase.PICK and moved < 60.0
	var want: float = clampf(moved / 10.0, 0.0, 1.0) if going else 0.0
	var now := db_to_linear(_glides[f.id].volume_db + 14.0)
	_glides[f.id].volume_db = linear_to_db(maxf(0.0001, lerpf(now, want, 0.15))) - 14.0

func _on_event(e: Dictionary) -> void:
	var c: Color = colours[e.id] if e.has("id") else Color.WHITE
	_fx.play(e, c)
	if not e.has("id"):
		if e.type == "match_end" and not _done:
			_done = true
			get_tree().create_timer(0.4).timeout.connect(func(): finished.emit(sim))
		return
	var v := _fighters[e.id]
	match e.type:
		"spring":
			v.skin.squash(-0.6)
			for n in _arena.find_children("*", "ArenaSpring", true, false):
				if n.position.distance_to(e.pos) < 60.0: n.bounce()
		"teleport": v.skin.squash(-0.7)
		"shoot": v.skin.kick()
		"jump", "air_jump", "wall_jump": v.skin.squash(-0.45)
		"land": v.skin.squash(clampf(e.speed / 2200.0, 0.15, 0.6))
		"hit": v.skin.squash(0.3)
		"burst":
			v.position = e.pos
			v.skin.set_flash(0.0)
			v.skin.set_wear(0.35)
			Burst.spawn(_fx, v.skin.body, e.dir)

## The look for one map (themes/<theme>/moods.json). Anything it leaves out stays at the default.
func _mood(id: String) -> Dictionary:
	var path := "res://themes/%s/moods.json" % Content.theme
	if hub or not FileAccess.file_exists(path): return {}
	var mood: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).get(id, {})
	var sky: Array = mood.get("sky", [])
	var values := {"sun_size": null, "clouds": null, "smog": null, "rain": null, "stars": null,
		"sun_top": null, "sun_low": null, "sea_near": null, "sea_far": null, "cloud_colour": null, "smog_colour": null}
	for key in values:
		var v: Variant = mood.get(key)
		_sky.set_shader_parameter(key, Color(v) if v is String else v)
	_sky.set_shader_parameter("glint_colour", Color(mood.glint) if mood.has("glint") else null)
	for i in 4: _sky.set_shader_parameter("sky%d" % (i + 1), Color(sky[i]) if sky.size() == 4 else null)
	_arena.modulate = _tint(mood.get("blocks", [1, 1, 1]))
	_decor.visible = mood.get("decor", true)
	return mood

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
	_faders = _arena.find_children("*", "Node2D", true, false).filter(func(n): return n is ArenaBlock)
	_world.move_child(_arena, 0)
	var mood := _mood(sim.arena().path.get_file().get_basename())
	var city := "" if hub or Content.theme != "neon" else _next_city()
	for i in _arena.backdrop.size():
		var s := Sprite2D.new()
		s.texture = Content.skinned(_arena.backdrop[i])
		if i == 0 and city != "": s.texture = load("res://themes/neon/arenas/%s.png" % city)
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, s.texture.get_width() * 5, s.texture.get_height())
		s.scale = Vector2(2.2, 2.2)
		s.z_index = -5
		var look: Array = mood.get("far" if i == 0 else "near", [1, 1, 1])
		if look.size() > 3:
			# A faded layer is hazed, not see-through: the boats pass behind it.
			s.material = ShaderMaterial.new()
			s.material.shader = load("res://shaders/haze.gdshader")
			s.material.set_shader_parameter("tint", _tint(look.slice(0, 3)))
			s.material.set_shader_parameter("haze", Color(mood.sky[2]))
			s.material.set_shader_parameter("amount", 1.0 - look[3])
		else: s.modulate = _tint(look)
		_world.add_child(s)
		# Carry the bottom colour on down, for tall views.
		var fill := ColorRect.new()
		var edge := s.texture.get_height() - 40
		fill.color = s.texture.get_image().get_pixel(s.texture.get_width() / 2, edge)
		if look.size() > 3: fill.color = (fill.color * _tint(look.slice(0, 3))).lerp(Color(mood.sky[2]), 1.0 - look[3])
		fill.size = Vector2(s.region_rect.size.x, 1200)
		fill.position = Vector2(-fill.size.x * 0.5, s.texture.get_height() * 0.5 - 40)
		s.add_child(fill)
		_backdrops.append(s)
	_cam.position = _arena.bounds.get_center()
	_cam.zoom = Vector2.ONE * 0.62

func _process(dt: float) -> void:
	if not running:
		for p in _glides.values(): p.volume_db = -80.0
	var k := Engine.get_physics_interpolation_fraction() if running else 1.0
	for f in sim.fighters:
		var v := _fighters[f.id]
		var from: Vector2 = _prev.get(-1 - f.id, f.pos)
		# Don't slide across the map when teleporting.
		v.position = f.pos if from.distance_to(f.pos) > 200.0 else from.lerp(f.pos, k)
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
	for c in sim.crates:
		var n: CrateView = _crates[c.id]
		n.crate = c
		var from: Vector2 = _prev.get("c%d" % c.id, c.pos)
		n.position = from.lerp(c.pos, k)
		n.queue_redraw()
	for s in sim.shots:
		var n: Sprite2D = _shots[s.id]
		var from: Vector2 = _prev.get(s.id, s.pos)
		n.position = s.pos if from.distance_to(s.pos) > 200.0 else from.lerp(s.pos, k)
		# A harder hit is a bigger bullet, in step with its damage (the hitbox is unchanged).
		n.scale = Vector2.ONE * s.radius * 2.6 * clampf(s.damage / Tuning.BASE.damage, 0.6, 3.0) / n.texture.get_width()
		n.modulate = colours[s.owner].lightened(0.45)
		n.rotation = sim.tick * 0.45 + s.id if n.has_meta("spin") else s.vel.angle()
	_sync_sprites(sim.pickups, _pickups, func(p): return _new_sprite("res://content/pickups/%s.png" % p.kind, null))
	for p in sim.pickups:
		var n: Sprite2D = _pickups[p.id]
		n.position = p.pos + Vector2(0, sin(Time.get_ticks_msec() / 300.0) * 6.0)
		n.scale = Vector2.ONE * 60.0 / n.texture.get_width()
		n.modulate.a = 0.4 if p.life < 180 and p.life % 20 < 10 else 1.0
	_pick.sync(sim, names)
	_camera(dt)

func _new_crate(c: SimCrate) -> CrateView:
	var n := CrateView.new()
	n.crate = c
	return n

func _new_shot(s: SimShot) -> Sprite2D:
	var cls: String = sim.fighters[s.owner].class_id
	var own := Content.find("res://content/fx/shot_" + cls, [".png"])
	if own == null: return _new_sprite(Content.asset("res://content/fx/shot.png"), _shot_mat)
	var n := Sprite2D.new()
	n.texture = own
	n.material = _shot_mat
	n.texture_filter = TEXTURE_FILTER_NEAREST
	if cls in ["pincushion", "duffel"]: n.set_meta("spin", true)
	return n

func _new_sprite(path: String, mat: Material) -> Sprite2D:
	var n := Sprite2D.new()
	n.texture = load(path)
	n.material = mat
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
		if not f.alive or f.id in unframed: continue
		var r := Rect2(f.pos, Vector2.ZERO).grow_individual(420, 360, 420, 300)
		box = r if first else box.merge(r)
		first = false
	var b := _arena.bounds.grow(120)
	if first: box = b
	box = box.intersection(b) if box.intersects(b) else b
	var z := clampf(minf(view.x / box.size.x, view.y / box.size.y), 0.5, 1.05)
	var ease_ := 1.0 - exp(-4.0 * dt)
	_cam.zoom = _cam.zoom.lerp(Vector2(z, z), ease_)
	_cam.position = _cam.position.lerp(box.get_center(), ease_)
	_fx.shake = move_toward(_fx.shake, 0.0, dt * 50.0)
	_cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _fx.shake
	for i in _backdrops.size():
		# Far layers follow the camera more closely, so they seem to move less.
		var follow: float = [0.75, 0.5, 0.3, 0.15][mini(i, 3)]
		_backdrops[i].position = _cam.position * follow + Vector2(0, 330 + i * 70)
