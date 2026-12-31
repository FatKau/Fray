class_name PatchCard extends PanelContainer
## Fills nodes named Title, Text, Icon and Sheen, wherever they sit in the scene.
const TYPE_COLOURS := {"power": Color("d2583f"), "tough": Color("5b8a4a"), "quick": Color("d99a1c"),
	"trick": Color("3d88a8"), "swarm": Color("7f5fc4"), "support": Color("cf6c93")}

const RARITY := {"common": ["COMMON", Color("9aa0a6"), 1], "uncommon": ["UNCOMMON", Color("3ddc6e"), 2], "rare": ["RARE", Color("3d8bff"), 3],
	"mythical": ["MYTHICAL", Color("b04dff"), 4], "legendary": ["LEGENDARY", Color("ffd21f"), 5]}

var _low := false

## Tall, with a big picture, for a duel's full screen; otherwise low enough for five to fit in a column.
func shape(tall: bool) -> void:
	var icon: Control = find_child("Icon")
	var title: Label = find_child("Title")
	if tall:
		custom_minimum_size = Vector2(338, 440)
		var rows := icon.get_parent().get_parent()
		icon.reparent(rows)
		rows.move_child(icon, 0)
		icon.custom_minimum_size = Vector2(150, 150)
		rows.add_theme_constant_override("separation", 14)
		for n in ["Title", "Rarity", "Text", "Link"]:
			var l: Label = find_child(n)
			if l != null: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	custom_minimum_size = Vector2(400, 100)
	icon.custom_minimum_size = Vector2(38, 38)
	title.add_theme_font_size_override("font_size", 24)
	# The rarity joins the title's line, as diamonds only.
	var rare: Label = find_child("Rarity")
	rare.reparent(icon.get_parent())
	rare.add_theme_font_size_override("font_size", 15)
	_low = true
	find_child("Rows").add_theme_constant_override("separation", 0)
	for n in ["Text", "Link"]:
		var l: Label = find_child(n)
		if l != null: l.add_theme_font_size_override("font_size", 18)

## works_with: names of things this player already has that combine with the patch.
func show_card(id: String, selected: bool, owned := 0, works_with := []) -> void:
	var c: Dictionary = Content.patches()[id]
	var rare: Array = RARITY[c.get("rarity", "common")]
	var tint: Color = rare[1]
	var rank: int = rare[2]
	_fill("Rarity", "◆".repeat(rank) + "◇".repeat(5 - rank) + ("" if _low else "  " + rare[0]))
	var tag: Label = find_child("Rarity")
	if tag != null: tag.add_theme_color_override("font_color", tint if Content.theme != "" else tint.darkened(0.45))
	_fill("Title", c.name + ("  x%d" % (owned + 1) if owned > 0 else ""))
	_fill("Text", c.text)
	var link: Label = find_child("Link")
	if link != null:
		link.visible = works_with.size() > 0
		link.text = "Works with " + ", ".join(works_with)
	var icon: TextureRect = find_child("Icon")
	if icon != null:
		icon.texture = Content.icon(id)
		if icon.texture == null: icon.texture = load(Content.asset("res://content/fx/shot.png"))
		icon.modulate = TYPE_COLOURS.get(c.type, Color.GRAY) if icon.texture.resource_path.ends_with("shot.png") else Color.WHITE
	var sheen: CanvasItem = find_child("Sheen")
	if sheen != null:
		# Epic and legendary cards shine even when the cursor is elsewhere.
		sheen.visible = selected or rank >= 4
		sheen.material = sheen.material.duplicate()
		sheen.material.set_shader_parameter("strength", [0.15, 0.22, 0.35, 0.6, 0.9][rank - 1])
	var box := get_theme_stylebox("panel", "CardPanel").duplicate()
	if box is StyleBoxFlat:
		box.border_color = tint if selected else tint.lerp(box.bg_color, 0.25)
		box.set_border_width_all([3, 3, 4, 5, 6][rank - 1] + (3 if selected else 0))
		box.shadow_color = Color(tint, 0.55)
		box.shadow_size = [0, 4, 8, 16, 26][rank - 1] + (6 if selected else 0)
	add_theme_stylebox_override("panel", box)
	self_modulate = Color.WHITE
	modulate = Color.WHITE if selected else Color(0.78, 0.76, 0.86)

func _fill(label: String, text: String) -> void:
	var n: Label = find_child(label)
	if n != null: n.text = text
