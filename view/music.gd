class_name Music extends AudioStreamPlayer
## The music, which carries on from room to room. The lobby and the matches each have their own volume in the settings, down to off.
const TRACK := "res://content/music/lobby.res"
const NORMAL := {"lobby": 0.5, "match": 0.3}      # quieter in a match, so shots and hits stay clear
const EDITION := 2              # matches were silent unless asked for in the first one: an "off" kept from then was not a choice
const STEP := 0.1
const LOUD := -14.0             # dB at 100%: under the voices, the waterfall and the shots
const HUSH := -60.0
static var _values := {}
static var _file := ""
var place := "lobby"
var _begun := false

## Beside the players' other choices, like Tweaks.
static func file() -> String: return Lobby.prefs_path.get_base_dir().path_join(Lobby.prefs_path.get_file().replace("characters", "music"))

static func volume(where: String) -> float:
	if _file != file():
		_file = file()
		_values = {}
		var kept = JSON.parse_string(FileAccess.get_file_as_string(_file)) if FileAccess.file_exists(_file) else null
		if kept is Dictionary and kept.get("edition", 1) < EDITION and kept.get("match", 0.0) == 0.0: kept.erase("match")
		for k in NORMAL:
			var v = kept.get(k, NORMAL[k]) if kept is Dictionary else NORMAL[k]
			_values[k] = clampf(v, 0.0, 1.0) if v is float or v is int else NORMAL[k]
	return _values[where]

static func put(where: String, v: float) -> void:
	volume(where)
	_values[where] = clampf(snappedf(v, STEP), 0.0, 1.0)
	var f := FileAccess.open(file(), FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(_values.merged({"edition": EDITION})))

static func shown(where: String) -> String: return "Off" if volume(where) <= 0.0 else "%d%%" % roundi(volume(where) * 100.0)

static func level(v: float) -> float: return HUSH if v <= 0.0 else LOUD + linear_to_db(v)

func _ready() -> void:
	if ResourceLoader.exists(TRACK): stream = load(TRACK)
	volume_db = HUSH

## Fades to where it should be, and rests while it cannot be heard. It picks up where it left off.
func _process(dt: float) -> void:
	if stream == null: return
	var want := level(volume(place))
	if want > HUSH:
		stream_paused = false
		if not _begun: play()
		_begun = true
	volume_db = move_toward(volume_db, want, 45.0 * dt)
	if want <= HUSH and volume_db <= HUSH: stream_paused = true
