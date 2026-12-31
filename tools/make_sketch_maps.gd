extends SceneTree
## Writes the maps drawn from sketches: log, sky, factory, storm, asteroid belt, broken ship, the hedge maze twice, belts and dune.
## Existing maps are never overwritten, so edit them freely in Godot.
var map: Arena

func _init() -> void:
	log_roll()
	sky_swings()
	pendulum_works()
	storm_clouds()
	asteroid_belt()
	broken_ship()
	hedge_maze()
	hedge_maze_top()
	spike_line()
	razor_dune()
	coral_reef()
	office_hours()
	quit()

func start(title: String, scenery: String, bounds: Rect2) -> void:
	map = Arena.new()
	map.name = "Arena"
	map.title = title
	map.bounds = bounds
	var s := ArenaScenery.new()
	s.kind = scenery
	add(s, "Scenery", Vector2.ZERO)

func add(n: Node2D, label: String, at: Vector2) -> Node2D:
	n.position = at
	map.add_child(n, true)
	n.name = label + str(map.get_child_count())
	n.owner = map
	return n

func block(at: Vector2, size: Vector2, look: String, one_way := false) -> void:
	var b := ArenaBlock.new()
	b.size = size
	b.look = look
	b.one_way = one_way
	add(b, "Block", at)

func mover(motion: ArenaMover.Motion, at: Vector2, size: Vector2, look: String) -> ArenaMover:
	var b := ArenaMover.new()
	b.motion = motion
	b.size = size
	b.look = look
	return add(b, "Mover", at)

func belt(at: Vector2, size: Vector2, speed: float) -> void:
	var b := ArenaBlock.new()
	b.size = size
	b.belt = speed
	add(b, "Belt", at)

func starts(all: Array) -> void: for at in all: add(ArenaSpawn.new(), "Spawn", at)
func powerups(all: Array) -> void: for at in all: add(ArenaPowerup.new(), "Powerup", at)

func save(id: String) -> void:
	var path := "res://content/arenas/%s.tscn" % id
	if not FileAccess.file_exists(path):
		var ps := PackedScene.new()
		ps.pack(map)
		print(path, " ", ResourceSaver.save(ps, path))
	map.free()

## One big log rolling right in a stream. Run against it, or it carries you into the water.
func log_roll() -> void:
	start("Log Roll", "stream", Rect2(-1300, -900, 2600, 1420))
	var r := ArenaRound.new()
	r.roll = 110.0
	r.roll_max = 300.0
	add(r, "Log", Vector2(0, 300))
	var top := func(x: float) -> Vector2: return Vector2(x, 300.0 - sqrt(700.0 * 700.0 - x * x))
	starts([top.call(-510.0), top.call(-170.0), top.call(170.0), top.call(510.0)])
	powerups([Vector2(0, -540), Vector2(-400, -420), Vector2(400, -420)])
	save("28_log_roll")

## Two rows of platforms on ropes that can be shot down, and three below that stay.
func sky_swings() -> void:
	start("Sky Swings", "sky", Rect2(-1500, -800, 3000, 1300))
	for p in [[-930, 9, 4.6], [-300, -9, 5.2], [340, 9, 4.9], [970, -9, 4.4]]:
		var m := mover(ArenaMover.Motion.SWING, Vector2(p[0] - 160, -170), Vector2(320, 50), "plank")
		m.rope = 830.0
		m.swing = p[1]
		m.period = p[2]
	for p in [[-615, -10, 5.6], [20, 10, 6.2], [655, -10, 5.8]]:
		var m := mover(ArenaMover.Motion.SWING, Vector2(p[0] - 140, 25), Vector2(280, 50), "plank")
		m.rope = 1025.0
		m.swing = p[1]
		m.period = p[2]
	for x in [-820, -30, 840]: block(Vector2(x - 130, 220), Vector2(260, 50), "cloud")
	starts([Vector2(-950, -170), Vector2(-635, 25), Vector2(635, 25), Vector2(950, -170)])
	powerups([Vector2(-820, 160), Vector2(-30, 160), Vector2(840, 160), Vector2(20, -330)])
	save("29_sky_swings")

## A platform with spikes underneath rides up into the path of a swinging ball, and down onto whoever hides below.
func pendulum_works() -> void:
	start("Pendulum Works", "factory", Rect2(-1300, -900, 2600, 1500))
	block(Vector2(-1300, 500), Vector2(2600, 140), "steel")
	var m := mover(ArenaMover.Motion.LIFT, Vector2(-500, 30), Vector2(1000, 50), "steel")
	m.travel = Vector2(0, 364)      # until the tips touch the floor
	m.period = 8.2
	m.spikes = 56.0
	add(ArenaPendulum.new(), "Pendulum", Vector2(0, -930))
	starts([Vector2(-1150, 500), Vector2(-750, 500), Vector2(750, 500), Vector2(1150, 500)])
	powerups([Vector2(0, 440), Vector2(0, -20), Vector2(-1000, 330), Vector2(1000, 330)])
	save("30_pendulum_works")

## Cloud hills in a storm, with a rainbow to cross between two high clouds. Everything is slippery.
func storm_clouds() -> void:
	start("Storm Clouds", "storm", Rect2(-1600, -800, 3200, 1500))
	map.slippery = true
	block(Vector2(-800, 480), Vector2(1600, 260), "cloud")
	for side in [-1, 1]:
		block(Vector2(-1180 if side < 0 else 800, 370), Vector2(380, 370), "cloud")
		block(Vector2(-1600 if side < 0 else 1180, 240), Vector2(420, 500), "cloud")
		block(Vector2(-1150 if side < 0 else 585, 40), Vector2(565, 28), "cloud", true)
	var r := ArenaRound.new()
	r.look = "rainbow"
	r.radius = 710.0
	r.span = 600.0
	r.one_way = true
	add(r, "Rainbow", Vector2(0, 420))
	starts([Vector2(-1420, 240), Vector2(-880, 40), Vector2(880, 40), Vector2(1420, 240)])
	powerups([Vector2(0, -350), Vector2(0, 420), Vector2(-1000, 310), Vector2(1000, 310)])
	save("31_storm_clouds")

## Asteroids drift left for ever under a big moon: keep hopping right. Everything falls slowly.
func asteroid_belt() -> void:
	start("Asteroid Belt", "belt", Rect2(-1600, -800, 3200, 1960))
	map.gravity = 0.4
	for p in [[-1145, -450, 480], [-325, -180, 560], [-1080, 15, 440], [-670, 380, 560], [295, 380, 560], [725, -390, 400],
			[1390, -10, 400], [-1780, 105, 400], [1880, 330, 420],
			[-1420, 720, 480], [-260, 770, 520], [900, 730, 460], [1960, 760, 420]]:
		mover(ArenaMover.Motion.DRIFT, Vector2(p[0], p[1]), Vector2(p[2], 70), "asteroid")
	starts([Vector2(-905, -450), Vector2(-520, 380), Vector2(520, 380), Vector2(925, -390)])
	powerups([Vector2(0, -330), Vector2(-500, -150), Vector2(500, 50), Vector2(0, 200)])
	save("32_asteroid_belt")

## A pirate ship snapped in two, both halves sinking and coming up in their own time. The stern has a gun deck, a main deck
## and a quarterdeck with a cabin under it, joined by hatches with a step below each, and a mast to climb. The bow slopes down
## to the gap, level with the gun deck. All of the stern moves as one.
func broken_ship() -> void:
	start("Broken Ship", "sea", Rect2(-2150, -1400, 4200, 2000))
	map.get_child(0).water = 510.0
	var bow := ArenaSlope.new()
	bow.reach = Vector2(930, 600)
	bow.depth = 1300.0
	bow.travel = Vector2(0, 380)
	bow.period = 9.0
	add(bow, "Bow", Vector2(-1855, -600))
	const GUNS := -60.0        # the three decks: where feet stand when the ship is at its highest
	const MAIN := -380.0
	const HIGH := -585.0
	var part := func(look: String, at: Vector2, size: Vector2, one_way := false) -> void:
		var m := mover(ArenaMover.Motion.LIFT, at, size, look)
		m.one_way = one_way
		m.travel = Vector2(0, 530)
		m.period = 12.0
	part.call("ship", Vector2(-670, GUNS), Vector2(2470, 820))
	for x in [[-480, -60], [120, 1060], [1240, 1560], [1700, 1764]]: part.call("ship deck", Vector2(x[0], MAIN), Vector2(x[1] - x[0], 36))
	part.call("ship deck", Vector2(1300, HIGH), Vector2(464, 36))
	part.call("ship wall", Vector2(1764, HIGH), Vector2(36, GUNS - HIGH))
	part.call("ship wall", Vector2(1776, HIGH - 60), Vector2(24, 60))
	for x in [[-60, 120], [1060, 1240], [1560, 1700]]:
		part.call("ship hatch", Vector2(x[0], MAIN), Vector2(x[1] - x[0], 36), true)
		part.call("ship step", Vector2((x[0] + x[1]) * 0.5 - 65, GUNS - 160), Vector2(130, 20), true)
	part.call("ship step", Vector2(-640, GUNS - 160), Vector2(130, 20), true)
	for y in [[MAIN - 200, 230], [MAIN - 400, 170]]: part.call("ship yard", Vector2(500 - y[1], y[0]), Vector2(y[1] * 2, 18), true)
	part.call("ship nest", Vector2(405, MAIN - 600), Vector2(190, 24), true)
	# Something to duck behind on the bow, and wreckage afloat in the gap.
	var chest := mover(ArenaMover.Motion.LIFT, Vector2(-1300, -312), Vector2(100, 145), "ship box")
	chest.travel = bow.travel
	chest.period = bow.period
	var raft := mover(ArenaMover.Motion.LIFT, Vector2(-862, 440), Vector2(130, 24), "ship raft")
	raft.one_way = true
	raft.travel = Vector2(0, 30)
	raft.period = 5.0
	var deck := func(x: float) -> Vector2: return Vector2(x, -600.0 + (x + 1855.0) * 600.0 / 930.0)
	for c in [[Vector2(1670, HIGH), 0.0], [deck.call(-1770.0), 2.5]]:
		var gun := ArenaCannon.new()
		gun.every = 5.0
		gun.delay = c[1]
		add(gun, "Cannon", c[0])
	add(ArenaGift.new(), "Gift", Vector2(500, MAIN - 600))
	# What it is, its left edge, what it stands on, how wide and high.
	for c in [["crate", -400, MAIN, 90, 90], ["barrel", -306, MAIN, 56, 72], ["crate", 190, MAIN, 90, 90], ["crate", 195, MAIN - 90, 80, 80], ["powder", 330, MAIN, 56, 72],
			["crate", 800, MAIN, 100, 100], ["barrel", 904, MAIN, 56, 72], ["crate", 1390, HIGH, 80, 80],
			["crate", -420, GUNS, 90, 90], ["powder", -250, GUNS, 56, 72], ["crate", 270, GUNS, 100, 100], ["barrel", 374, GUNS, 56, 72], ["crate", 280, GUNS - 100, 80, 80],
			["crate", 720, GUNS, 100, 100], ["barrel", 824, GUNS, 40, 72], ["powder", 1330, GUNS, 56, 72], ["crate", 1440, GUNS, 90, 90]]:
		var crate := ArenaCrate.new()
		crate.stuff = c[0]
		crate.size = Vector2(c[3], c[4])
		add(crate, "Crate", Vector2(c[1], c[2] - c[4]))
	starts([deck.call(-1514.0), deck.call(-1018.0), Vector2(918, GUNS), Vector2(1414, MAIN)])
	# They fall on to whatever is below and ride along.
	map.loose_items = true
	powerups([Vector2(-1500, -900), Vector2(-250, -800), Vector2(1000, -900), Vector2(600, -180)])
	save("33_broken_ship")

# The maze as drawn, in the sketch's own measurements: hedges, then pairs that close in with how far each side comes.
const HEDGES := [[130, 290, 570, 115], [130, 405, 285, 345], [985, 290, 650, 125], [1410, 415, 235, 595], [600, 545, 250, 110], [565, 655, 180, 475],
	[550, 1130, 405, 215], [980, 530, 330, 120], [1185, 650, 120, 110], [880, 880, 425, 105], [1180, 835, 125, 45], [1105, 1145, 505, 205],
	[220, 1080, 160, 450], [380, 1440, 1530, 95], [1855, 1150, 60, 290], [1645, 290, 265, 510],
	[70, 290, 60, 1240], [1910, 290, 60, 1240], [70, 230, 1900, 60], [70, 1530, 1900, 60]]
const CLOSERS := [[[285, 1150, 90, 180], [90, 0]], [[555, 1150, 90, 180], [-90, 0]], [[1000, 350, 250, 60], [0, 58]], [[1000, 535, 250, 60], [0, -62]],
	[[1250, 580, 53, 160], [53, 0]], [[1412, 580, 53, 160], [-53, 0]], [[1250, 1300, 250, 48], [0, 45]], [[1250, 1442, 250, 48], [0, -47]],
	[[675, 890, 68, 90], [68, 0]], [[882, 890, 68, 90], [-68, 0]]]

func maze(title: String, scenery: String, by: Vector2, fountain: String) -> Callable:
	var at := func(x: float, y: float) -> Vector2: return ((Vector2(x, y) - Vector2(1020, 910)) * by).round()
	start(title, scenery, Rect2(at.call(70, 230), Vector2(1900, 1360) * by))
	# These go first, so they wait out of sight behind the others.
	for i in CLOSERS.size():
		var c: Array = CLOSERS[i][0]
		var m := mover(ArenaMover.Motion.CLOSE, at.call(c[0], c[1]), (Vector2(c[2], c[3]) * by).round(), "hedge")
		m.travel = Vector2(CLOSERS[i][1][0], CLOSERS[i][1][1]) * by
		m.period = 16.0
		m.delay = 2.0 * (i / 2)
	for h in HEDGES: block(at.call(h[0], h[1]), (Vector2(h[2], h[3]) * by).round(), "hedge")
	block(at.call(945, 790), (Vector2(120, 90) * by).round(), fountain)
	return at

## Over the fountain in the middle, and always there.
func centre(at: Vector2) -> void:
	var p := ArenaPowerup.new()
	p.always = true
	add(p, "Powerup", at)

func hedge_maze() -> void:
	var at := maze("Hedge Maze", "garden", Vector2(1.8, 1.4), "fountain")
	# Ledges to climb the upright paths: left end, height, width.
	for p in [[380, 1290, 80], [470, 1150, 80], [415, 1010, 75], [490, 870, 75], [415, 730, 75], [490, 590, 75],
			[1310, 1010, 100], [1310, 870, 100], [1310, 730, 100], [1310, 590, 100], [745, 1000, 135], [745, 740, 90], [850, 620, 90],
			[955, 1300, 150], [1610, 1300, 110], [1735, 1160, 120], [1645, 1020, 100], [1755, 880, 100],
			[130, 1400, 90], [130, 1270, 90], [130, 1140, 90]]:
		block(at.call(p[0], p[1]), Vector2(p[2] * 1.8, 28), "hedge", true)
	starts([at.call(480, 1440), at.call(700, 545), at.call(1500, 1145), at.call(1560, 1440)])
	centre(at.call(1005, 740))
	powerups([at.call(475, 960), at.call(1360, 480), at.call(1030, 1400)])
	save("34_hedge_maze")

func hedge_maze_top() -> void:
	var at := maze("Hedge Maze From Above", "lawn", Vector2(1.5, 1.5), "pool")
	map.top_down = true
	starts([at.call(290, 1000), at.call(700, 505), at.call(1030, 1400), at.call(1750, 1000)])
	centre(at.call(1005, 735))
	powerups([at.call(480, 960), at.call(1360, 480), at.call(1200, 1065)])
	save("35_hedge_maze_top")

## Four short belts over one long one, which carries spiked boxes. Loose boxes and power-ups drop in from above.
func spike_line() -> void:
	start("Spike Line", "factory", Rect2(-1600, -850, 3200, 1500))
	map.restock = 4.0
	map.loose_items = true
	belt(Vector2(-1800, 480), Vector2(3600, 130), -150.0)
	belt(Vector2(-1100, 60), Vector2(600, 60), 120.0)
	belt(Vector2(-280, -140), Vector2(560, 60), -120.0)
	belt(Vector2(500, 60), Vector2(600, 60), -120.0)
	belt(Vector2(-320, 225), Vector2(640, 60), 120.0)
	for i in 2:
		for one in [[-715.0, Vector2(380, 140), "top", 30.0], [1067.0, Vector2(220, 150), "left", 34.0]]:
			var x: float = one[0] + 2200.0 * i
			var m := mover(ArenaMover.Motion.DRIFT, Vector2(x if x < 2200.0 else x - 4400.0, 480.0 - one[1].y), one[1], "box")
			m.speed = -150.0
			m.drift_from = -2200.0
			m.drift_to = 2200.0
			m.spike_side = one[2]
			m.spikes = one[3]
	for p in [Vector2(300, -1100), Vector2(-420, -2000)]:
		var c := ArenaCrate.new()
		c.size = Vector2(90, 90)
		add(c, "Crate", p)
	starts([Vector2(-800, 60), Vector2(0, 225), Vector2(0, -140), Vector2(800, 60)])
	powerups([Vector2(-1250, -800), Vector2(-400, -800), Vector2(400, -800), Vector2(1250, -800)])
	save("36_spike_line")

## One great dune under three turning wheels of blades. The biggest hangs just over the top.
func razor_dune() -> void:
	start("Razor Dune", "desert", Rect2(-1400, -950, 2800, 1530))
	for side in [[Vector2(-1400, 480), Vector2(1400, -900), 200.0], [Vector2(0, -420), Vector2(1400, 900), 1100.0]]:
		var s := ArenaSlope.new()
		s.look = "sand"
		s.reach = side[1]
		s.depth = side[2]
		add(s, "Dune", side[0])
	for w in [[Vector2(0, -1050), 480.0, -0.6], [Vector2(-980, -370), 250.0, -1.5], [Vector2(800, -430), 200.0, -2.0]]:
		var r := ArenaRazor.new()
		r.radius = w[1]
		r.turns = w[2]
		add(r, "Razor", w[0])
	starts([Vector2(-1120, 300), Vector2(-420, -150), Vector2(420, -150), Vector2(1120, 300)])
	powerups([Vector2(0, -500), Vector2(-700, -60), Vector2(700, -60), Vector2(-1250, 250), Vector2(1250, 250)])
	save("37_razor_dune")

## Coral shelves over open deep water. You can only breathe in the air bubbles, which come and go, and far below there is a shark.
func coral_reef() -> void:
	start("Coral Reef", "reef", Rect2(-1450, -900, 2900, 3900))
	map.underwater = true
	map.bubble_count = 6
	map.shark_depth = 1680.0
	for p in [[-1042, -316, 765], [277, -316, 765], [-440, 10, 880], [-960, 370, 555], [-180, 375, 530], [630, 370, 555],
			[-800, 710, 400], [400, 710, 400], [-230, 1040, 460], [-810, 1370, 380], [430, 1370, 380]]:
		block(Vector2(p[0], p[1]), Vector2(p[2], 60), "coral")
	for p in [[-850, -316], [-470, -316], [470, -316], [850, -316], [-240, 10], [240, 10], [-700, 370], [80, 375], [900, 370],
			[-600, 710], [600, 710], [0, 1040], [-620, 1370], [620, 1370], [-1200, 800], [1200, 800], [-1130, 1250], [1130, 1250]]:
		var b := ArenaBubble.new()
		b.radius = 150.0
		add(b, "Bubble", Vector2(p[0], p[1] - 138))
	starts([Vector2(-900, -316), Vector2(900, -316), Vector2(-700, 370), Vector2(700, 370)])
	powerups([Vector2(0, -60), Vector2(0, -420), Vector2(-1200, 100), Vector2(1200, 100), Vector2(0, 980), Vector2(-620, 1310), Vector2(620, 1310)])
	save("38_coral_reef")

func item(kind: String, x: float, floor_: float) -> void:
	var i := ArenaItem.new()
	i.kind = kind
	i.hung = kind == "lamp"
	add(i, kind.capitalize(), Vector2(x, floor_ - i.size.y))

## An office high over the city. Everything in it that is not nailed down can be shot to pieces, and the lamps shot loose.
func office_hours() -> void:
	start("Office Hours", "office", Rect2(-1500, -700, 3000, 1300))
	block(Vector2(-2400, 500), Vector2(4800, 900), "carpet")
	block(Vector2(-2400, -1600), Vector2(4800, 900), "wall")
	for x in [-2400, 1500]: block(Vector2(x, -700), Vector2(900, 1200), "wall")
	for p in [[-900, 260, 420], [480, 260, 420], [-260, 20, 520], [-1420, 40, 340], [1080, 40, 340]]: block(Vector2(p[0], p[1]), Vector2(p[2], 28), "plank", true)
	for side in [-1, 1]:
		var at := func(kind: String, x: float, floor_: float) -> void: item(kind, x if side > 0 else -x - ArenaItem.KINDS[kind][0].x, floor_)
		at.call("boxes", 150, 500)
		at.call("boxes", 154, 430)
		at.call("shredder", 275, 500)
		at.call("bin", 342, 500)
		at.call("chair", 408, 500)
		at.call("desk", 490, 500)
		at.call("desk", 740, 500)
		at.call("computer", 520, 416)
		at.call("phone", 596, 416)
		at.call("paper", 652, 416)
		at.call("trophy", 780, 416)
		at.call("computer", 875, 416)
		at.call("chair", 1000, 500)
		at.call("cabinet", 1090, 500)
		at.call("trophy", 1101, 330)
		at.call("books", 500, 260)
		at.call("extinguisher", 780, 260)
		at.call("plant", 830, 260)
		at.call("fan", 110, 20)
		at.call("plant", 190, 20)
		at.call("tank", 1100, 40)
		at.call("whiteboard", 1240, 40)
		at.call("lamp", 250, -230)
		at.call("lamp", 940, -230)
	item("sofa", -110, 500)
	item("coffee", -30, 20)
	item("vending", -1485, 500)
	item("cooler", -1370, 500)
	item("printer", 1310, 500)
	item("plant", 1440, 500)
	starts([Vector2(-1230, 500), Vector2(-690, 260), Vector2(690, 260), Vector2(1230, 500)])
	powerups([Vector2(0, -120), Vector2(0, 340), Vector2(-1200, 160), Vector2(1200, 160), Vector2(-690, 80), Vector2(690, 80)])
	save("39_office_hours")
