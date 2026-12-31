class_name Content
## Finds data and art by name, so new files work without code changes.
const FELT_COLOURS := ["e3ab2f", "2f9c95", "cf6a5d", "b79ad8"]
const COLOUR_NAMES := ["Mustard", "Teal", "Brick", "Lilac"]
## The look in use: a folder under themes/, or "" for the sewing art in content/.
## The game ships as "neon" (vaporwave). The sewing art is retired but still on disk.
static var theme: String = ProjectSettings.get_setting("fray/theme", "neon")
static var COLOURS: Array = colours_of(theme)
static var _cache := {}

static func json(path: String) -> Dictionary:
	if not _cache.has(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(d is Dictionary, "Broken JSON: " + path)
		_cache[path] = d
	return _cache[path]

static func classes() -> Dictionary: return _named("classes", "res://content/classes/classes.json")
static func patches() -> Dictionary: return _named("patches", "res://content/patches/patches.json")

## The theme's own names, texts and colours. Empty for the sewing look.
static func words() -> Dictionary:
	var path := "res://themes/%s/theme.json" % theme
	return json(path) if theme != "" and FileAccess.file_exists(path) else {}

static func word(key: String, plain: String) -> String:
	return words().get("words", {}).get(key, plain)

static func accent() -> Color: return Color(words().get("accent", "ffd98a"))

## The data file with the theme's names laid over it.
static func _named(kind: String, path: String) -> Dictionary:
	if not _cache.has("named " + kind):
		var d: Dictionary = json(path).duplicate(true)
		var over: Dictionary = words().get(kind, {})
		for id in over:
			if d.has(id): d[id].merge(over[id], true)
		_cache["named " + kind] = d
	return _cache["named " + kind]

static func colours_of(name: String) -> Array:
	var path := "res://themes/%s/theme.json" % name
	var list: Array = FELT_COLOURS
	if name != "" and FileAccess.file_exists(path): list = JSON.parse_string(FileAccess.get_file_as_string(path)).get("colours", list)
	return list.map(func(c): return Color(c))

static func set_theme(name: String) -> void:
	theme = name
	_cache.clear()
	COLOURS = colours_of(name)

## Where the theme keeps its version of a sewing asset.
static func _themed(path: String) -> String:
	return path.replace("res://content/", "res://themes/%s/" % theme).replace("res://shaders/", "res://themes/%s/shaders/" % theme)

## The theme's file if it has one, otherwise the original.
static func asset(path: String) -> String:
	if theme != "":
		var alt := _themed(path)
		if alt != path and ResourceLoader.exists(alt): return alt
	return path

## The theme's version of an already loaded texture, which may be a png or an svg.
static func skinned(res: Texture2D) -> Texture2D:
	if res == null or theme == "" or res.resource_path == "": return res
	var alt := _themed(res.resource_path).get_basename()
	for e in [".png", ".svg"]:
		if ResourceLoader.exists(alt + e): return load(alt + e)
	return res

## The logo of a patch: a png or svg named after it. Null if there is none.
static func icon(id: String) -> Texture2D:
	if not _cache.has("icon " + id):
		_cache["icon " + id] = find("res://content/patches/icons/" + id, [".png", ".svg"])
	return _cache["icon " + id]

static func find(base: String, exts: Array) -> Resource:
	if theme != "":
		for e in [".png", ".svg", ".tscn", ".ogg", ".wav"]:
			if (e in exts or (e in [".png", ".svg"] and ".png" in exts)) and ResourceLoader.exists(_themed(base) + e): return load(_themed(base) + e)
	for e in exts:
		if ResourceLoader.exists(base + e): return load(base + e)
	return null

const LEVELS := "user://levels/"      # levels made in the game: they stay when the game is closed, moved or updated

const GRAVEYARD := "res://content/graveyard/"      # retired maps: played when Legacy maps is on in the settings

static func my_levels() -> Array:
	if not DirAccess.dir_exists_absolute(LEVELS): return []
	var out := []
	for f in DirAccess.get_files_at(LEVELS): if f.ends_with(".tscn"): out.append(LEVELS + f)
	return out

## Every map: the game's own, then the players'. A changed copy of one of the game's stands in for it.
static func arena_paths() -> Array:
	var out := []
	for f in ResourceLoader.list_directory("res://content/arenas"):
		if f.ends_with(".tscn"): out.append("res://content/arenas/" + f)
	out.sort()
	for p in my_levels():
		if ResourceLoader.exists(GRAVEYARD + p.get_file()): continue      # a changed copy of a retired map
		var own: String = "res://content/arenas/" + p.get_file()
		if own in out: out[out.find(own)] = p
		else: out.append(p)
	return out

static func arena_data() -> Array:
	if not _cache.has("arenas"):
		var out := []
		for p in arena_paths():
			var d := _read_arena(p)
			# A level still being built is not played until everyone has somewhere to start.
			if d.spawns.size() >= 4: out.append(d)
		if legacy(): out.append_array(graveyard())
		_cache["arenas"] = out
	return _cache["arenas"]

## Whether the retired maps are played too. Kept beside the players' other choices.
static func legacy() -> bool: return FileAccess.file_exists(_legacy_file())

static func _legacy_file() -> String: return Lobby.prefs_path.replace("characters.json", "legacy_maps.on")

static func set_legacy(on: bool) -> void:
	if on: FileAccess.open(_legacy_file(), FileAccess.WRITE)
	else: DirAccess.remove_absolute(_legacy_file())
	forget_arenas()

## The retired maps.
static func graveyard() -> Array:
	var out := []
	for f in ResourceLoader.list_directory(GRAVEYARD): if f.ends_with(".tscn"): out.append(_read_arena(GRAVEYARD + f))
	return out

static func graveyard_size() -> int: return Array(ResourceLoader.list_directory(GRAVEYARD)).filter(func(f): return f.ends_with(".tscn")).size()

static func _read_arena(path: String) -> Dictionary:
	var a: Arena = load(path).instantiate()
	var d := a.to_data()
	d.path = path
	a.free()
	return d

static func sandbox_arena() -> Dictionary:
	return _read_arena("res://content/sandbox/firing_range.tscn")

static func hub_arena() -> Dictionary:
	return _read_arena("res://content/hub/sky_garden.tscn")

const BALANCE := "res://content/patches/balance.json"

## players: [{name, class_id, team, handicap}]
static func match_config(players: Array, options := {}) -> Dictionary:
	var c := {"seed": 1, "mode": "ffa", "rounds_to_win": 5, "jumps": 1, "powerups": "normal",
		"opening_pick": true, "arena": -1, "players": players, "classes": classes(),
		"patches": patches(), "arenas": arena_data()}
	if FileAccess.file_exists(BALANCE): c.strength = json(BALANCE).get("strength", {})
	c.merge(options, true)
	return c

## Call after a map file changes, so the next match reads it afresh.
static func forget_arenas() -> void: _cache.erase("arenas")
