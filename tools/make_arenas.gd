extends SceneTree
## Writes the starter maps. Existing maps are never overwritten, so edit them freely in Godot.
## Blocks: [x, y, w, h] solid, [x, y, w] one-way ledge. The map centre is 0,0.
## Everything under "pair" is mirrored to the other side. Springs: [x, y, speed x, speed y]. Portals: [x, y, link].
## Rules of thumb: every start is out of reach of the others (tests/maps.gd checks), the best power-up is the most
## exposed spot, every strong position has two ways in, and solid roofs stop lobbed shots while ledges don't.
const MAPS := {
	# Hold the roof, or sneak through the rooms below it.
	"01_denim_yard": {"title": "Denim Yard",
		"solo": [[-1600, 480, 3200, 160], [-620, 250, 1240, 50], [-45, 300, 90, 180], [-60, 140, 120, 110], [-150, -80, 300]],
		"pair": [[-1600, 60, 90, 420], [-1040, 350, 80, 130], [-620, 300, 50, 60], [-1420, 270, 280], [-1000, 90, 300]],
		"spawns": [[-1420, 480], [-260, 480]],
		"powerups": [[0, -130]], "powerup_pairs": [[-110, 430], [-850, 40]]},
	# Springs throw you onto the centre island, where everyone can see you land.
	"02_button_gap": {"title": "Button Gap",
		"solo": [[-330, 560, 660, 100], [-330, 250, 660, 50], [-40, 300, 80, 260], [-50, 130, 100, 120], [-200, -110, 400]],
		"pair": [[-1600, 420, 900, 200], [-590, 480, 140], [-1180, 290, 80, 130], [-330, 300, 50, 130], [-1500, 200, 320], [-1060, 10, 320]],
		"spawns": [[-1450, 420], [-110, 560]], "springs": [[-780, 420, 1180, -1700]],
		"powerups": [[0, -160]], "powerup_pairs": [[-520, 430], [-1340, 150]]},
	# Each drawer hides a teleporter to the high shelf on the far side. Shots go through too.
	"03_sewing_box": {"title": "Sewing Box",
		"solo": [[-1600, 560, 3200, 120], [-60, 260, 120, 300], [-220, -110, 440, 50]],
		"pair": [[-1600, -450, 90, 1010], [-760, 350, 420, 50], [-390, 400, 50, 160], [-1510, -150, 300, 50], [-1080, 370, 80, 190],
			[-1180, 330, 300], [-640, 130, 380], [-1150, 90, 320]],
		"spawns": [[-1420, 560], [-620, 560]],
		"portals": [[-450, 500, "a"], [1400, -210, "a"], [450, 500, "b"], [-1400, -210, "b"]],
		"powerups": [[0, -160], [0, 210]], "powerup_pairs": [[-990, 40]]},
}
# The sandbox. Starts in order: you, two dummies side by side, the moving target. Not part of the map rotation.
const SANDBOX := {"title": "Firing Range", "bounds": Rect2(-1700, -800, 3400, 1600),
	"solo": [[-1700, 480, 3400, 160], [-1700, -100, 90, 580], [1610, -100, 90, 580], [-1500, 60, 420], [1200, 100, 410, 50], [650, 290, 420]],
	"pair": [], "spawns": [], "spawn_list": [[-150, 480], [-650, 480], [-1290, 60], [950, 480]],
	"spring_solo": [[-1250, 480, 0, -2000]], "portals": [[-1500, 420, "a"], [1450, 40, "a"]], "powerups": [], "powerup_pairs": []}
const BOUNDS := Rect2(-1600, -800, 3200, 1600)

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://content/sandbox")
	save_map(SANDBOX, "res://content/sandbox/firing_range.tscn")
	for id in MAPS:
		save_map(MAPS[id], "res://content/arenas/%s.tscn" % id)
	quit()

func save_map(m: Dictionary, path: String) -> void:
	if FileAccess.file_exists(path): return
	var root := build(m)
	var ps := PackedScene.new()
	ps.pack(root)
	print(path, " ", ResourceSaver.save(ps, path))
	root.free()

static func build(m: Dictionary) -> Arena:
	var root := Arena.new()
	root.name = "Arena"
	root.title = m.title
	root.bounds = m.get("bounds", BOUNDS)
	root.block_texture = load("res://content/arenas/block_denim.png")
	root.ledge_texture = load("res://content/arenas/ledge_ribbon.png")
	root.backdrop = [load("res://content/arenas/backdrop_far.png"), load("res://content/arenas/backdrop_near.png")] as Array[Texture2D]
	for r in m.solo: _block(root, r)
	for r in m.pair:
		_block(root, r)
		_block(root, [-r[0] - r[2], r[1], r[2]] + r.slice(3))
	for s in m.spawns:
		for side in [1, -1]: _add(root, ArenaSpawn.new(), "Spawn", Vector2(s[0] * side, s[1]))
	for s in m.get("spawn_list", []): _add(root, ArenaSpawn.new(), "Spawn", Vector2(s[0], s[1]))
	for s in m.powerups: _add(root, ArenaPowerup.new(), "Powerup", Vector2(s[0], s[1]))
	for s in m.powerup_pairs:
		for side in [1, -1]: _add(root, ArenaPowerup.new(), "Powerup", Vector2(s[0] * side, s[1]))
	for s in m.get("springs", []):
		for side in [1, -1]: _spring(root, Vector2(s[0] * side, s[1]), Vector2(s[2] * side, s[3]))
	for s in m.get("spring_solo", []): _spring(root, Vector2(s[0], s[1]), Vector2(s[2], s[3]))
	for p in m.get("portals", []):
		var n := ArenaPortal.new()
		n.link = p[2]
		_add(root, n, "Portal", Vector2(p[0], p[1]))
	return root

static func _block(root: Node, r: Array) -> void:
	var b := ArenaBlock.new()
	b.one_way = r.size() == 3
	b.size = Vector2(r[2], 28 if b.one_way else r[3])
	_add(root, b, "Ledge" if b.one_way else "Block", Vector2(r[0], r[1]))

static func _spring(root: Node, at: Vector2, launch: Vector2) -> void:
	var n := ArenaSpring.new()
	n.launch = launch
	_add(root, n, "Spring", at)

static func _add(root: Node, n: Node2D, label: String, at: Vector2) -> void:
	n.position = at
	root.add_child(n, true)
	n.name = label + str(root.get_child_count())
	n.owner = root
