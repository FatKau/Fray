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

static func open(stats: Dictionary) -> Array: return skins().keys().filter(func(id): return unlocked(id, stats))

## How to open it. One with a hint is a secret: until it is open it gives only that away.
static func how(id: String, stats: Dictionary) -> String:
	return skins()[id].how if unlocked(id, stats) else skins()[id].get("hint", skins()[id].how)

## How far along it is, " (3/5)". Counting towards a secret would say nothing.
static func so_far(id: String, stats: Dictionary) -> String:
	return "" if skins()[id].has("hint") else " (%d/%d)" % [int(stats.get(skins()[id].stat, 0.0)), int(skins()[id].goal)]

## Counts something done outside a match, and saves it at once. Returns the skins it opened.
static func feat(stat: String) -> Array:
	var a := Achievements.new([])
	var before := open(a._stats)
	a._add(stat, 1)
	a._save()
	return open(a._stats).filter(func(id): return not id in before)

## The locked outfits closest to opening, secrets last.
static func nearest(stats: Dictionary, n: int, class_id := "") -> Array:
	var out := []
	var said := {}
	for id in skins():
		var s: Dictionary = skins()[id]
		if unlocked(id, stats) or class_id != "" and s["class"] != class_id: continue
		out.append(id)
	var near := func(id: String) -> float: return -1.0 if skins()[id].has("hint") else stats.get(skins()[id].stat, 0.0) / skins()[id].goal
	out.sort_custom(func(a, b): return near.call(a) > near.call(b))
	return out.filter(func(id):
		if said.has(skins()[id].how): return false
		said[skins()[id].how] = true
		return true).slice(0, n)

## Looks at one tick of events and returns the skins they opened.
func step(sim: Sim, events: Array) -> Array:
	var before := open(_stats)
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
	var opened := open(_stats).filter(func(id): return not id in before)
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
