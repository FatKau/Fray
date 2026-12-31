class_name Tally extends RefCounted
## Counts what each named player does in a match and adds it to their profile: every match counts, ranked or not.
## These keep the best value seen; everything else adds up.
const BESTS := ["best_hit", "best_streak", "best_round"]

var _who := {}                 # fighter id -> profile name
var _seen := {}                # fighter id -> this match's numbers
var _round := {}               # fighter id -> kills this round
var _maps := {}                # fighter id -> map -> {title, n, won}
var _foes := {}                # fighter id -> name -> {kills, deaths}
var _ends := {}                # fighter id -> how the match finished for them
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
					_foe(e.by, _called(sim, e.id), "kills")
					_foe(e.id, _called(sim, e.by), "deaths")
			"hit": if _rival(sim, e.by, e.id): _add(e.by, "hits", 1)
			"fall": _add(e.id, "falls", 1)
			"round_end":
				if not e.get("full", true): continue
				for i in _who:
					_add(i, "rounds", 1)
					if sim.fighters[i].team == e.team: _add(i, "rounds_won", 1)
					var m := _in(_in(_maps, i), Ratings.key(sim.arena().path))
					m.title = sim.arena().title
					_count(m, sim.fighters[i].team == e.team)
			"match_end":
				for i in _who:
					_add(i, "matches", 1)
					_add(i, "won" if sim.fighters[i].team == e.team else "lost", 1)
					_add(i, "as_" + sim.fighters[i].class_id, 1)
					_ends[i] = {"won": sim.fighters[i].team == e.team, "class": sim.fighters[i].class_id, "cards": sim.fighters[i].cards.duplicate(),
						"place": sim.standings().filter(func(r): return r.id == i)[0].place, "of": sim.fighters.size(), "teams": sim.is_teams()}

func _rival(sim: Sim, by: int, id: int) -> bool: return by >= 0 and by != id and sim.fighters[by].team != sim.fighters[id].team

func _add(i: int, stat: String, v: float) -> void:
	if _who.has(i): _seen[i][stat] = _seen[i].get(stat, 0.0) + v

func _best(i: int, stat: String, v: float) -> void:
	if _who.has(i): _seen[i][stat] = maxf(_seen[i].get(stat, 0.0), v)

static func _in(d: Dictionary, k: Variant) -> Dictionary: return d.get_or_add(k, {})

static func _count(d: Dictionary, won: bool) -> void:
	d.n = d.get("n", 0) + 1
	d.won = d.get("won", 0) + int(won)

func _foe(i: int, name_: String, what: String) -> void:
	if not _who.has(i): return
	var f := _in(_in(_foes, i), name_)
	f[what] = f.get(what, 0) + 1

func _called(sim: Sim, id: int) -> String:
	return _who[id] if _who.has(id) else "Bots" if sim.config.players[id].name.begins_with("Bot") else "Guests"

## Adds one table of counts to another.
static func _merge(all: Dictionary, more: Dictionary) -> void:
	for k in more:
		var into := _in(all, k)
		for f in more[k]: into[f] = more[k][f] if more[k][f] is String else into.get(f, 0) + more[k][f]

## One finished match in the profile: a line for the graphs, and what was played.
func _keep(p: Dictionary, i: int) -> void:
	var end: Dictionary = _ends[i]
	var n := func(k: String) -> int: return roundi(_seen[i].get(k, 0.0))
	p.history.append({"t": Time.get_unix_time_from_system(), "won": end.won, "place": end.place, "of": end.of, "teams": end.teams, "class": end["class"],
		"kills": n.call("kills"), "deaths": n.call("deaths"), "damage": n.call("damage"), "taken": n.call("taken")})
	p.history = p.history.slice(-Records.HISTORY)
	var c := _in(p.classes, end["class"])
	_count(c, end.won)
	for k in ["kills", "deaths"]: c[k] = c.get(k, 0) + n.call(k)
	var held := {}
	for id in end.cards: held[id] = true
	for id in held: _count(_in(p.cards, id), end.won)

## Writes it all to the profiles, once. A match left half way still counts for what was done in it.
func bank() -> void:
	if _banked or _who.is_empty(): return
	_banked = true
	var d := Records.load_all()
	for i in _who:
		if not d.has(_who[i]): d[_who[i]] = Records.fresh()
		_merge(d[_who[i]].maps, _maps.get(i, {}))
		_merge(d[_who[i]].foes, _foes.get(i, {}))
		if _ends.has(i): _keep(d[_who[i]], i)
		var all: Dictionary = d[_who[i]].stats
		for k in _seen[i]: all[k] = maxf(all.get(k, 0.0), _seen[i][k]) if k in BESTS else all.get(k, 0.0) + _seen[i][k]
		if _seen[i].has("won"):
			all.streak = all.get("streak", 0.0) + 1.0
			all.best_streak = maxf(all.get("best_streak", 0.0), all.streak)
		elif _seen[i].has("lost"): all.streak = 0.0
	Records.save_all(d)
