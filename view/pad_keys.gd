class_name PadKeys extends PanelContainer
## Typing with a controller: a grid of letters. A real keyboard works too.
signal done(text: String)
signal back
const ROWS := ["ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ0123", "456789 <+"]      # space, rub out, finish
const LONGEST := 18
var text := ""
var title := ""
var at := Vector2i.ZERO
var _label := RichTextLabel.new()

func _init(title_: String, text_ := "") -> void:
	title = title_
	text = text_

func _ready() -> void:
	theme = load(Content.asset("res://content/ui/theme.tres"))
	custom_minimum_size = Vector2(820, 0)
	_label.bbcode_enabled = true
	_label.fit_content = true
	add_child(_label)
	_show()

func nav(dx: int, dy: int, ok: bool, no: bool, finish := false) -> void:
	at.y = posmod(at.y + dy, ROWS.size())
	at.x = posmod(mini(at.x, ROWS[at.y].length() - 1) + dx, ROWS[at.y].length())
	if finish: _finish()
	elif no:
		if text == "": back.emit()
		else: text = text.left(-1)
	elif ok:
		match ROWS[at.y][at.x]:
			"<": text = text.left(-1)
			"+": _finish()
			var c: put(c)
	if is_inside_tree(): _show()

## The first letter of each word stays a capital.
func put(c: String) -> void:
	if text.length() >= LONGEST or c == " " and (text == "" or text.ends_with(" ")): return
	text += c if text == "" or text.ends_with(" ") else c.to_lower()

func _finish() -> void: if text.strip_edges() != "": done.emit(text.strip_edges())

func _input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed: return
	if ev.keycode in [KEY_ENTER, KEY_KP_ENTER]: _finish()
	elif ev.keycode == KEY_ESCAPE: back.emit()
	elif ev.keycode == KEY_BACKSPACE: text = text.left(-1)
	elif ev.unicode >= 32 and (char(ev.unicode).to_upper() in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 "):
		if text.length() < LONGEST: text += char(ev.unicode)
	if is_inside_tree():
		get_viewport().set_input_as_handled()
		_show()

func _show() -> void:
	var lines := ["[font_size=30]%s[/font_size]" % title, "[font_size=46][color=#7df9ff]%s_[/color][/font_size]" % text, ""]
	for y in ROWS.size():
		var line := ""
		for x in ROWS[y].length():
			var c: String = {" ": "space", "<": "delete", "+": "DONE"}.get(ROWS[y][x], ROWS[y][x])
			line += "[bgcolor=#ff4fd8][color=#12062b]  %s  [/color][/bgcolor]" % c if at == Vector2i(x, y) else "[color=#e8ddff]  %s  [/color]" % c
		lines.append("[font_size=34]%s[/font_size]" % line)
	_label.text = "[center]%s[/center]" % "\n".join(lines)
