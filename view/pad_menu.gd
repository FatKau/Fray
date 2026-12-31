class_name PadMenu extends PanelContainer
## A plain list to go through with a stick or keys: up and down choose, left and right change a value, jump accepts.
## rows: {"text": String, "value": Callable -> String, "turn": Callable(step), "ok": Callable, "head": true for a heading,
## "picture": Callable -> Control, shown beside the list while the row is chosen}.
signal back
const SHOWN := 13
var title := ""
var rows: Array = []
var at := 0
var _text := RichTextLabel.new()
var _side := CenterContainer.new()
var _shown := -1               # the row whose picture is up

func _init(title_: String, rows_: Array) -> void:
	title = title_
	rows = rows_
	while at < rows.size() - 1 and rows[at].get("head", false): at += 1

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	custom_minimum_size = Vector2(760, 0)
	mouse_filter = MOUSE_FILTER_IGNORE
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_side.mouse_filter = MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(h)
	h.add_child(_text)
	h.add_child(_side)
	if rows.any(func(r): return r.has("picture")): custom_minimum_size.x = 1400
	else: _side.hide()
	refresh()

func nav(dx: int, dy: int, ok: bool, no: bool) -> void:
	if no:
		back.emit()
		return
	if dy != 0:
		at = posmod(at + dy, rows.size())
		while rows[at].get("head", false): at = posmod(at + dy, rows.size())
	var r: Dictionary = rows[at]
	if dx != 0 and r.has("turn"): r.turn.call(dx)
	if ok:
		if r.has("ok"): r.ok.call()
		elif r.has("turn"): r.turn.call(1)
	# A choice may have closed this list, and deleted the piece its values are read from.
	if is_inside_tree() and not is_queued_for_deletion(): refresh()

func refresh() -> void:
	if _shown != at:
		_shown = at
		for c in _side.get_children(): c.queue_free()
		if rows[at].has("picture"): _side.add_child(rows[at].picture.call())
	var lines := ["[font_size=38]%s[/font_size]" % title, ""]
	var from := clampi(at - SHOWN / 2, 0, maxi(0, rows.size() - SHOWN))
	if from > 0: lines.append("[color=#cdbad6]...[/color]")
	for i in range(from, mini(rows.size(), from + SHOWN)):
		var r: Dictionary = rows[i]
		if r.get("head", false):
			lines.append("[font_size=20][color=#7df9ff]%s[/color][/font_size]" % r.text)
			continue
		var t: String = r.text
		if r.has("value"): t += "     " + ("◀ %s ▶" if i == at else "%s") % r.value.call()
		lines.append("[bgcolor=#ff4fd833][color=#%s]  %s  [/color][/bgcolor]" % [Content.accent().to_html(false), t] if i == at else "[color=#e8ddff]%s[/color]" % t)
	if from + SHOWN < rows.size(): lines.append("[color=#cdbad6]...[/color]")
	_text.text = "[center]%s[/center]" % "\n".join(lines)
