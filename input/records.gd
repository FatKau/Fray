class_name Records
## Named players' Elo and win/loss against each rival, saved on this computer.
static var path_ := "user://records.json"
const K := 32.0

static func load_all(path := path_) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary: return d
	# Keep a damaged file instead of overwriting it.
	DirAccess.copy_absolute(path, path + ".broken")
	return {}

static func save_all(d: Dictionary, path := path_) -> void:
	# Write a copy first, so a crash can't lose the old records.
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("Could not save records")
		return
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

static func fresh() -> Dictionary:
	return {"elo": 1000.0, "matches": 0, "wins": 0, "losses": 0, "vs": {}}

static func versus(d: Dictionary, a: String, b: String) -> Dictionary:
	return d.get(a, {}).get("vs", {}).get(b, {"w": 0, "l": 0, "d": 0})

## results: [{name, team, place}]. Returns each player's Elo change.
## Everyone is compared with every player on another team by finishing order.
static func apply(d: Dictionary, results: Array, teams: bool, elo_counts: bool) -> Dictionary:
	var rating := {}
	for r in results:
		if not d.has(r.name): d[r.name] = fresh()
		var side := results.filter(func(o): return o.team == r.team) if teams else [r]
		var sum := 0.0
		for o in side: sum += d.get(o.name, fresh()).elo
		rating[r.name] = sum / side.size()
	var change := {}
	for r in results:
		var me: Dictionary = d[r.name]
		var foes := results.filter(func(o): return o.team != r.team)
		var delta := 0.0
		for o in foes:
			var score := 1.0 if r.place < o.place else (0.0 if r.place > o.place else 0.5)
			delta += score - 1.0 / (1.0 + pow(10.0, (rating[o.name] - rating[r.name]) / 400.0))
			var v: Dictionary = versus(d, r.name, o.name)
			v["w" if score == 1.0 else ("l" if score == 0.0 else "d")] += 1
			me.vs[o.name] = v
		change[r.name] = K * delta / maxi(1, foes.size()) if elo_counts else 0.0
		me.matches += 1
		if r.place == 1: me.wins += 1
		else: me.losses += 1
	for n in change: d[n].elo += change[n]
	return change
