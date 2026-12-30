class_name FighterView extends Node2D
var skin: FighterSkin
var colour := Color.WHITE
var title := ""
var _shield: ColorRect
var _amount := 0.0
var _state: SimFighter
var _worn: Array = []
var _over: Node2D

func setup(class_id: String, c: Color, name_: String, extra := "") -> void:
	colour = c
	title = name_
	skin = load(Content.asset("res://content/classes/%s/skin.tscn" % class_id)).instantiate()
	add_child(skin)
	skin.kind = class_id
	skin.set_dye(c)
	skin.dress(extra)
	_shield = ColorRect.new()
	_shield.size = Vector2(130, 130)
	_shield.position = -_shield.size * 0.5
	_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield.material = ShaderMaterial.new()
	_shield.material.shader = load(Content.asset("res://shaders/shield.gdshader"))
	_shield.material.set_shader_parameter("style", {"mitten": 1, "pincushion": 2, "duffel": 3, "cosy": 4}.get(class_id, 0))
	add_child(_shield)
	_over = Node2D.new()
	_over.draw.connect(_draw_over)
	add_child(_over)
	set_shield(0.0)

func set_shield(v: float) -> void:
	_shield.visible = v > 0.01
	_shield.material.set_shader_parameter("amount", v)

static func state_of(f: SimFighter, won: bool) -> String:
	if won: return "win"
	if f.block_t > 0: return "block"
	if f.hurt_t > 0: return "hurt"
	if f.hanging: return "wall"
	if not f.grounded: return "jump" if f.vel.y < 0.0 else "fall"
	if f.crouch: return "squat"
	return "run" if absf(f.vel.x) > 60.0 else "idle"

func sync(f: SimFighter, dt: float, won: bool) -> void:
	_state = f
	visible = f.alive
	if f.cards != _worn:
		_worn = f.cards.duplicate()
		skin.equip(_worn)
	if not f.alive: return
	skin.scale = Vector2.ONE * f.stats.size
	_shield.scale = skin.scale
	_shield.pivot_offset = _shield.size * 0.5
	skin.set_wear(clampf(1.0 - f.hp / f.stats.max_hp, 0.0, 1.0))
	skin.set_flash(clampf(f.hurt_t / 12.0, 0.0, 1.0) * 0.75)
	skin.wall_side = f.wall
	skin.slipping = f.grip < 30
	skin.animate(state_of(f, won), f.vel, f.aim, dt)
	_amount = move_toward(_amount, 1.0 if f.block_t > 0 else 0.0, dt * 10.0)
	set_shield(_amount)
	var tint := Color.WHITE
	if f.burn_t > 0: tint = Color(1.25, 0.75, 0.6)
	elif f.poison_t > 0: tint = Color(0.7, 1.2, 0.7)
	elif f.slow_t > 0: tint = Color(0.75, 0.9, 1.2)
	skin.modulate = tint
	_over.queue_redraw()

func _draw_over() -> void:
	if _state == null: return
	var f := _state
	var y := -f.half.y - 40.0
	var font := ThemeDB.fallback_font
	_over.draw_string_outline(font, Vector2(-90, y - 10), title, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, 8, Color("1d1226"))
	_over.draw_string(font, Vector2(-90, y - 10), title, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, colour.lightened(0.35))
	_over.draw_rect(Rect2(-40, y, 80, 11), Color("1d1226"))
	_over.draw_rect(Rect2(-38, y + 2, 76 * f.hp / f.stats.max_hp, 7), colour)
	if f.shield > 0.0: _over.draw_rect(Rect2(-38, y - 4, 76 * minf(1, f.shield / Tuning.PICKUP_SHIELD), 4), Color("bcd8f5"))
	var n := int(f.stats.ammo)
	var gap := minf(12.0, 76.0 / n)
	for i in n:
		_over.draw_circle(Vector2((i - (n - 1) * 0.5) * gap, y + 24), minf(4.0, gap * 0.4),
			Color("fff2de") if i < f.ammo else Color("1d122699"))
	# Block ready: a thin line that fills as it recharges.
	var ready_: float = 1.0 - f.block_cd / (60.0 * maxf(0.8, f.stats.block_cd))
	_over.draw_rect(Rect2(-38, y + 12, 76 * ready_, 4), Color("bcd8f5") if ready_ >= 1.0 else Color("bcd8f577"))
	var bx := 50.0
	for k in f.buffs:
		if f.buffs[k] > 0:
			_over.draw_texture_rect(load(Content.asset("res://content/pickups/%s.png" % k)), Rect2(bx, y - 8, 26, 26), false)
			bx += 28.0
