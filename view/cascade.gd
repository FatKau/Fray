class_name Cascade extends Node2D
## A sound that belongs to a place: the falling water, to begin with. It swells as somebody playing here comes near, and
## is heard from the side it is on. With several players it goes by whoever is closest.
const FAR := 1500.0             # px at which it can first be heard
const LOUD := -13.0             # dB, standing under it
const HUSH := -60.0             # as good as silent
var sound := "waterfall"        # in content/sfx, made to loop
var loud := LOUD
var far := FAR
var _p := AudioStreamPlayer2D.new()

func _init(sound_ := "waterfall", loud_ := LOUD, far_ := FAR) -> void:
	sound = sound_
	loud = loud_
	far = far_

func _ready() -> void:
	var s: AudioStreamWAV = Content.find("res://content/sfx/" + sound, [".wav"])
	if s == null: return
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_p.stream = s
	_p.max_distance = 100000.0
	_p.attenuation = 0.0
	_p.panning_strength = FxHub.PAN
	_p.volume_db = HUSH
	add_child(_p)

## How loud it is this far away: gentle at first, then quickly as you get there.
func level(away: float) -> float:
	var near := clampf(1.0 - away / far, 0.0, 1.0)
	return HUSH if near <= 0.0 else maxf(HUSH, loud + linear_to_db(near * near))

## ears: where the people playing here are.
func follow(ears: Array, dt: float) -> void:
	if _p.stream == null: return
	var away := INF
	for at in ears: away = minf(away, at.distance_to(global_position))
	var want := level(away)
	if not _p.playing:
		if want <= HUSH: return
		_p.play(randf() * _p.stream.get_length())
	_p.volume_db = move_toward(_p.volume_db, want, 60.0 * dt)
	if _p.volume_db <= HUSH and want <= HUSH: _p.stop()
