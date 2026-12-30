extends Control
## Run tools/art_bench.tscn (F6 in Godot) to see every skin, state, wear level, colour and effect.
const STATES := ["idle", "run", "jump", "fall", "wall", "block", "hurt", "win"]
const EFFECTS := ["hit", "explode", "burst", "chain", "land", "jump", "shoot", "shot_wall", "reflect", "heal", "pickup", "pickup_spawn", "fall"]
var state := "idle"
var dye: Color = Content.COLOURS[0]
var wear := 0.0
var flash := 0.0
var shield := 0.0
var fighters := []
var fx := FxHub.new()
var world := Node2D.new()

func _ready() -> void:
	theme = load("res://content/ui/theme.tres")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.material = ShaderMaterial.new()
	bg.material.shader = load("res://shaders/backdrop.gdshader")
	add_child(bg)
	add_child(world)
	var ids := Content.classes().keys()
	for i in ids.size():
		var f := FighterView.new()
		world.add_child(f)
		f.setup(ids[i], dye, ids[i])
		f.position = Vector2(640 + i * 340, 380)
		f.scale = Vector2(2.4, 2.4)
		fighters.append(f)
	world.add_child(fx)
	var col := VBoxContainer.new()
	col.position = Vector2(30, 30)
	col.custom_minimum_size.x = 340
	add_child(col)
	_row(col, "State", STATES, func(s): state = s)
	_row(col, "Effect", EFFECTS, play)
	_slider(col, "Wear", func(v): wear = v)
	_slider(col, "Hit flash", func(v): flash = v)
	_slider(col, "Shield", func(v): shield = v)
	var pick := ColorPickerButton.new()
	pick.color = dye
	pick.custom_minimum_size = Vector2(320, 44)
	pick.color_changed.connect(func(c): dye = c)
	col.add_child(pick)
	for c in Content.COLOURS:
		var b := Button.new()
		b.text = Content.COLOUR_NAMES[Content.COLOURS.find(c)]
		b.pressed.connect(func(): dye = c; pick.color = c)
		col.add_child(b)
	var cards := HBoxContainer.new()
	cards.position = Vector2(480, 820)
	add_child(cards)
	for i in 3:
		var c: PatchCard = load("res://content/ui/card.tscn").instantiate()
		cards.add_child(c)
		c.show_card(Content.patches().keys()[i * 9], i == 1)

func _row(on: Node, title: String, items: Array, f: Callable) -> void:
	var l := Label.new()
	l.text = title
	on.add_child(l)
	var g := GridContainer.new()
	g.columns = 3
	on.add_child(g)
	for i in items:
		var b := Button.new()
		b.text = i
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(f.bind(i))
		g.add_child(b)

func _slider(on: Node, title: String, f: Callable) -> void:
	var l := Label.new()
	l.text = title
	on.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.01
	s.value_changed.connect(f)
	on.add_child(s)

func play(type: String) -> void:
	for f in fighters:
		fx.play({"type": type, "pos": f.position, "dir": Vector2.RIGHT, "radius": 140.0, "to": f.position + Vector2(300, -60), "speed": 900.0}, dye)
		if type == "burst": Burst.spawn(fx, f.skin.body, Vector2.RIGHT)

func _process(dt: float) -> void:
	for f in fighters:
		f.skin.set_dye(dye)
		f.skin.set_wear(wear)
		f.skin.set_flash(flash)
		f.set_shield(1.0 if state == "block" else shield)
		f.skin.animate(state, Vector2(500 if state == "run" else 0, 0), Vector2(0.94, 0.34), dt)
