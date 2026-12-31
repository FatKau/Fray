class_name Ratings
## Stars out of five for each level, saved on this computer. Every vote counts once.
## Kept by file name, so renaming a level or changing it in the editor keeps its score.
static var path_ := "user://ratings.json"
static var _all := {}
static var _from := ""         # the file _all was read from

static func key(level: String) -> String: return level.get_file().get_basename()

static func all() -> Dictionary:
	if _from != path_:
		_all = Records.load_all(path_)
		_from = path_
	return _all

static func add(level: String, stars: Array) -> void:
	if stars.is_empty(): return
	var r: Dictionary = all().get(key(level), {"sum": 0.0, "votes": 0.0})
	for s in stars:
		r.sum += s
		r.votes += 1.0
	_all[key(level)] = r
	Records.save_all(_all, path_)

static func votes(level: String) -> int: return int(all().get(key(level), {}).get("votes", 0))

## The average, or 0 with no votes yet.
static func score(level: String) -> float:
	return all()[key(level)].sum / votes(level) if votes(level) > 0 else 0.0

## For lists: "  4.2/5", or nothing with no votes yet.
static func tag(level: String) -> String:
	return "  %.1f/5" % score(level) if votes(level) > 0 else ""
