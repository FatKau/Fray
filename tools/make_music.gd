extends SceneTree
## Turns a recording into looping music for the game, at about a fifth of its size. The whole file is one lap, so it
## should end where it begins again.
##   godot --headless --path . -s tools/make_music.gd -- <file.wav> lobby
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var s := AudioStreamWAV.load_from_file(a[0], {"compress/mode": 2})
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = roundi(s.get_length() * s.mix_rate)
	DirAccess.make_dir_recursive_absolute("res://content/music")
	print("%.2f s, saved: %d" % [s.get_length(), ResourceSaver.save(s, "res://content/music/%s.res" % a[1])])
	quit()
