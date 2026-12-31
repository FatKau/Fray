class_name FxHub extends Node2D
## Plays content/fx/<event>.tscn and content/sfx/<event>.wav (or .ogg) for each simulation event.
## An effect scene may have setup(event: Dictionary, colour: Color) on its root. It is freed after 3 s.
var shake := 0.0
var _res := {}
var _voices: Array[AudioStreamPlayer2D] = []
var cam: Camera2D              # what is on its left is heard on the left
var _next := 0
var _last := {}                # sound -> when it last started, in ms

func _ready() -> void:
	# Keeps a pile of loud sounds from distorting.
	if AudioServer.get_bus_effect_count(0) == 0: AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in 28:
		var p := AudioStreamPlayer2D.new()
		p.volume_db = -12.0
		# Panned by where it is on screen, but never quieter for being far off.
		p.max_distance = 100000.0
		p.attenuation = 0.0
		p.panning_strength = PAN
		add_child(p)
		_voices.append(p)

const PAN := 1.7
# Announcements and menus come from the middle; everything else from where it happens.
const CENTRED := ["fight", "round_start", "round_end", "match_end", "pick", "pick_move", "pick_start", "fray_start"]

func _hear(s: AudioStream, e: Dictionary, pitch := 1.0, db := 0.0) -> void:
	if s == null or Time.get_ticks_msec() - _last.get(s, -1000) < 45: return
	_last[s] = Time.get_ticks_msec()
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = s
	v.global_position = cam.get_screen_center_position() if cam != null and e.type in CENTRED else e.pos
	v.pitch_scale = pitch * randf_range(0.95, 1.05)
	v.volume_db = -12.0 + db
	v.play()

func _sound(name_: String) -> AudioStream: return _find("res://content/sfx/" + name_, [".ogg", ".wav"])

func _find(base: String, exts: Array) -> Resource:
	if not _res.has(base): _res[base] = Content.find(base, exts)
	return _res[base]

## How weighty this is next to a starting gun: 1 is normal, 2 is twice the damage.
static func weight(e: Dictionary) -> float:
	if e.type == "shoot": return e.get("power", Tuning.BASE.damage) / Tuning.BASE.damage
	if e.type in ["hit", "shot_wall", "bounce"]: return e.get("damage", Tuning.BASE.damage) / Tuning.BASE.damage
	return 1.0

func play(e: Dictionary, colour := Color.WHITE) -> void:
	var w := maxf(0.1, weight(e))
	var tier := "_light" if w < 0.85 else "_heavy" if w > 1.5 else ""
	var sound: String = {"crate_drop": "bounce", "crate_land": "hit_heavy", "burst": "obliterate", "peg": "chain", "dash": "air_jump", "save": "spring", "reboot": "pickup", "fuse": "shield_ready", "daze": "chain", "map_hit": "hit_heavy", "cannon": "explode",
		"ring": {"heat": "", "push": "reflect", "pulse": "explode"}.get(e.get("kind", ""), "chain")}.get(e.type, e.type)
	if e.type in ["step", "taunt", "hurt"]: sound = e.type + "_" + e["class"]
	# A character's own shot sound beats the weight tiers, and bends in pitch further to make up.
	var voice: AudioStream = null
	if e.type == "shoot" and e.has("class"): voice = _find("res://content/sfx/shot_" + e["class"], [".ogg", ".wav"])
	var s: AudioStream = _find("res://content/sfx/" + sound + tier, [".ogg", ".wav"])
	if voice != null: s = voice
	if s == null: s = _find("res://content/sfx/" + sound, [".ogg", ".wav"])
	# Each character leaps with a voice of their own, a second jump a little higher.
	if e.type in ["jump", "air_jump", "wall_jump"] and e.has("class"):
		s = _sound("jump_" + e["class"])
	# Within a tier, stronger is also a little deeper and louder.
	var loud := clampf(4.0 * log(w) / log(2.0), -4.0, 4.0)
	var pitch := clampf(pow(w, -0.3), 0.7, 1.25) if voice != null else clampf(pow(w, -0.2), 0.82, 1.2)
	_hear(s, e, pitch * {"air_jump": 1.14, "wall_jump": 1.06}.get(e.type, 1.0), loud)
	# Under every shot the same gun going off, and a small echo of it wherever the bullet ends up.
	if e.type == "shoot": _hear(_sound("gun"), e, clampf(pow(w, -0.25), 0.7, 1.25), loud)
	elif e.type in ["hit", "shot_wall", "bounce"]: _hear(_sound("gun_hit"), e, clampf(pow(w, -0.25), 0.7, 1.25), loud)
	if e.type == "shoot" and e.get("class", "") == "duffel": Gust.spawn(self, e.pos, e.dir, colour)
	var scene: PackedScene = _find("res://content/fx/" + e.type, [".tscn"])
	if scene != null:
		var n := scene.instantiate()
		if n is Node2D: n.position = e.pos
		add_child(n)
		if n.has_method("setup"): n.setup(e, colour)
		get_tree().create_timer(3.0).timeout.connect(func(): if is_instance_valid(n): n.queue_free())
	else:
		_placeholder(e, colour)
	shake = maxf(shake, jolt(e))

## How far the camera jumps, in px. Barely there for everyday things; a hit goes by how much it hurt.
static func jolt(e: Dictionary) -> float:
	var w := weight(e)
	match e.type:
		"shoot": return clampf(1.1 * w, 0.5, 4.0)
		"shot_wall", "bounce": return clampf(1.2 * w, 0.4, 3.5)
		"hit": return clampf(3.2 * w, 1.0, 12.0)
		"land": return clampf(e.get("speed", 0.0) / 1000.0, 0.3, 2.0)
		"bump": return 1.3
		"crate_land": return 2.5
		"smash": return 3.0
		"explode": return clampf(e.get("radius", 110.0) / 9.0, 4.0, 20.0)
		"burst": return 18.0
		"fall": return 8.0
		"shark_charge": return 3.0
		"chomp": return 22.0
	return 0.0

func _placeholder(e: Dictionary, c: Color) -> void:
	match e.type:
		"hit": Puff.spawn(self, e.pos, c, 9, 420, e.dir)
		"chomp":
			Puff.ring(self, e.pos, Style.PINK, 240.0)
			Puff.ring(self, e.pos, Style.LIGHT, 130.0)
			Puff.spawn(self, e.pos, Style.PINK, 26, 900)
			Puff.spawn(self, e.pos, Style.CYAN, 22, 620, Vector2.UP)
		"smash":
			var n := clampi(int(e.half.x * e.half.y / 160.0), 8, 26)
			Puff.spawn(self, e.pos, ItemArt.SCRAPS.get(e.kind, Style.GOLD), n, 620, Vector2.UP)
			Puff.spawn(self, e.pos, Style.LIGHT, n / 2, 420, Vector2.UP)
		"bubble_pop":
			Puff.ring(self, e.pos, Style.CYAN, e.radius)
			Puff.spawn(self, e.pos, Style.LIGHT, 14, 420, Vector2.UP)
		"map_hit": Puff.spawn(self, e.pos, Style.GOLD, 10, 420)
		"cannon": Puff.spawn(self, e.pos, Style.LIGHT, 16, 520, e.dir)
		"explode":
			Puff.spawn(self, e.pos, Color("ffb35c"), clampi(roundi(e.radius / 6.0), 8, 50), 620 * clampf(e.radius / 110.0, 0.5, 2.5))
			Puff.ring(self, e.pos, Color("ffd9a0"), e.radius)
		"peg":
			Puff.spawn(self, e.pos, Style.PINK, 12, 420)
			Puff.spawn(self, e.pos, Style.GOLD, 8, 260)
			# The cables let go in sparks.
			for x in [-1.0, 1.0]:
				for k in [0.35, 0.7]: Puff.spawn(self, e.pos + Vector2(x * (e.half - 9.0), e.drop) * k, Style.GOLD, 3, 90)
		"land": Splash.land(self, e.pos, c, e.get("speed", 600.0))
		"dash": Puff.spawn(self, e.pos, c.lightened(0.4), 10, 220)
		"jump", "air_jump", "wall_jump": Puff.spawn(self, e.pos, Color("d9cde0"), 5, 180, Vector2.DOWN)
		"shoot":
			# David punches air: no muzzle sparks.
			if e.get("class", "") != "duffel": Puff.spawn(self, e.pos, Color("fff0c0"), 3, 260, e.dir)
		"shot_wall", "bounce": Splash.wall(self, e.pos, e.get("face", Vector2.UP), c, weight(e))
		"reflect": Puff.ring(self, e.pos, Color("dbe8ff"), 60)
		"save":
			Puff.ring(self, e.pos, Color("dbe8ff"), 110)
			Puff.spawn(self, e.pos, c.lightened(0.4), 14, 420, Vector2.UP)
		"ring":
			var tone: Color = {"frost": Color("9df4ff"), "pull": Color("a44bff"), "push": Color("dbe8ff"), "pulse": Color("ff6ad5"), "mute": Color("ff4fd8"), "heat": Color("ffb35c")}[e.kind]
			Puff.ring(self, e.pos, tone, e.radius)
		"reboot":
			Puff.ring(self, e.pos, Color("fff0c0"), 160)
			Puff.spawn(self, e.pos, Color("fff0c0"), 22, 520, Vector2.UP)
		"heal": Puff.spawn(self, e.pos, Color("8fe08a"), 8, 200, Vector2.UP)
		"pickup":
			Puff.ring(self, e.pos, PickupView.INFO[e.kind][1], 90)
			FloatText.pickup(self, e.pos, e.kind, e.get("title", ""))
		"pickup_spawn": Puff.ring(self, e.pos, PickupView.INFO[e.kind][1], 120)
		"spring": Puff.spawn(self, e.pos, Color("ffd98a"), 8, 380, Vector2.UP)
		"teleport":
			for at in [e.pos, e.to]: Puff.ring(self, at, c.lightened(0.3), 90)
		"fall": Puff.spawn(self, e.pos, c, 14, 500, Vector2.UP)
		"chain": Bolt.spawn(self, e.pos, e.to)
