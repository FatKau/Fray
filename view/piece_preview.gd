class_name PiecePreview extends Node2D
## A piece that is not on the map yet, drawn just as it will look there. It follows the pointer until it is put down,
## and PiecePicture shows it in the lists of pieces.
var parts: Array[Node2D] = []
var outline := false
var _offsets: Array[Vector2] = []
var _marks := Node2D.new()

## like: the map whose textures the piece should wear, if any.
func _init(kind: String, like: Arena = null, link := "a") -> void:
	var home := Arena.new()        # blocks look for their map to know their texture
	if like != null:
		home.block_texture = like.block_texture
		home.ledge_texture = like.ledge_texture
	add_child(home)
	parts = LevelEditor.make_piece(kind, link)
	for n in parts:
		_offsets.append(n.position)
		home.add_child(n)
	add_child(_marks)
	_marks.draw.connect(_draw_marks)

## Moves it to where it would land if it were put down here.
func aim(at: Vector2) -> void:
	for i in parts.size(): parts[i].position = LevelEditor._snap(at + _offsets[i])
	_marks.queue_redraw()

func _draw_marks() -> void:
	for n in parts:
		LevelEditor.mark(_marks, n, maxf(5.0, 1.5 / scale.x))      # a small picture keeps its outline
		if outline: _marks.draw_rect(LevelEditor._box(n).grow(4.0), Color.WHITE, false, 3.0 / maxf(0.01, get_global_transform_with_canvas().get_scale().x))

## Everything it draws, which is more than the outline it is picked up by.
func extent() -> Rect2:
	var all := Rect2()
	for n in parts:
		var r := LevelEditor._box(n)
		if n is ArenaCrate and n.hung: r = r.merge(Rect2(r.get_center() - Vector2(0, SimCrate.peg_height(r.size)) - SimCrate.PEG * 0.5, SimCrate.PEG))
		elif n is ArenaBlock and n.one_way and not n.fades: r.size.y = maxf(r.size.y, clampf(r.size.x * 0.22, 34.0, 76.0))
		elif n is ArenaSpring: r = r.grow_side(SIDE_TOP, 50.0)
		elif n is ArenaSpawn: r = r.grow_individual(20.0, 32.0, 20.0, 0.0)
		all = r if n == parts[0] else all.merge(r)
	return all
