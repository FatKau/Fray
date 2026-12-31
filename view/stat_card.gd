class_name StatCard extends Control
## The Armory readout: a class and its numbers, with bars that slide to the new values.
const SIZE := Vector2(380, 326)
## [label, stat, what one bar is worth]. Ten slots, so 100 health is ten bars and 2 shots are two.
const ROWS := [["Health", "max_hp", 10.0], ["Damage", "damage", 10.0], ["Move speed", "speed", 100.0],
	["Shots", "ammo", 1.0], ["Reload", "reload", 1.0], ["Size", "size", 0.1]]
var _title := ""
var _blurb := ""
var dev: LocalInput              # whose card this is, so it can name their buttons
var _stats := {}
var _bars := {}
var _glass := ColorRect.new()
var _ink := Control.new()

func _ready() -> void:
	size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	_glass.size = SIZE
	_glass.mouse_filter = MOUSE_FILTER_IGNORE
	_glass.material = ShaderMaterial.new()
	_glass.material.shader = load("res://shaders/holo_panel.gdshader")
	_glass.material.set_shader_parameter("size", SIZE)
	add_child(_glass)
	_ink.draw.connect(_draw_ink)
	add_child(_ink)
	modulate.a = 0.0

func show_fighter(f: SimFighter) -> void:
	var c: Dictionary = Content.classes()[f.class_id]
	_title = c.name
	_blurb = "%s. %s" % [c.role, Prompts.blurb(c.blurb, dev)]
	_stats = f.stats

func _process(dt: float) -> void:
	for r in ROWS:
		if _stats.has(r[1]): _bars[r[1]] = lerpf(_bars.get(r[1], 0.0), _stats[r[1]] / r[2], 1.0 - exp(-10.0 * dt))
	_ink.queue_redraw()

func _text(s: String, at: Vector2, size_: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	_ink.draw_string(get_theme_font("font", "Label"), at, s, align, width, size_, c)

func _draw_ink() -> void:
	if _stats.is_empty(): return
	_text(_title.to_upper(), Vector2(22, 44), 34, Color.WHITE)
	_text(_blurb, Vector2(22, 72), 17, Content.accent(), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 44)
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := 108.0 + i * 36.0
		var v: float = _stats[r[1]]
		_text(r[0], Vector2(22, y), 19, Color("c6b6ff"))
		var units: float = _bars.get(r[1], 0.0)
		# Past ten the slots narrow to make room.
		var slots := maxi(10, ceili(units - 0.05))
		var pitch := 168.0 / slots
		for k in slots:
			var col := Color("2ee6ff").lerp(Color("ff4fd8"), k / (slots - 1.0))
			var box := Rect2(146 + k * pitch, y - 14, pitch - 3.0, 16)
			_ink.draw_rect(box, Color(col, 0.16))
			# A part of a bar is drawn as part of one.
			box.size.x *= clampf(units - k, 0.0, 1.0)
			if box.size.x > 0.3: _ink.draw_rect(box, col)
		var shown := "%.1fs" % v if r[1] == "reload" else "%d%%" % roundi(v * 100.0) if r[1] == "size" else str(roundi(snappedf(v, 10.0))) if r[1] == "speed" else str(roundi(v))
		_text(shown, Vector2(316, y), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 44)
