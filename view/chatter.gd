class_name Chatter extends AudioStreamPlayer2D
## The little chirps that go with a speech bubble, one for each time the mouth opens. Everyone has a pitch of their own.
## Whoever is talking owns one of these and tells it about their mouth.
const PITCH := {"wizard": 0.56, "frog": 0.7, "sage": 0.87, "lovers": 1.0, "lady": 1.16, "mouse": 1.7}
const WOBBLE := 2.5            # semitones up or down, so a line has a tune
const SKIP := 1.0 / 6.0        # some flaps are silent: it sounds more like words
const LOUD := -15.0            # dB, right beside them: still well under the music and the shots
const FULL := 200.0            # px within which it is no quieter
const FAR := 1200.0            # and at which it can no longer be heard
const HUSH := -60.0
const SOUNDS := ["chirp_up", "chirp_down", "chirp_bend"]      # in content/sfx
var who := ""
var chirps := 0                # so far
var _streams: Array = []
var _open := false

func _init(who_: String) -> void:
	who = who_
	position.y = -60.0         # about where a mouth is
	# Panned by where it is on screen. How loud it is, is worked out here.
	max_distance = 100000.0
	attenuation = 0.0
	panning_strength = FxHub.PAN

func _ready() -> void:
	_streams = SOUNDS.map(func(n): return Content.find("res://content/sfx/" + n, [".wav"])).filter(func(s): return s != null)

## The lobby is rebuilt around whoever is in it: half a chirp should not come out afterwards.
func _exit_tree() -> void: stop()

## Whether a talking mouth is open at this moment.
static func flap(t: float) -> bool: return fposmod(t, 0.26) < 0.14

static func level(away: float) -> float:
	var near := clampf(1.0 - (away - FULL) / (FAR - FULL), 0.0, 1.0)
	return HUSH if near <= 0.0 else maxf(HUSH, LOUD + linear_to_db(near * near))

## Every frame: is the mouth open, on a line without a recording, and how far off is the closest player?
func mouth(open: bool, away: float) -> void:
	var opened := open and not _open
	_open = open
	if not opened or _streams.is_empty() or level(away) <= HUSH or randf() < SKIP: return
	stream = _streams.pick_random()
	pitch_scale = PITCH[who] * pow(2.0, randf_range(-WOBBLE, WOBBLE) / 12.0)
	volume_db = level(away)
	play()
	chirps += 1
