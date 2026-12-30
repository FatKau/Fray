class_name FighterSkin extends Node2D
## Root script for every class skin. Origin is the centre of the 60 x 72 hitbox.
## Finds children by name; any of them may be missing: Body (with Face inside), FootL, FootR, Weapon.
## If an AnimationPlayer has idle, run, jump, fall, wall, block, hurt or win, that plays for the matching state.
@export var trim := Color("fff2d9")
@export var procedural_strength := 1.0

@onready var body: Sprite2D = get_node_or_null("Body")
@onready var face: Sprite2D = get_node_or_null("Body/Face")
@onready var feet: Array = [get_node_or_null("FootL"), get_node_or_null("FootR")]
@onready var weapon: Sprite2D = get_node_or_null("Weapon")
@onready var anim: AnimationPlayer = get_node_or_null("AnimationPlayer")
var wall_side := 0       # set while touching a wall
var slipping := false    # the grip is about to run out
var kind := ""           # class id: each squats its own way
var _low := 0.0          # how far down the squat is, eased
var _mats: Array[ShaderMaterial] = []
var _rest := {}
var _t := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _kick := 0.0
var _mods: Array[Sprite2D] = []
@onready var tails: Array = [get_node_or_null("Body/TailA"), get_node_or_null("Body/TailB")]
var _swing := [-0.5, -0.9]
var _views := []               # [body, lights, face] from side on to head on, if the art has them
var _turn := 1.0               # follows aim.x, so turning passes through the views in between
var _tilt := 0.0

func _ready() -> void:
	for n in [body, feet[0], feet[1], get_node_or_null("Body/TailA"), get_node_or_null("Body/TailB")]:
		if n != null and n.material is ShaderMaterial:
			n.material = n.material.duplicate()
			_mats.append(n.material)
	for n in [body, face, feet[0], feet[1], weapon]:
		if n != null: _rest[n] = n.transform
	_param("trim", trim)
	_find_views()

## Turning views are body_34.png, trim_34.png, face_34.png and the same for "front", beside body.png.
func _find_views() -> void:
	if body == null or face == null or body.texture == null: return
	var dir := body.texture.resource_path.get_base_dir() + "/"
	if not ResourceLoader.exists(dir + "body_front.png"): return
	if body.material is ShaderMaterial: body.material.set_shader_parameter("form_light", 1.0)
	_views = [[body.texture, load(dir + "trim.png"), face.texture]]
	for s in ["34", "front"]:
		_views.append([load(dir + "body_%s.png" % s), load(dir + "trim_%s.png" % s), load(dir + "face_%s.png" % s)])

## Swaps in the view for where we are looking. Returns true when facing left.
func _turn_to(aim: Vector2, dt: float) -> bool:
	_turn = move_toward(_turn, aim.x, dt * 9.0)
	var side := absf(_turn)
	var v: Array = _views[0 if side > 0.75 else 1 if side > 0.35 else 2]
	body.texture = v[0]
	if body.material is ShaderMaterial:
		body.material.set_shader_parameter("trim_map", v[1])
		body.material.set_shader_parameter("mirrored", _turn < 0.0)
	face.texture = v[2]
	# The nose lifts and drops with the aim.
	_tilt = aim.y * 0.3 * side * signf(_turn)
	return _turn < 0.0

func _param(p: String, v: Variant) -> void:
	for m in _mats: m.set_shader_parameter(p, v)

func set_dye(c: Color) -> void: _param("dye", c)
func set_wear(w: float) -> void: _param("wear", w)
func set_flash(v: float) -> void: _param("flash", v)
func kick() -> void: _kick = 1.0
## Puts an unlockable skin on. It repaints what the character already has: bands, body or eyes.
func dress(id: String) -> void:
	var s: Dictionary = Achievements.skins().get(id, {})
	_param("skin_trim", Color(s.trim) if s.has("trim") else Color(0, 0, 0, 0))
	_param("skin_body", Color(s.body) if s.has("body") else Color(0, 0, 0, 0))
	_param("skin_cycle", 1.0 if s.get("cycle", false) else 0.0)
	if face == null: return
	var eyes: ShaderMaterial = null
	if s.has("eyes"):
		eyes = ShaderMaterial.new()
		eyes.shader = load("res://shaders/eyes.gdshader")
		eyes.set_shader_parameter("colour", Color(s.eyes))
	face.material = eyes

## Bolts on the theme's attachment for each patch that has one (themes/<name>/mods.json).
func equip(cards: Array) -> void:
	for n in _mods: n.queue_free()
	_mods.clear()
	var dir := "res://themes/%s/" % Content.theme
	if Content.theme == "" or not FileAccess.file_exists(dir + "mods.json"): return
	var table := Content.json(dir + "mods.json")
	var seen := {}
	for id in cards:
		if seen.has(id) or not table.has(id): continue
		seen[id] = true
		var m: Dictionary = table[id]
		var on: Sprite2D = weapon if m.on == "gun" else face if m.on == "face" else body
		if on == null: continue
		var s := Sprite2D.new()
		s.texture = load(dir + "mods/" + m.art + ".svg")
		s.show_behind_parent = m.on == "back"
		if m.on == "gun":
			s.position = on.offset
			s.set_meta("gun", true)
		on.add_child(s)
		_mods.append(s)

## Positive squashes flat, negative stretches tall.
func squash(v: float) -> void: _squash_v += v * 14.0

func animate(state: String, vel: Vector2, aim: Vector2, dt: float) -> void:
	_t += dt
	_squash_v += (-_squash * 420.0 - _squash_v * 20.0) * dt
	_squash = clampf(_squash + _squash_v * dt, -0.35, 0.35)
	_kick = move_toward(_kick, 0.0, dt * 9.0)
	var left := aim.x < 0.0
	if weapon != null:
		weapon.rotation = aim.angle()
		weapon.flip_v = left
		weapon.position = _rest[weapon].origin + aim * (18.0 - _kick * 14.0)
	var turned := left
	if not _views.is_empty(): turned = _turn_to(aim, dt)
	if body != null: body.flip_h = turned
	for m in _mods:
		if m.has_meta("gun"): m.flip_v = left
		else: m.flip_h = turned
	if face != null:
		face.flip_h = turned
		face.position = _rest[face].origin + aim * Vector2(12, 8)
	_low = lerpf(_low, 1.0 if state == "squat" else 0.0, 1.0 - exp(-18.0 * dt))
	if weapon != null: weapon.position.y += 14.0 * _low
	_fly_tails(vel, aim, dt)
	if anim != null and anim.has_animation(state):
		if anim.current_animation != state: anim.play(state)
		return
	if anim != null and anim.is_playing(): anim.stop()
	_procedural(state, vel, -1.0 if turned else 1.0)

## Each character squats in their own way.
func _squat(facing: float) -> Dictionary:
	match kind:
		# Stone does not bend: the bust settles with a thud and tips forward.
		"duffel": return {"scale": Vector2(1.06, 0.88), "drop": 15.0, "lean": 0.16 * facing, "spread": 5.0}
		# A low ninja stance: coiled, leaning in, feet wide.
		"pincushion": return {"scale": Vector2(1.08, 0.66), "drop": 19.0, "lean": 0.3 * facing, "spread": 13.0}
		# The dolphin lies down along its belly, nose out.
		"mitten": return {"scale": Vector2(1.24, 0.62), "drop": 22.0, "lean": 0.5 * facing, "spread": 7.0}
		# The fox curls up small and breathes.
		"cosy": return {"scale": Vector2(1.14 + sin(_t * 3.0) * 0.02, 0.68 - sin(_t * 3.0) * 0.02), "drop": 18.0, "lean": -0.08 * facing, "spread": -5.0}
	return {"scale": Vector2(1.1, 0.7), "drop": 16.0, "lean": 0.0, "spread": 6.0}

## Loose headband ends. They droop when still, stream out when running, lift when falling,
## and shift with the head as it looks up or down.
func _fly_tails(vel: Vector2, aim: Vector2, dt: float) -> void:
	var face_ := -1.0 if aim.x < 0.0 else 1.0
	var run := clampf(absf(vel.x) / 600.0, 0.0, 1.0)
	for i in 2:
		var t: Sprite2D = tails[i]
		if t == null: continue
		# Angles are upwards from straight back. Looking up tips the head, so the ends hang lower.
		var want := lerpf([-0.45, -1.0][i], [0.2, -0.2][i], run)
		want += aim.y * 0.7 + clampf(vel.y / 1100.0, -0.6, 1.1)
		var flap := sin(_t * (5.0 + run * 14.0) + i * 2.1) * (0.07 + run * 0.2)
		_swing[i] = lerpf(_swing[i], clampf(want, -1.4, 1.3), 1.0 - exp(-10.0 * dt))
		# The sheet is 32 art pixels, 4 texels each, with the knot at (28, 16).
		t.flip_h = face_ < 0.0
		t.offset = Vector2(-48.0 * face_, 0)
		t.position = Vector2(-44.0 * face_, -44.0 + i * 6.0 - aim.y * 8.0)
		t.rotation = (_swing[i] + flap) * face_

func _procedural(state: String, vel: Vector2, facing: float) -> void:
	var k := procedural_strength
	var s := _squash
	var hop := 0.0
	var step := _t * 17.0
	var spread := 0.0
	match state:
		"idle": s += sin(_t * 3.2) * 0.025
		"run": hop = absf(sin(step)) * 5.0
		"jump": s -= 0.09
		"fall": s -= 0.06; spread = 4.0
		"wall":
			s -= 0.05
			if slipping: hop = sin(_t * 70.0) * 2.0
		"block": s += 0.1
		"hurt": s += sin(_t * 60.0) * 0.06
		"win": hop = absf(sin(_t * 8.0)) * 22.0; s += cos(_t * 16.0) * 0.06
	if body != null:
		var r: Transform2D = _rest[body]
		var q := _squat(facing)
		body.scale = r.get_scale() * Vector2(1.0 + s * k, 1.0 - s * k) * Vector2.ONE.lerp(q.scale, _low)
		body.position = r.origin + Vector2(0, s * 30.0 - hop) * k + Vector2(0, q.drop) * _low
		body.rotation = clampf(vel.x / 5200.0, -0.2, 0.2) * k + _tilt + q.lean * _low
	for i in 2:
		var f: Sprite2D = feet[i]
		if f == null: continue
		var o: Vector2 = _rest[f].origin
		var ph := step + i * PI
		if state == "run": o += Vector2(cos(ph) * 13.0 * signf(vel.x), minf(0.0, sin(ph)) * 11.0)
		elif state == "win": o.y -= hop
		elif state == "wall": o = Vector2(wall_side * 24.0, o.y - 4.0 - i * 20.0)
		o.x += spread * (i * 2 - 1)
		if state in ["jump", "fall"]: o.y += 4.0
		o.x += _squat(facing).spread * (i * 2 - 1) * _low
		# Toes point where you are aiming, even while backing away.
		f.flip_h = facing < 0.0
		f.position = o
