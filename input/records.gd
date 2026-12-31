class_name Records
## Named players' profiles, saved on this computer: their rating, their ranked results against each rival, and
## everything they have done in any match (see Tally).
## Ratings are Glicko, the system chess.com uses. Beside the rating each player has a deviation (RD): how unsure the
## rating still is. It starts high, so a new player moves fast, falls with every game, and slowly grows again when they stay away.
static var path_ := "user://records.json"
const START := 1200.0
const LOWEST := 100.0
const RD_NEW := 350.0
const RD_LEAST := 30.0
const RD_SURE := 100.0            # above this the rating is shown with a question mark
const DRIFT := 18.13              # how fast RD grows with time away: from 50 back to 350 in a year
const Q := 0.0057564627           # ln(10) / 400
const LOG := 500                  # ranked results kept for the rating graph
const HISTORY := 300              # matches kept for the other graphs

static func load_all(path := path_) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary:
		for n in d: _upgrade(d[n])
		return d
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
	return {"elo": START, "rd": RD_NEW, "peak": START, "played": 0.0, "matches": 0, "wins": 0, "losses": 0, "vs": {}, "stats": {},
		"log": [],                # ranked results: [time, rating after, RD after, change]. The first is where they started.
		"history": [],            # finished matches, oldest first (see Tally)
		"classes": {},            # class id -> {n, won, kills, deaths}
		"maps": {},               # map file name -> {title, n, won}, counted in rounds
		"cards": {},              # patch id -> {n, won}, counted in matches that ended holding it
		"foes": {}}               # name, "Bots" or "Guests" -> {kills, deaths}

## Profiles from before ratings had a deviation. One that never played a ranked game starts where everyone does now.
static func _upgrade(p: Dictionary) -> void:
	if p.has("votes"): return       # a level's stars, which are kept in the same kind of file
	if not p.has("rd"):
		if p.get("matches", 0) == 0: p.elo = START
		p.peak = p.elo
	p.merge(fresh())

static func versus(d: Dictionary, a: String, b: String) -> Dictionary:
	return d.get(a, {}).get("vs", {}).get(b, {"w": 0, "l": 0, "d": 0})

## A player's deviation today, after however long they have been away.
static func rd_now(p: Dictionary, now: float) -> float:
	var days := maxf(0.0, now - p.played) / 86400.0 if p.played > 0.0 else 0.0
	return clampf(sqrt(p.rd * p.rd + DRIFT * DRIFT * days), RD_LEAST, RD_NEW)

## One Glicko update. games: [[rival's rating, rival's RD, 1 won, 0.5 drawn or 0 lost]]. Returns [change, new RD].
static func glicko(rating: float, rd: float, games: Array) -> Array:
	var spread := 0.0
	var sum := 0.0
	for g in games:
		var weight := 1.0 / sqrt(1.0 + 3.0 * Q * Q * g[1] * g[1] / (PI * PI))
		var expected := 1.0 / (1.0 + pow(10.0, -weight * (rating - g[0]) / 400.0))
		spread += Q * Q * weight * weight * expected * (1.0 - expected)
		sum += weight * (g[2] - expected)
	var sure := 1.0 / (rd * rd) + spread
	return [Q / sure * sum, clampf(sqrt(1.0 / sure), RD_LEAST, RD_NEW)]

## results: [{name, team, place}] of a ranked match. Returns each player's rating change.
## A duel is one game. In a free-for-all everyone has a game with everyone else, by finishing order. A team plays one
## game against the other team's average.
static func apply(d: Dictionary, results: Array, teams: bool, now := Time.get_unix_time_from_system()) -> Dictionary:
	var rating := {}
	var rd := {}
	for r in results:
		if not d.has(r.name): d[r.name] = fresh()
		rating[r.name] = d[r.name].elo
		rd[r.name] = rd_now(d[r.name], now)
	var mean := func(side: Array) -> Array:
		var at := 0.0
		var unsure := 0.0
		for o in side:
			at += rating[o.name] / side.size()
			unsure += rd[o.name] * rd[o.name] / side.size()
		return [at, sqrt(unsure)]
	var change := {}
	for r in results:
		var me: Dictionary = d[r.name]
		var foes := results.filter(func(o): return o.team != r.team)
		var games := []
		for o in foes:
			var score := 1.0 if r.place < o.place else (0.0 if r.place > o.place else 0.5)
			games.append([rating[o.name], rd[o.name], score])
			var v: Dictionary = versus(d, r.name, o.name)
			v["w" if score == 1.0 else ("l" if score == 0.0 else "d")] += 1
			me.vs[o.name] = v
		var from: float = rating[r.name]
		if teams and not foes.is_empty():
			from = mean.call(results.filter(func(o): return o.team == r.team))[0]
			games = [mean.call(foes) + [games[0][2]]]
		var step := glicko(from, rd[r.name], games)
		change[r.name] = maxf(LOWEST, me.elo + step[0]) - me.elo
		if me.log.is_empty(): me.log.append([me.played if me.played > 0.0 else now, me.elo, rd[r.name], 0.0])
		me.rd = step[1]
		me.played = now
		me.matches += 1
		if r.place == 1: me.wins += 1
		else: me.losses += 1
	for n in change:
		d[n].elo += change[n]
		d[n].peak = maxf(d[n].peak, d[n].elo)
		d[n].log.append([now, d[n].elo, d[n].rd, change[n]])
		d[n].log = d[n].log.slice(-LOG)
	return change

## Every name, best rating first. Those who have never played a ranked match come last.
static func ranking(d: Dictionary) -> Array:
	var names := d.keys()
	names.sort_custom(func(a, b):
		if (d[a].matches > 0) != (d[b].matches > 0): return d[a].matches > 0
		return d[a].elo > d[b].elo if d[a].elo != d[b].elo else a < b)
	return names

## How likely a is to beat b, from 0 to 1. Unsure ratings pull it towards even.
static func chance(a: Dictionary, b: Dictionary, now := Time.get_unix_time_from_system()) -> float:
	var ra := rd_now(a, now)
	var rb := rd_now(b, now)
	var weight := 1.0 / sqrt(1.0 + 3.0 * Q * Q * (ra * ra + rb * rb) / (PI * PI))
	return 1.0 / (1.0 + pow(10.0, -weight * (a.elo - b.elo) / 400.0))

## The class they have played most, or "" before their first match.
static func favourite(p: Dictionary) -> String:
	var best := ""
	for id in Content.classes(): if p.stats.get("as_" + id, 0.0) > p.stats.get("as_" + best, 0.0): best = id
	return best

## "1200?" while it is still a guess.
static func shown(p: Dictionary) -> String: return "%d%s" % [roundi(p.elo), "?" if rd_now(p, Time.get_unix_time_from_system()) > RD_SURE else ""]

## A profile in a few lines, for the menus.
static func summary(p: Dictionary) -> Array:
	var s: Dictionary = p.stats
	var n := func(k: String) -> int: return roundi(s.get(k, 0.0))
	var best := favourite(p)
	return ["Elo %s   best %d   ranked: won %d, lost %d" % [shown(p), roundi(p.peak), p.wins, p.losses],
		"All matches: %d   won %d   rounds won %d of %d   best streak %d" % [n.call("matches"), n.call("won"), n.call("rounds_won"), n.call("rounds"), n.call("best_streak")],
		"Kills %d   deaths %d   damage %d   hardest hit %d   %s" % [n.call("kills"), n.call("deaths"), n.call("damage"), n.call("best_hit"),
			"mostly " + Content.classes()[best].name if best != "" else "%d minutes played" % (n.call("seconds") / 60)]]
