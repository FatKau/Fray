extends SceneTree
## Drives the level editor on a throwaway map: add, move, resize, copy, delete, undo, save, restore, test play.
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		printerr("FAIL: ", what)

## The preview adds nothing until it is put down, and the piece lands exactly where the preview was.
func shown_then_placed(e: LevelEditor, k: String) -> void:
	var had := e.map.get_child_count()
	e.start_placing(k)
	ok(e._ghost != null and e.map.get_child_count() == had, "%s is shown before it is added" % k)
	e._ghost.aim(Vector2(123, -77))
	var seen := e._ghost.parts.map(func(n): return n.position)
	e.place(Vector2(123, -77))
	var added := e.map.get_children().slice(had).map(func(n): return n.position)
	ok(e.placing == "" and e._ghost == null and added == seen, "%s lands where it was shown" % k)

func _init() -> void: run.call_deferred()

func run() -> void:
	var m = load("res://view/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.edit_level()
	await process_frame
	var e: LevelEditor = m.editor
	ok(e != null and e.map != null, "opens on a map")
	for p in Content.arena_paths():
		e.open(p)
		ok(e._status.text == "Ready to play.", "%s: %s" % [p, e._status.text])
	e._new_map()
	var file := e.path
	ok(not FileAccess.file_exists(file), "a new map is not on disk yet")
	var before := e.map.get_child_count()
	for k in LevelEditor.PIECES: e.add_piece(k)
	ok(e.map.get_child_count() == before + LevelEditor.PIECES.size() + 1, "every piece can be added")
	for k in LevelEditor.PIECES:
		shown_then_placed(e, k)
	e.start_placing("Solid")
	var had := e.map.get_child_count()
	e.stop_placing()
	ok(e._ghost == null and e.map.get_child_count() == had, "a piece can be let go without adding it")
	e.pad._add_menu()
	for i in LevelEditor.PIECES.size():
		ok(e.pad.menu._side.get_children().any(func(c): return c is PiecePicture and not c.is_queued_for_deletion()), "the controller list shows a picture of %s" % LevelEditor.PIECES[i])
		e.pad.menu.nav(0, 1, false, false)
	e.pad.close_menu()
	e.add_piece("Hanging block")
	var n := e.picked
	n.position = Vector2(100, -300)
	e._press(Vector2(200, -270))
	ok(e.picked == n and e._edges == Vector2i.ZERO, "the middle takes hold of the piece")
	e._drag(Vector2(303, -168))
	ok(n.position == Vector2(200, -200), "dragging moves it in steps of 10")
	e._dragging = false
	e._press(Vector2(399, -170))
	ok(e._edges == Vector2i(1, 0), "the side takes hold of the edge")
	e._drag(Vector2(500, -170))
	ok(n.size == Vector2(300, 60) and n.position == Vector2(200, -200), "dragging the edge resizes it")
	e._dragging = false
	e.copy_piece(true)
	ok(e.picked.position == Vector2(-500, -200), "a mirrored copy lands opposite")
	var count := e.map.get_child_count()
	e.delete_piece()
	ok(e.map.get_child_count() == count - 1, "delete removes it")
	e.undo()
	ok(e.map.get_child_count() == count, "undo brings it back")
	for undoing in [false, true]:
		e.add_piece("Solid")
		e._press(e._box(e.picked).get_center())
		ok(e._dragging, "a press starts a drag")
		if undoing: e.undo()
		else: e.delete_piece()
		ok(e.picked == null and not e._dragging, "%s in the middle of a drag ends the drag" % ("undo" if undoing else "delete"))
		e.undo()
		if undoing: continue
		e.undo()
		e.undo()
	ok(e.map.get_child_count() == count, "and undo still brings everything back")
	e.add_piece("Solid")
	e.pad._piece_menu()
	var list := e.pad.menu
	var drawn := [0]
	list.rows[4].value = func():
		drawn[0] += 1
		return ""
	list.at = 3
	list.nav(0, 0, true, false)
	ok(e.map.get_child_count() == count and e.picked == null, "delete from the controller's list removes it")
	ok(drawn[0] == 0, "and the closed list no longer reads the deleted piece")
	e.save()
	ok(FileAccess.file_exists(file) and not e.dirty, "saves")
	ok(Content.arena_data().any(func(d): return d.path == file and d.crates.any(func(c): return c.hung and c.rect.size.x == 300.0)), "the game sees the saved map")
	e.add_piece("Pillar")
	e.save()
	e._restore()
	ok(e.map.get_child_count() == count, "restore brings back the first version")
	e.picked = null
	e._test()
	await process_frame
	ok(m.match_view != null and m.editor == null, "test play starts a match")
	for i in 260: m.match_view.advance()
	ok(m.match_view.sim.crates.size() > 0 and m.match_view.achievements == null, "on the edited map")
	m._leave_match()
	await process_frame
	ok(m.editor != null and m.editor.path == file and m.editor.dirty, "and comes back to unsaved work")
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(LevelEditor.KEEP + file.get_file())
	Content.forget_arenas()
	m.editor.open(Content.arena_paths()[0])
	m.editor._select(m.editor.map.get_child(12))
	if DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("editor: %d failed" % fails)
	quit(1 if fails else 0)
