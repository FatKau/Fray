extends SceneTree
## Turns sim_skills.gd results into SKILL_BALANCE.md, balance.json and rarities. Args: result files.
## Add --keep-rarity to leave patches.json alone.
func _init() -> void:
	var total := {}
	var rounds := 0
	for path in OS.get_cmdline_user_args():
		if path.begins_with("--"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		rounds += int(d.rounds)
		for id in d.held:
			var t: Array = total.get(id, [0.0, 0.0, 0.0])
			for i in 3: t[i] += d.held[id][i]
			total[id] = t
	var edge := {}             # wins above chance, per round held
	for id in total: edge[id] = (total[id][1] - total[id][2]) / total[id][0]
	var ids := edge.keys()
	ids.sort_custom(func(a, b): return edge[a] > edge[b])
	var mean := 0.0
	for id in ids: mean += edge[id] / ids.size()
	var sd := 0.0
	for id in ids: sd += pow(edge[id] - mean, 2) / ids.size()
	sd = maxf(sqrt(sd), 0.001)
	var strength := {}
	for id in ids: strength[id] = snappedf((edge[id] - mean) / sd, 0.01)
	# Strongest are rarest. Retired skills are never offered, so they take up no place and keep what they had.
	var had: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/patches/patches.json"))
	var live := ids.filter(func(id): return not had[id].get("grave", false))
	# Shares of the pool, so the mix stays the same however many skills there are.
	var n := live.size() / 43.0
	var tiers := [["legendary", roundi(4 * n)], ["mythical", roundi(6 * n)], ["rare", roundi(9 * n)], ["uncommon", roundi(11 * n)], ["common", 999]]
	var rarity := {}
	var k := 0
	for t in tiers:
		for i in t[1]:
			if k < live.size(): rarity[live[k]] = t[0]
			k += 1
	for id in had: if not rarity.has(id): rarity[id] = had[id].get("rarity", "common")
	var file := "res://content/patches/patches.json"
	var text := FileAccess.get_file_as_string(file)
	if not "--keep-rarity" in OS.get_cmdline_user_args():
		var old := RegEx.create_from_string(" \"rarity\": \"[a-z]+\",")
		text = old.sub(text, "", true)
		for id in rarity:
			var at := RegEx.create_from_string("(\"%s\": *\\{\"name\": *\"[^\"]*\",)" % id)
			text = at.sub(text, "$1 \"rarity\": \"%s\"," % rarity[id])
		FileAccess.open(file, FileAccess.WRITE).store_string(text)
	FileAccess.open(Content.BALANCE, FileAccess.WRITE).store_string(JSON.stringify({"strength": strength}, "\t", false))
	var md := "# Skill balance, from bot games\n\n%d rounds. In each, one side holds the patch and the other does not; same class, same bot skill (0.6).\n" % rounds
	md += "**Edge** is win rate minus what chance would give (50%% in 1v1 and 2v2, 25%% free-for-all). Differences under about %.0f points are noise.\n\n" % (196.0 * sqrt(0.25 / (total.values().map(func(t): return t[0]).min())))
	md += "## How to tweak\n\n- How often a patch is offered: its `rarity` in `content/patches/patches.json`. Weights are `RARITY_WEIGHT` in `sim/tuning.gd`.\n"
	md += "- How the skill handicap treats it: its number in `content/patches/balance.json` (above 0 goes to whoever is behind).\n- Its effect: its `add` and `mul` in `patches.json`.\n\n"
	md += "Bots can't judge movement, blocking or teamwork the way people do, so patches that need those are probably underrated.\n\n"
	md += "| # | Skill (neon) | Skill (sewing) | Rarity | Held | Won | Lost | Edge | Strength |\n|--:|---|---|---|--:|--:|--:|--:|--:|\n"
	var neon: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://themes/neon/theme.json")).patches
	var base: Dictionary = JSON.parse_string(text)
	for i in ids.size():
		var id: String = ids[i]
		var t: Array = total[id]
		md += "| %d | %s | %s | %s | %d | %d | %d | %+.1f | %+.2f |\n" % [i + 1, neon.get(id, {}).get("name", id), base[id].name,
			base[id].get("rarity", "common") + (" (retired)" if base[id].get("grave", false) else ""), t[0], t[1], t[0] - t[1], edge[id] * 100.0, strength[id]]
	FileAccess.open("res://SKILL_BALANCE.md", FileAccess.WRITE).store_string(md)
	print(rounds, " rounds")
	quit()
