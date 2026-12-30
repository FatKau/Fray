extends SceneTree
func _init() -> void:
	var total := {}
	for path in OS.get_cmdline_user_args():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for g in d:
			var t: Array = total.get(g, [0, 0, 0, 0])
			for i in 4: t[i] += d[g][i]
			total[g] = t
	var keys := total.keys()
	keys.sort_custom(func(a, b): return float(a) < float(b))
	for g in keys:
		var t: Array = total[g]
		var m: float = t[1] / float(t[0])
		var r: float = t[3] / float(t[2])
		print("| %s | %d | %.1f%% | %.1f%% | %d |" % [g, t[0], m * 100.0, r * 100.0, roundi(-400.0 * log(1.0 / clampf(r, 0.001, 0.999) - 1.0) / log(10.0))])
	quit()
