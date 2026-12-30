extends SceneTree
## Builds the starter skin scenes, card scene and UI theme. Never overwrites existing ones.
func _init() -> void:
	for id in Content.classes(): skin(id)
	theme()
	card()
	quit()

func save(root: Node, path: String) -> void:
	for n in root.find_children("*", "", true, false): n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print(path, " ", ResourceSaver.save(ps, path))
	root.free()

func skin(id: String) -> void:
	var dir := "res://content/classes/%s/" % id
	if FileAccess.file_exists(dir + "skin.tscn"): return
	var root := Node2D.new()
	root.name = id.capitalize()
	root.set_script(load("res://content/classes/skin.gd"))
	for side in [-1, 1]:
		var f := sprite("FootL" if side < 0 else "FootR", "res://content/classes/foot.png", Vector2(side * 15, 29))
		f.material = felt(null, null)
		root.add_child(f)
	var b := sprite("Body", dir + "body.png", Vector2(0, -3))
	b.material = felt(load(dir + "trim.png"), load(dir + "wear.png"))
	root.add_child(b)
	var face := sprite("Face", dir + "face.png", Vector2.ZERO)
	face.scale = Vector2.ONE
	b.add_child(face)
	var w := sprite("Weapon", "res://content/classes/weapon.png", Vector2(0, 10))
	w.offset = Vector2(34, 0)
	root.add_child(w)
	save(root, dir + "skin.tscn")

func sprite(label: String, tex: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = label
	s.texture = load(tex)
	s.scale = Vector2(0.5, 0.5)
	s.position = at
	return s

func felt(trim: Texture2D, wear: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/felt.gdshader")
	if trim != null: m.set_shader_parameter("trim_map", trim)
	if wear != null: m.set_shader_parameter("wear_map", wear)
	return m

func panel(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(18)
	return s

func theme() -> void:
	var path := "res://content/ui/theme.tres"
	if FileAccess.file_exists(path): return
	var t := Theme.new()
	t.default_font_size = 26
	t.set_color("font_color", "Label", Color("fff2de"))
	t.set_stylebox("panel", "PanelContainer", panel(Color("33223fe8"), Color("6d5484"), 3))
	for v in [["Title", 88], ["Heading", 40], ["Small", 21]]:
		t.set_type_variation(v[0], "Label")
		t.set_font_size("font_size", v[0], v[1])
	t.set_color("font_color", "Small", Color("cdbad6"))
	t.set_color("font_outline_color", "Title", Color("1d1226"))
	t.set_constant("outline_size", "Title", 18)
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", panel(Color("f6e9d2"), Color("c9ab86"), 4))
	t.set_type_variation("CardTitle", "Label")
	t.set_font_size("font_size", "CardTitle", 30)
	t.set_color("font_color", "CardTitle", Color("3a2440"))
	t.set_type_variation("CardText", "Label")
	t.set_font_size("font_size", "CardText", 23)
	t.set_color("font_color", "CardText", Color("5a4460"))
	print(path, " ", ResourceSaver.save(t, path))

func card() -> void:
	var path := "res://content/ui/card.tscn"
	if FileAccess.file_exists(path): return
	var root := PanelContainer.new()
	root.name = "Card"
	root.theme_type_variation = "CardPanel"
	root.custom_minimum_size = Vector2(400, 190)
	root.set_script(load("res://content/ui/card.gd"))
	var v := VBoxContainer.new()
	v.name = "Rows"
	root.add_child(v)
	var h := HBoxContainer.new()
	h.name = "Top"
	v.add_child(h)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	for row in [["Title", "CardTitle", h], ["Text", "CardText", v]]:
		var l := Label.new()
		l.name = row[0]
		l.theme_type_variation = row[1]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row[2].add_child(l)
	var sheen := ColorRect.new()
	sheen.name = "Sheen"
	sheen.material = ShaderMaterial.new()
	sheen.material.shader = load("res://shaders/card_sheen.gdshader")
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sheen)
	save(root, path)
