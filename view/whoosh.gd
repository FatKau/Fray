class_name Whoosh extends Node2D
## The rush of air behind bullets in flight. Each voice travels with its bullet, so it sweeps from one ear to the other,
## and swells as it passes close to someone playing here. Only a few at once, or rapid fire would be one long hiss.
const VOICES := 6
const NEAR := 650.0             # px within which a passing bullet gets louder
const QUIET := -30.0            # dB, far from everyone
const LOUD := -11.0             # dB, right past your ear
var _free: Array[AudioStreamPlayer2D] = []
var _on := {}                   # shot id -> the voice travelling with it

func _ready() -> void:
	var s: AudioStreamWAV = Content.find("res://content/sfx/whoosh", [".wav"])
	if s == null: return
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.stream = s
		p.max_distance = 100000.0
		p.attenuation = 0.0
		p.panning_strength = FxHub.PAN
		p.volume_db = -80.0
		add_child(p)
		_free.append(p)

func hush() -> void:
	for id in _on.keys(): _stop(id)

func _stop(id: int) -> void:
	_on[id].stop()
	_free.append(_on[id])
	_on.erase(id)

## ears: the fighters played by people here. With none (bots only) it goes by everyone.
func follow(sim: Sim, ears: Array, dt: float) -> void:
	var flying := {}
	for s in sim.shots: if not s.dead and s.vel.length() > 200.0: flying[s.id] = s
	for id in _on.keys(): if not flying.has(id): _stop(id)
	for id in flying:
		var s: SimShot = flying[id]
		var ear: SimFighter = null
		for f in sim.fighters:
			if not f.alive or f.id == s.owner or not (ears.is_empty() or f.id in ears): continue
			if ear == null or f.pos.distance_squared_to(s.pos) < ear.pos.distance_squared_to(s.pos): ear = f
		if not _on.has(id):
			if _free.is_empty(): continue
			_on[id] = _free.pop_back()
			_on[id].volume_db = -60.0
			_on[id].global_position = s.pos
			_on[id].play(randf() * 1.4)
		var p: AudioStreamPlayer2D = _on[id]
		var close := 0.0
		var coming := 0.0
		if ear != null:
			var to := ear.pos - s.pos
			close = clampf(1.0 - to.length() / NEAR, 0.0, 1.0)
			coming = s.vel.normalized().dot(to.normalized())
		p.global_position = s.pos
		p.volume_db = move_toward(p.volume_db, lerpf(QUIET, LOUD, close), 420.0 * dt)
		# Higher as it comes at you, lower once it has gone by.
		p.pitch_scale = clampf(s.vel.length() / 1985.0, 0.6, 1.5) * (1.0 + 0.22 * coming * close)
