class_name FxHub extends Node2D
## Plays content/fx/<event>.tscn and content/sfx/<event>.wav (or .ogg) for each simulation event.
## An effect scene may have setup(event: Dictionary, colour: Color) on its root. It is freed after 3 s.
var shake := 0.0
var _res := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}                # sound -> when it last started, in ms

func _ready() -> void:
	# Keeps a pile of loud sounds from distorting.
	if AudioServer.get_bus_effect_count(0) == 0: AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.volume_db = -12.0
		add_child(p)
		_voices.append(p)

func _find(base: String, exts: Array) -> Resource:
	if not _res.has(base): _res[base] = Content.find(base, exts)
	return _res[base]

## How weighty this is next to a starting gun: 1 is normal, 2 is twice the damage.
static func weight(e: Dictionary) -> float:
	if e.type == "shoot": return e.get("power", Tuning.BASE.damage) / Tuning.BASE.damage
	if e.type == "hit": return e.get("damage", Tuning.BASE.damage) / Tuning.BASE.damage
	return 1.0

func play(e: Dictionary, colour := Color.WHITE) -> void:
	var w := maxf(0.1, weight(e))
	var tier := "_light" if w < 0.85 else "_heavy" if w > 1.5 else ""
	var sound: String = {"crate_drop": "bounce", "crate_land": "hit_heavy", "dash": "air_jump", "save": "spring", "reboot": "pickup", "daze": "chain",
		"ring": {"heat": "", "push": "reflect", "pulse": "explode"}.get(e.get("kind", ""), "chain")}.get(e.type, e.type)
	if e.type in ["step", "taunt", "hurt"]: sound = e.type + "_" + e["class"]
	# A character's own shot sound beats the weight tiers, and bends in pitch further to make up.
	var voice: AudioStream = null
	if e.type == "shoot" and e.has("class"): voice = _find("res://content/sfx/shot_" + e["class"], [".ogg", ".wav"])
	var s: AudioStream = _find("res://content/sfx/" + sound + tier, [".ogg", ".wav"])
	if voice != null: s = voice
	if s == null: s = _find("res://content/sfx/" + sound, [".ogg", ".wav"])
	if s != null and Time.get_ticks_msec() - _last.get(s, -1000) >= 45:
		_last[s] = Time.get_ticks_msec()
		var v := _voices[_next]
		_next = (_next + 1) % _voices.size()
		v.stream = s
		# Within a tier, stronger is also a little deeper and louder.
		v.pitch_scale = (clampf(pow(w, -0.3), 0.7, 1.25) if voice != null else clampf(pow(w, -0.2), 0.82, 1.2)) * randf_range(0.95, 1.05)
		v.volume_db = -12.0 + clampf(4.0 * log(w) / log(2.0), -4.0, 4.0)
		v.play()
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
	shake = maxf(shake, {"hit": 5.0, "explode": 14.0, "burst": 20.0, "land": 1.5, "fall": 8.0}.get(e.type, 0.0))
	if w > 1.3: shake = maxf(shake, minf(12.0, (w - 1.3) * 8.0 + 3.0))

func _placeholder(e: Dictionary, c: Color) -> void:
	match e.type:
		"hit": Puff.spawn(self, e.pos, c, 9, 420, e.dir)
		"explode":
			Puff.spawn(self, e.pos, Color("ffb35c"), 18, 620)
			Puff.ring(self, e.pos, Color("ffd9a0"), e.radius)
		"land": Puff.spawn(self, e.pos, Color("d9cde0"), 5, 160, Vector2.UP)
		"dash": Puff.spawn(self, e.pos, c.lightened(0.4), 10, 220)
		"jump", "air_jump", "wall_jump": Puff.spawn(self, e.pos, Color("d9cde0"), 5, 180, Vector2.DOWN)
		"shoot":
			# David punches air: no muzzle sparks.
			if e.get("class", "") != "duffel": Puff.spawn(self, e.pos, Color("fff0c0"), 3, 260, e.dir)
		"shot_wall", "bounce": Puff.spawn(self, e.pos, Color("fff0c0"), 4, 220)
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
			FloatText.pickup(self, e.pos, e.kind)
		"pickup_spawn": Puff.ring(self, e.pos, PickupView.INFO[e.kind][1], 120)
		"spring": Puff.spawn(self, e.pos, Color("ffd98a"), 8, 380, Vector2.UP)
		"teleport":
			for at in [e.pos, e.to]: Puff.ring(self, at, c.lightened(0.3), 90)
		"fall": Puff.spawn(self, e.pos, c, 14, 500, Vector2.UP)
		"chain": Bolt.spawn(self, e.pos, e.to)
