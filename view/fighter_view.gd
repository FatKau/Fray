class_name FighterView extends Node2D
var skin: FighterSkin
var colour := Color.WHITE
var title := ""
var _shield: ColorRect
var _amount := 0.0
var _state: SimFighter
var _worn: Array = []
var _over: Node2D
var sea := false                 # under water: show how much breath is left

func setup(class_id: String, c: Color, name_: String, extra := "") -> void:
	colour = c
	title = name_
	skin = load(Content.asset("res://content/classes/%s/skin.tscn" % class_id)).instantiate()
	add_child(skin)
	skin.kind = class_id
	skin.set_dye(c)
	skin.dress(extra if Achievements.fits(extra, class_id) else "")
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

## Puts one of the lobby's locals in this fighter's place: their look, and none of the bars.
func become(who: String) -> void:
	skin.queue_free()
	skin = Folk.look(who)
	skin.gaze = 0.4
	add_child(skin)
	move_child(skin, 0)
	Folk.finish(skin, who)
	_over.visible = false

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
	return "run" if absf(f.vel.x) > 60.0 or f.grounded and absf(f.vel.y) > 60.0 else "idle"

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
	# Blinking: just rebooted, and cannot be hurt for a moment.
	if f.safe_t > 0 and f.safe_t / 6 % 2 == 0: tint.a = 0.45
	skin.modulate = tint
	_over.queue_redraw()

func _draw_over() -> void:
	if _state == null: return
	var f := _state
	# Grows as the camera pulls out, so it stays readable, and rises from the top of the head.
	_over.position.y = -f.half.y
	_over.scale = Vector2.ONE * clampf(0.85 / maxf(0.1, get_viewport().get_canvas_transform().get_scale().x), 1.0, 1.6)
	var y := -77.0 if sea else -62.0      # room for one more bar
	var font := ThemeDB.fallback_font
	_over.draw_string_outline(font, Vector2(-90, y - 10), title, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, 8, Color("1d1226"))
	_over.draw_string(font, Vector2(-90, y - 10), title, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, colour.lightened(0.35))
	_over.draw_rect(Rect2(-40, y, 80, 11), Color("1d1226"))
	_over.draw_rect(Rect2(-38, y + 2, 76 * f.hp / f.stats.max_hp, 7), colour)
	if sea: _draw_breath(f, y + 14.0)
	_draw_ammo(f, y + (28.0 if sea else 13.0))
	_draw_block(f, Vector2(-54, y + 5.5))
	# Power-ups in use: just the icon beside the health bar, with a line that runs down.
	var chips := []
	if f.shield > 0.0: chips.append(["shield", f.shield / Tuning.PICKUP_SHIELD])
	for k in f.buffs: if f.buffs[k] > 0: chips.append([k, f.buffs[k] / float(Tuning.BUFF_TIME)])
	for i in chips.size():
		var at := Vector2(48 + i * 32, y - 9)
		_over.draw_texture_rect(PickupView.icon(chips[i][0]), Rect2(at, Vector2(28, 28)), false)
		_over.draw_rect(Rect2(at + Vector2(2, 30), Vector2(24.0 * clampf(chips[i][1], 0.0, 1.0), 3)), PickupView.INFO[chips[i][0]][1])
	if f.borrowed != "":
		# A patch found on the map: it lasts all round, so its line stays full.
		var at := Vector2(48 + chips.size() * 32, y - 9)
		_over.draw_texture_rect(Content.icon(f.borrowed), Rect2(at, Vector2(28, 28)), false)
		_over.draw_rect(Rect2(at + Vector2(2, 30), Vector2(24, 3)), PickupView.INFO.gift[1])

## Breath: a bar the colour of air with a bubble beside it. It flashes when there is little left, and the whole frame does when it is gone.
func _draw_breath(f: SimFighter, y: float) -> void:
	var left := clampf(f.breath / Tuning.BREATH, 0.0, 1.0)
	var low := f.breath < Tuning.BREATH_LOW
	var blink: bool = low and Time.get_ticks_msec() / (110 if f.breath <= 0.0 else 190) % 2 == 0
	var c := Style.PINK if blink else Style.CYAN
	_over.draw_rect(Rect2(-40, y, 80, 12), c if low else Color(Style.CYAN, 0.55))
	_over.draw_rect(Rect2(-38, y + 2, 76, 8), Color("0b2440"))
	_over.draw_rect(Rect2(-38, y + 2, 76 * left, 8), Style.LIGHT if blink else c)
	_over.draw_rect(Rect2(-38, y + 3, 76 * left, 2), Color(Style.LIGHT, 0.8))
	var at := Vector2(-54, y + 7.0)
	_over.draw_circle(at, 9.0, Style.INK)
	_over.draw_arc(at, 6.5, 0, TAU, 20, c, 2.5)
	_over.draw_circle(at + Vector2(-2, -2.5), 1.8, Style.LIGHT)

const PALE := Color("bcd8f5")

## Shots left, and while reloading a thin line that fills across.
func _draw_ammo(f: SimFighter, y: float) -> void:
	var n := int(f.stats.ammo)
	if f.reload_t > 0 and f.ammo < n:
		var done: float = 1.0 - clampf(f.reload_t / (60.0 * f.stats.reload), 0.0, 1.0)
		_over.draw_rect(Rect2(-40, y, 80, 7), Color(Style.INK, 0.9))
		_over.draw_rect(Rect2(-38, y + 1.5, 76 * done, 4), PALE)
	if f.ammo <= 0: return
	var gap := minf(14.0, 80.0 / n)
	for i in n:
		var at := Vector2((i - (n - 1) * 0.5) * gap, y + 16)
		var r := Vector2(minf(4.0, gap * 0.36), 5.0)
		_over.draw_rect(Rect2(at - r, r * 2.0).grow(1.5), Style.INK)
		_over.draw_rect(Rect2(at - r, r * 2.0), Color("fff2de") if i < f.ammo else Color("5a4a72"))

## The shield: a white dot when it is ready. While it recharges it fills round like a clock, brightening as it goes.
func _draw_block(f: SimFighter, at: Vector2) -> void:
	var done: float = 1.0 - clampf(f.block_cd / (60.0 * maxf(0.8, f.stats.block_cd)), 0.0, 1.0)
	_over.draw_circle(at, 9.0, Style.INK if done >= 1.0 else Color(Style.INK, 0.6))
	if done >= 1.0:
		_over.draw_circle(at, 7.0, Color.WHITE)
		return
	if done < 0.02: return
	var pie := PackedVector2Array([at])
	for i in 25: pie.append(at + Vector2.UP.rotated(TAU * done * i / 24.0) * 7.0)
	_over.draw_colored_polygon(pie, Color(Color.WHITE, 0.3 + 0.45 * done))
