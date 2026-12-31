class_name BuildTag extends Label
## Small print in the corner of the lobby, for development: which build this is and what it added last.
## Read from the copy's own git history, so nobody has to keep a number up to date. An exported game shows nothing.
## The number goes up by one with every merge into main.
const PER_LINE := 60           # letters of the change shown, which keeps clear of the words in the middle
static var _text = null        # asked once: the history cannot change while the game runs

func _ready() -> void:
	name = "BuildTag"
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(Style.LIGHT, 0.8))
	add_theme_color_override("font_outline_color", Style.INK)
	add_theme_constant_override("outline_size", 6)
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 16)
	grow_vertical = GROW_DIRECTION_BEGIN
	if _text == null: _text = describe(_history())
	text = _text
	visible = text != ""

static func _history() -> String:
	var at := ProjectSettings.globalize_path("res://")
	if OS.has_feature("template") or not (DirAccess.dir_exists_absolute(at + ".git") or FileAccess.file_exists(at + ".git")): return ""
	var out := []
	# Main's own steps only, newest first: branch names, then the title, then the first words under it.
	if OS.execute("git", ["-C", at.trim_suffix("/"), "log", "--first-parent", "--format=%D%x1f%s%x1f%b%x1e"], out) != 0 or out.is_empty(): return ""
	return out[0]

## Two lines out of that history, or "" if there is none.
static func describe(history: String) -> String:
	var steps := history.split("\u001e", false)
	var n := 0
	for s in steps: if s.contains("\u001f"): n += 1
	if n == 0: return ""
	# Not strip_edges: it would eat the separators too.
	var last := steps[0].split("\u001f")
	var change := last[1]
	# GitHub's merges keep the pull request's title under their own.
	if change.begins_with("Merge ") and last.size() > 2 and last[2].strip_edges() != "": change = last[2].strip_edges().get_slice("\n", 0).strip_edges()
	if change.length() > PER_LINE: change = change.left(PER_LINE - 3).strip_edges() + "..."
	# Any other branch says so, as its number means nothing next to main's.
	var branch := ""
	for r in last[0].split(", "): if r.begins_with("HEAD -> "): branch = r.trim_prefix("HEAD -> ")
	return "Build %d%s\nLatest: %s" % [n, "" if branch in ["", "main"] else " on " + branch, change]
