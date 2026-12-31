extends SceneTree
## The build number: what it says for a given history, and that only the lobby shows it.
## godot --headless --path . -s tests/build_tag.gd   (with a window, add -- <folder for a picture>)
var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok    " if c else "  FAIL  ", what)
	if not c: fails += 1

func _init() -> void: go.call_deferred()

func step(refs: String, title: String, body := "") -> String: return "%s\u001f%s\u001f%s\u001e\n" % [refs, title, body]

func go() -> void:
	Lobby.prefs_path = "user://test_build_characters.json"
	Achievements.path_ = "user://test_build_achievements.json"
	Records.path_ = "user://test_build_records.json"
	var old := step("", "First")
	ok(BuildTag.describe("") == "", "no history, no text")
	ok(BuildTag.describe(step("HEAD -> main, origin/main", "Merge pull request #2 from a/b", "Add a whale\n\nMore\n") + old) == "Build 2\nLatest: Add a whale", "a merge goes by its pull request's title")
	ok(BuildTag.describe(step("HEAD -> main", "Merge branch 'x'") + old) == "Build 2\nLatest: Merge branch 'x'", "or its own when it has no other")
	ok(BuildTag.describe(step("HEAD -> main", "Fix a whale", "Why") + old + old) == "Build 3\nLatest: Fix a whale", "a plain commit goes by its own")
	ok(BuildTag.describe(step("HEAD -> feat/hdr", "Try HDR") + old) == "Build 2 on feat/hdr\nLatest: Try HDR", "another branch is named")
	var long := BuildTag.describe(step("", "w".repeat(300)))
	ok(long.begins_with("Build 1\nLatest: www") and long.length() < 130, "a long title is cut short")
	var main: Main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var tags := main.find_children("BuildTag", "", true, false)
	ok(tags.size() == 1, "the lobby has one")
	if tags.size() == 1:
		var t: BuildTag = tags[0]
		print(t.text)
		ok(t.visible == (t.text != ""), "and hides it when there is nothing to say")
		if t.visible: ok(root.get_visible_rect().encloses(t.get_global_rect()) and t.get_global_rect().end.y > root.get_visible_rect().size.y - 40.0, "it sits inside the bottom left corner")
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/build_tag.png")
	main.lobby.join(LocalInput.new("mouse"))      # the hall needs a visitor
	main.lobby._build()
	main.open_hall()
	for i in 5: await process_frame
	ok(main.find_children("BuildTag", "", true, false).is_empty(), "the hall does not")
	main.start_sandbox([{"dev": LocalInput.new("mouse"), "class_id": "cosy", "colour": Color.WHITE}])
	for i in 5: await process_frame
	ok(main.find_children("BuildTag", "", true, false).is_empty(), "nor does play")
	main.queue_free()
	await process_frame
	print("FAILED: %d" % fails if fails else "All good")
	quit(1 if fails else 0)
