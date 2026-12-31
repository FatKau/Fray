class_name Tweaks
## Everyone's movement and bullets, as shares of the normal numbers in sim/tuning.gd. Changed in game with TweakPanel
## and kept between games. A match gets them through its config, so the simulation stays the same for the same input.
const LOW := 0.5
const HIGH := 2.0
const STEP := 0.05
const ROWS := [["speed", "Move speed"], ["jump", "Jump height"], ["shot_speed", "Bullet speed"], ["shot_far", "Bullet distance"]]

const FEELS := {"default": "Default", "classic": "Classic"}

static var _values := {}
static var _file := ""

## Beside the players' other choices, so tests that use their own file for those leave these alone too.
static func file() -> String: return Lobby.prefs_path.get_base_dir().path_join(Lobby.prefs_path.get_file().replace("characters", "tweaks"))

static func values() -> Dictionary:
	if _file != file():
		_file = file()
		_values = {}
		var kept = JSON.parse_string(FileAccess.get_file_as_string(_file)) if FileAccess.file_exists(_file) else null
		for r in ROWS:
			var v = kept.get(r[0], 1.0) if kept is Dictionary else 1.0
			_values[r[0]] = clampf(v, LOW, HIGH) if v is float or v is int else 1.0
		var f = kept.get("feel", "default") if kept is Dictionary else "default"
		_values.feel = f if f is String and FEELS.has(f) else "default"
	return _values.duplicate()

static func put(id: String, v: float) -> void:
	values()
	_values[id] = clampf(snappedf(v, STEP), LOW, HIGH)

## Swaps between the default movement, measured from ROUNDS, and the one Fray had before.
static func swap_feel() -> void: _values.feel = "classic" if values().feel == "default" else "default"

static func reset() -> void: for r in ROWS: put(r[0], 1.0)

static func save() -> void:
	var f := FileAccess.open(file(), FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(values()))

## Uses them from now on in a game that is already going.
static func apply(sim: Sim) -> void:
	sim.config.tweaks = values()
	for f in sim.fighters: sim._recompute(f)

## The real number behind a row, for a character with nothing special about them.
static func shown(id: String) -> String:
	var v: float = values()[id]
	var way: Dictionary = Tuning.FEELS[values().feel]
	match id:
		"speed": return "%d px/s" % roundi(snappedf(way.speed * v, 10.0))
		"jump": return "%d px" % roundi(way.jump * way.jump / (2.0 * way.gravity) * v)
		"shot_speed": return "%d px/s" % roundi(snappedf(way.shot_speed * v, 10.0))
	return "%d px" % roundi(snappedf(way.shot_speed * way.shot_speed / way.shot_pull * v, 10.0))
