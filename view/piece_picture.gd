class_name PiecePicture extends Control
## A picture of a piece, made to fit.
var _piece: PiecePreview

func _init(kind: String, least: Vector2, like: Arena = null, link := "a") -> void:
	custom_minimum_size = least
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_piece = PiecePreview.new(kind, like, link)
	add_child(_piece)
	resized.connect(_fit)

func _fit() -> void:
	var r := _piece.extent().grow(6.0)
	var k := minf(minf(size.x / r.size.x, size.y / r.size.y), 1.0)
	_piece.scale = Vector2.ONE * k
	_piece._marks.queue_redraw()
	_piece.position = size * 0.5 - r.get_center() * k
