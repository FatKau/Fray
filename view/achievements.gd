class_name Achievements extends RefCounted
## Counts what the people at this computer do, and opens skins when a goal is reached.
## Unlocks are shared by everyone who plays here. Bots and the firing range don't count.
## Progress from before the goals were last set is still in achievements.json, unused.
static var path_ := "user://progress.json"
## These keep the best value seen; everything else adds up.
const BESTS := ["best_hit", "round_kills", "patches"]

var fresh: Array = []          # skin ids opened during this match
var _stats: Dictionary
var _humans: Array
var _round_kills := {}
var _hurt := {}
var _fell := {}

func _init(humans: Array) -> void:
	_humans = humans
	_stats = load_stats()

static func skins() -> Dictionary: return Content.json("res://content/cosmetics/skins.json")

## The outfits made for one character.
static func outfits(class_id: String) -> Array:
	return skins().keys().filter(func(id): return skins()[id]["class"] == class_id)

static func fits(id: String, class_id: String) -> bool:
	return id == "" or skins().has(id) and skins()[id]["class"] == class_id

static func load_stats() -> Dictionary:
	if not FileAccess.file_exists(path_): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path_))
	return d if d is Dictionary else {}

static func unlocked(id: String, stats: Dictionary) -> bool:
	if id == "": return true
	if not skins().has(id): return false
	return stats.get(skins()[id].stat, 0.0) >= skins()[id].goal

## The locked outfits closest to opening: [[id, how many so far, goal]].
static func nearest(stats: Dictionary, n: int, class_id := "") -> Array:
	var out := []
	var said := {}
	for id in skins():
		var s: Dictionary = skins()[id]
		if unlocked(id, stats) or class_id != "" and s["class"] != class_id: continue
		out.append([id, float(stats.get(s.stat, 0.0)), float(s.goal)])
	out.sort_custom(func(a, b): return a[1] / a[2] > b[1] / b[2])
	return out.filter(func(o):
		var how: String = skins()[o[0]].how
		if said.has(how): return false
		said[how] = true
		return true).slice(0, n)

## Looks at one tick of events and returns the skins they opened.
func step(sim: Sim, events: Array) -> Array:
	var before := skins().keys().filter(func(id): return unlocked(id, _stats))
	var save := false
	for e in events:
		match e.type:
			"round_start":
				_round_kills.clear()
				_hurt.clear()
				_fell.clear()
			"damage":
				if not e.kind in ["fray", "drown"]: _hurt[e.id] = true
				if _rival(sim, e.by, e.id):
					_add("damage", e.amount)
					if e.kind != "burn": _add("best_hit", e.amount)
			"burst":
				if _rival(sim, e.by, e.id):
					_add("kills", 1)
					_round_kills[e.by] = _round_kills.get(e.by, 0) + 1
					_add("round_kills", _round_kills[e.by])
					if _fell.has(e.id): _add("knockoffs", 1)
			"fall":
				_fell[e.id] = true
				if e.id in _humans: _add("falls", 1)
			"spring": if e.id in _humans: _add("springs", 1)
			"teleport": if e.id in _humans: _add("teleports", 1)
			"reflect": if e.id in _humans: _add("reflects", 1)
			"round_end":
				if not e.get("full", true): continue
				save = true
				for i in _humans:
					var f: SimFighter = sim.fighters[i]
					if f.team != e.team: continue
					_add("rounds", 1)
					_add("patches", f.cards.size())
					if not _hurt.has(i): _add("flawless", 1)
					if f.alive and f.hp <= 10.0: _add("clutch", 1)
			"match_end":
				save = true
				for i in _humans:
					if sim.fighters[i].team == e.team: _add("matches", 1)
	var opened := skins().keys().filter(func(id): return not id in before and unlocked(id, _stats))
	fresh.append_array(opened)
	if save or opened.size() > 0: _save()
	return opened

func _rival(sim: Sim, by: int, id: int) -> bool:
	return by in _humans and by != id and sim.fighters[by].team != sim.fighters[id].team

func _add(stat: String, v: float) -> void:
	if stat in BESTS: _stats[stat] = maxf(_stats.get(stat, 0.0), v)
	else: _stats[stat] = _stats.get(stat, 0.0) + v

func _save() -> void:
	var f := FileAccess.open(path_ + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(_stats, "\t"))
	f.close()
	DirAccess.rename_absolute(path_ + ".tmp", path_)
