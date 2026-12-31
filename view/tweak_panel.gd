class_name TweakPanel extends PanelContainer
## Sliders for Tweaks: drag them, or use the arrows, WASD, a stick or the pad's arrows. In the lobby's settings and on the pause screen.
signal changed
signal closed
const WIDE := 460.0
const AGAIN := 0.38            # seconds a pad direction is held before it repeats
const EVERY := 0.06

var closable := false          # Esc or B shuts it
var music := false             # a slider for the music in matches as well, on the pause screen
var _rows: Array = []
var row := 0                  # -1 until one is picked: whoever pauses is often still running
var _pressed := false          # a key since it opened, rather than one held down from before
var _bars: Array[HSlider] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _reset := Button.new()
var _feel := Button.new()
var _stick := Vector2i.ZERO
var _push := Vector2i.ZERO     # what a pad is holding
var _wait := 0.0

func _init(can_close := false) -> void: closable = can_close

func _ready() -> void:
	# A stick that is already over counts only once it has been let go.
	for pad in Input.get_connected_joypads():
		for a in 2:
			var v := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X if a == 0 else JOY_AXIS_LEFT_Y)
			if absf(v) >= 0.55: _stick[a] = int(signf(v))
	theme = load(Content.asset("res://content/ui/theme.tres"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var title := Label.new()
	title.text = "Movement and bullets"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	_rows = Tweaks.ROWS + ([["music", "Music"]] if music else [])
	for i in _rows.size():
		var song: bool = _rows[i][0] == "music"
		var name_ := _label(210, HORIZONTAL_ALIGNMENT_RIGHT)
		name_.text = _rows[i][1]
		var bar := HSlider.new()
		bar.min_value = 0.0 if song else Tweaks.LOW
		bar.max_value = 1.0 if song else Tweaks.HIGH
		bar.step = Music.STEP if song else Tweaks.STEP
		bar.focus_mode = FOCUS_NONE
		bar.custom_minimum_size = Vector2(WIDE, 40)
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		_paint(bar)
		var value := _label(250, HORIZONTAL_ALIGNMENT_LEFT)
		for n in [name_, bar, value]: grid.add_child(n)
		_names.append(name_)
		_bars.append(bar)
		_values.append(value)
		bar.value = Music.volume("match") if song else Tweaks.values()[_rows[i][0]]
		bar.value_changed.connect(func(x):
			row = i
			if song: Music.put("match", x)
			else: Tweaks.put(_rows[i][0], x)
			_tell())
	_feel.focus_mode = FOCUS_NONE
	_feel.size_flags_horizontal = SIZE_SHRINK_CENTER
	_feel.pressed.connect(_swap)
	v.add_child(_feel)
	_reset.text = "Back to normal"
	_reset.focus_mode = FOCUS_NONE
	_reset.size_flags_horizontal = SIZE_SHRINK_CENTER
	_reset.pressed.connect(_clear)
	v.add_child(_reset)
	var help := Label.new()
	help.text = "Drag, or up and down to choose and left and right to change" + (". Esc or B closes" if closable else "")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 20)
	help.modulate = Color("cdbad6")
	v.add_child(help)
	_show()

func _exit_tree() -> void: Tweaks.save()

func _label(width: float, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.custom_minimum_size.x = width
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", 26)
	return l

## A flat pixel bar with a square handle.
func _paint(bar: HSlider) -> void:
	for part in [["slider", Color("3b2a6e")], ["grabber_area", Style.PINK], ["grabber_area_highlight", Style.PINK]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		bar.add_theme_stylebox_override(part[0], box)
	for part in [["grabber", Style.LIGHT], ["grabber_highlight", Style.CYAN]]:
		var img := Image.create(18, 34, false, Image.FORMAT_RGBA8)
		img.fill(Style.INK)
		img.fill_rect(Rect2i(3, 3, 12, 28), part[1])
		bar.add_theme_icon_override(part[0], ImageTexture.create_from_image(img))

func _clear() -> void:
	Tweaks.reset()
	for i in Tweaks.ROWS.size(): _bars[i].set_value_no_signal(1.0)
	_tell()

func _press() -> void:
	if row == _bars.size(): _swap()
	else: _clear()

func _swap() -> void:
	row = _bars.size()
	Tweaks.swap_feel()
	_tell()

func _tell() -> void:
	_show()
	changed.emit()

func _show() -> void:
	for i in _bars.size():
		var id: String = _rows[i][0]
		_values[i].text = Music.shown("match") if id == "music" else "%d%%   %s" % [roundi(Tweaks.values()[id] * 100.0), Tweaks.shown(id)]
		for l in [_names[i], _values[i]]: l.modulate = Content.accent() if i == row else Color("e8ddff")
	_feel.text = "Movement feel     ◀ %s ▶" % Tweaks.FEELS[Tweaks.values().feel]
	_feel.modulate = Content.accent() if row == _bars.size() else Color("e8ddff")
	_reset.modulate = Content.accent() if row == _bars.size() + 1 else Color("e8ddff")

func _go(d: Vector2i) -> void:
	if d.y != 0: row = posmod(row + d.y, _bars.size() + 2) if row >= 0 or d.y > 0 else _bars.size() + 1
	elif row < 0: return
	elif d.x != 0 and row < _bars.size(): _bars[row].value += d.x * _bars[row].step
	elif d.x != 0 and row == _bars.size(): _swap()
	_show()

func _process(dt: float) -> void:
	if _push == Vector2i.ZERO: return
	_wait -= dt
	if _wait <= 0.0:
		_wait = EVERY if _push.x != 0 else 0.2
		_go(_push)

func _hold(d: Vector2i) -> void:
	_push = d
	_wait = AGAIN
	if d != Vector2i.ZERO: _go(d)

func _input(ev: InputEvent) -> void:
	var used := true
	if ev is InputEventKey and ev.pressed and ev.echo and not _pressed: pass
	elif ev is InputEventKey and ev.pressed:
		_pressed = true
		match ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode:
			KEY_LEFT, KEY_A: _go(Vector2i.LEFT)
			KEY_RIGHT, KEY_D: _go(Vector2i.RIGHT)
			KEY_UP, KEY_W: _go(Vector2i.UP)
			KEY_DOWN, KEY_S: _go(Vector2i.DOWN)
			KEY_ENTER, KEY_SPACE:
				used = row >= _bars.size()
				if used and not ev.echo: _press()
			KEY_ESCAPE:
				used = closable
				if used: closed.emit()
			_: used = false
	elif ev is InputEventJoypadButton:
		var way: Vector2i = {JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT, JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN}.get(ev.button_index, Vector2i.ZERO)
		if way != Vector2i.ZERO: _hold(way if ev.pressed else Vector2i.ZERO)
		elif ev.pressed and ev.button_index == JOY_BUTTON_A and row >= _bars.size(): _press()
		elif ev.pressed and ev.button_index == JOY_BUTTON_B and closable: closed.emit()
		else: used = false
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var to := 0 if absf(ev.axis_value) < 0.55 else int(signf(ev.axis_value))
		var was := _stick
		if ev.axis == JOY_AXIS_LEFT_X: _stick.x = to
		else: _stick.y = to
		if _stick != was: _hold(Vector2i(0, _stick.y) if _stick.y != 0 else Vector2i(_stick.x, 0))
	else: used = false
	if used and is_inside_tree(): get_viewport().set_input_as_handled()
