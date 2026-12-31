class_name Tally extends RefCounted
## Counts what each named player does in a match and adds it to their profile: every match counts, ranked or not.
## These keep the best value seen; everything else adds up.
const BESTS := ["best_hit", "best_streak", "best_round"]

var _who := {}                 # fighter id -> profile name
var _seen := {}                # fighter id -> this match's numbers
var _round := {}               # fighter id -> kills this round
var _banked := false

func _init(who: Dictionary) -> void:
	_who = who
	for i in who: _seen[i] = {}

func step(sim: Sim, events: Array) -> void:
	if sim.phase == Sim.Phase.FIGHT:
		for i in _who: _add(i, "seconds", Sim.DT)
	for e in events:
		match e.type:
			"round_start": _round.clear()
			"shoot": _add(e.id, "shots", 1)
			"reflect": _add(e.id, "reflects", 1)
			"damage":
				_add(e.id, "taken", e.amount)
				if _rival(sim, e.by, e.id):
					_add(e.by, "damage", e.amount)
					if e.kind != "burn": _best(e.by, "best_hit", e.amount)
			"burst":
				_add(e.id, "deaths", 1)
				if _rival(sim, e.by, e.id):
					_add(e.by, "kills", 1)
					_round[e.by] = _round.get(e.by, 0) + 1
					_best(e.by, "best_round", _round[e.by])
			"fall": _add(e.id, "falls", 1)
			"round_end":
				if not e.get("full", true): continue
				for i in _who:
					_add(i, "rounds", 1)
					if sim.fighters[i].team == e.team: _add(i, "rounds_won", 1)
			"match_end":
				for i in _who:
					_add(i, "matches", 1)
					_add(i, "won" if sim.fighters[i].team == e.team else "lost", 1)
					_add(i, "as_" + sim.fighters[i].class_id, 1)

func _rival(sim: Sim, by: int, id: int) -> bool: return by >= 0 and by != id and sim.fighters[by].team != sim.fighters[id].team

func _add(i: int, stat: String, v: float) -> void:
	if _who.has(i): _seen[i][stat] = _seen[i].get(stat, 0.0) + v

func _best(i: int, stat: String, v: float) -> void:
	if _who.has(i): _seen[i][stat] = maxf(_seen[i].get(stat, 0.0), v)

## Writes it all to the profiles, once. A match left half way still counts for what was done in it.
func bank() -> void:
	if _banked or _who.is_empty(): return
	_banked = true
	var d := Records.load_all()
	for i in _who:
		if not d.has(_who[i]): d[_who[i]] = Records.fresh()
		var all: Dictionary = d[_who[i]].stats
		for k in _seen[i]: all[k] = maxf(all.get(k, 0.0), _seen[i][k]) if k in BESTS else all.get(k, 0.0) + _seen[i][k]
		if _seen[i].has("won"):
			all.streak = all.get("streak", 0.0) + 1.0
			all.best_streak = maxf(all.get("best_streak", 0.0), all.streak)
		elif _seen[i].has("lost"): all.streak = 0.0
	Records.save_all(d)
