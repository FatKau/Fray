extends SceneTree
## Pictures of every outfit as worn: godot --path . -s tools/outfit_gallery.gd -- <folder>
func _init() -> void: run.call_deferred()

func run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var ids := Content.classes().keys()
	for c in ids.size():
		var back := ColorRect.new()
		back.color = Color("3a2a66")
		back.size = Vector2(1920, 1080)
		root.add_child(back)
		var list := Achievements.outfits(ids[c])
		for i in list.size():
			var views := [Vector2.RIGHT, Vector2(0.5, 0.0), Vector2(0.1, 0.0)] if ids[c] == "mitten" else [Vector2.RIGHT]
			for k in views.size():
				var s: FighterSkin = load(Content.asset("res://content/classes/%s/skin.tscn" % ids[c])).instantiate()
				back.add_child(s)
				s.kind = ids[c]
				s.scale = Vector2.ONE * (1.7 if views.size() > 1 else 2.6)
				s.position = Vector2(160 + (i % 6) * 320, 260 + i / 6 * 520)
				if views.size() > 1: s.position = [Vector2(105, 170), Vector2(240, 170), Vector2(170, 370)][k] + Vector2((i % 6) * 320, i / 6 * 520)
				s.set_dye(Content.COLOURS[i % 4])
				s.dress(list[i])
				for t in 40: s.animate("idle", Vector2.ZERO, views[k], 0.016)
			var l := Label.new()
			l.text = Achievements.skins()[list[i]].name
			l.position = Vector2(60 + (i % 6) * 320, 475 + i / 6 * 520)
			l.add_theme_font_size_override("font_size", 26)
			back.add_child(l)
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/outfits_%s.png" % [out, ids[c]])
		back.queue_free()
		await process_frame
	quit()
