extends SceneTree
## Writes maps 08 to 27, one idea each. Existing maps are kept: add `-- force` to write them again.
##   godot --headless --path . -s tools/make_levels.gd
## The map centre is 0,0. "pair" entries are mirrored to the other side; belts run the other way there.
##   solid [x, y, w, h]   ledge [x, y, w]   fade [x, y, w]   pulse [x, y, w, ticks into the beat]
##   belt [x, y, w, h, speed]   crate and hung [x, y, w, h]   spring [x, y, speed x, speed y]
## A jump rises about 215 px, so steps are 190 or less unless a wall, spring or low gravity helps.
## Starts sit in stacked pods at the far sides: nobody can be hit from another start.
const LOW := [-1600, 480, 380, 160]
const HIGH := [-1600, 0, 330, 50]
const STARTS := [[-1500, 480], [-1500, 0]]
const HOP := [-1240, 180, 170]          # the ledge between the two pods
const STEP := [-1200, 330, 170]
const LEVELS := {
	# One long street of pillars. A single shove can clear it from end to end.
	"08_domino_boulevard": {"title": "Domino Boulevard", "mood": ["Rose dawn", "#2a1040 #6a2a6a #e0708a #ffd0a0", "#7a3a5a #2a1030 #ffc0a0", {"sun_top": "#fff0c0", "sun_low": "#ff8a7a", "sun_size": 0.22, "blocks": [1.2, 0.85, 0.95]}],
		"solid": [[-1220, 480, 2440, 160]], "pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-620, 100, 330]]}, "ledge": [[-170, -70, 340]],
		"crate": [[-700, 270, 44, 210], [-525, 270, 44, 210], [-350, 270, 44, 210], [-175, 270, 44, 210], [-22, 270, 44, 210], [131, 270, 44, 210], [306, 270, 44, 210], [481, 270, 44, 210], [656, 270, 44, 210]],
		"power": [[0, -130]], "power_pair": [[-450, 50]]},
	# The weights overhead are your platforms, until somebody shoots one down on you.
	"09_chandelier_hall": {"title": "Chandelier Hall", "mood": ["Candlelit hall", "#120608 #2c1014 #5a2418 #a85a24", "#3a1a14 #120608 #ffcf7a", {"sun_size": 0.0, "stars": 0, "smog": 0.25, "smog_colour": "#6a3a1a", "decor": false, "blocks": [1.3, 0.9, 0.7]}],
		"solid": [[-1220, 480, 2440, 160]], "restock": 9.0,
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-420, 330, 200]], "hung": [[-900, 170, 260, 60], [-520, 10, 200, 60]]}, "hung": [[-150, -150, 300, 80]],
		"power": [[0, -210], [0, 430]], "power_pair": [[-770, 120]]},
	# Two stairways to the crown in the middle. Each step only takes you once.
	"10_vanishing_stair": {"title": "Vanishing Stair", "mood": ["Lilac heights", "#1a1a4a #5a4a9a #b08ad0 #f0d0f0", "#7a6ab0 #3a2a6a #ffe0ff", {"sun_top": "#ffffff", "sun_low": "#d0a0ff", "sun_size": 0.12, "clouds": 0.7, "cloud_colour": "#c8a8e8", "stars": 0, "decor": false}],
		"solid": [[-130, -150, 260, 50], [-170, 480, 340, 60]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-660, 560, 240], [-940, 470, 180]], "fade": [[-1070, 340, 200], [-800, 190, 200], [-540, 40, 200], [-330, -110, 170], [-1090, -40, 200], [-400, 470, 200]]},
		"power": [[0, -210], [0, 430]]},
	# The belts drag everyone towards the pit, and the freight comes with you.
	"11_conveyor_works": {"title": "Conveyor Works", "mood": ["Night shift", "#0a0e10 #1a2428 #3a4a44 #8a8a3a", "#1c2a28 #080c0c #ffe06a", {"sun_size": 0.0, "stars": 0, "smog": 0.6, "smog_colour": "#4a5a3a", "decor": false, "blocks": [0.9, 1.1, 0.8]}],
		"restock": 3.0, "pair": {"solid": [LOW, HIGH], "belt": [[-1220, 480, 980, 120, 190]], "ledge": [HOP, STEP, [-800, 290, 220], [-460, 120, 220]], "crate": [[-1010, -900, 80, 80], [-700, -1300, 80, 80]]},
		"ledge": [[-150, 270, 300]], "power": [[0, 210]], "power_pair": [[-350, 60]]},
	# Low gravity: huge leaps, slow falls, and boulders that drift when shoved.
	"12_moon_quarry": {"title": "Moon Quarry", "mood": ["Vaporwave moon", "#04010f #0e0528 #260a4c #6a1a7c", "#2a0c4e #0c0322 #ff4fd8", {"sun_top": "#7df0ff", "sun_low": "#ff3fb0", "sun_size": 0.31, "moon": 1, "cap": 0.4, "city": false, "near": [0.8, 0.6, 1.1], "stars": 1, "decor": false, "blocks": [0.95, 0.9, 1.05]}],
		"gravity": 0.5, "solid": [[-460, 480, 920, 160]],
		"pair": {"solid": [LOW, HIGH, [-980, 480, 360, 160]], "ledge": [[-840, 60, 240], [-420, -200, 240]], "crate": [[-800, 390, 90, 90], [-250, 390, 90, 90], [-780, -40, 100, 100]]},
		"ledge": [[-140, 150, 280], [-140, -460, 280]], "power": [[0, 90], [0, -520]], "power_pair": [[-300, -260]]},
	# The wind swings from one side to the other. Time your leaps with it.
	"13_crosswind_pier": {"title": "Crosswind Pier", "mood": ["Storm coming", "#10202a #2a4450 #5a7a80 #a8b8a8", "#2a4a54 #10242c #d8f0e8", {"sun_size": 0.0, "stars": 0, "clouds": 1.0, "cloud_colour": "#6a8088", "rain": 0.6, "decor": false, "blocks": [0.8, 1.05, 1.1]}],
		"wind": 230.0, "solid": [[-220, 480, 440, 60]],
		"pair": {"solid": [LOW, HIGH, [-1640, -500, 40, 1140], [-820, 480, 280, 60]], "ledge": [HOP, STEP, [-960, 160, 220], [-600, 270, 200], [-560, -10, 220]], "crate": [[-700, 400, 80, 80]]},
		"ledge": [[-130, 150, 260]], "power": [[0, 90], [0, 430]], "power_pair": [[-450, -70]]},
	# Tiles in two teams swap places on the beat. Keep moving in time.
	"14_metronome": {"title": "Metronome", "mood": ["Disco violet", "#14002a #3a0a5a #7a1a8a #ff4ac0", "#4a0a6a #14002a #ff8ae0", {"sun_top": "#ff8ae0", "sun_low": "#8a2aff", "sun_size": 0.26, "stars": 1, "decor": false}],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, [-1090, 560, 200], [-500, 560, 200]], "pulse": [[-1200, 400, 270, 0], [-920, 400, 270, 180], [-640, 400, 270, 0], [-360, 400, 260, 180], [-1060, 220, 270, 180], [-780, 220, 270, 0], [-500, 220, 270, 180], [-640, 40, 270, 0], [-360, 40, 260, 180]]},
		"solid": [[-90, 480, 180, 50]], "ledge": [[-90, 170, 180]], "power": [[0, 110], [0, 430]]},
	# Boulders rain on tilting islands of belt, roll off, and fall again.
	"15_meteor_orchard": {"title": "Meteor Orchard", "mood": ["Red comet", "#0a0010 #2a0818 #6a1420 #e0482a", "#3a0c18 #0c0008 #ff8a5a", {"sun_top": "#ffd08a", "sun_low": "#ff3a2a", "sun_size": 0.08, "stars": 1, "decor": false, "blocks": [1.2, 0.8, 0.75]}],
		"restock": 2.0, "belt": [[-190, 400, 380, 50, 110]],
		"pair": {"solid": [LOW, HIGH], "belt": [[-1060, 400, 300, 50, 110], [-640, 250, 320, 50, -110]], "ledge": [HOP, STEP, [-420, 60, 220]], "crate": [[-960, -1000, 70, 70], [-520, -1500, 90, 90], [-120, -2100, 60, 60]]},
		"ledge": [[-120, -100, 240]], "power": [[0, -160], [0, 340]]},
	# Pillars stand on slung decks. Cut a cable and the whole load comes down.
	"16_wrecking_yard": {"title": "Wrecking Yard", "mood": ["Rust and dust", "#1c1410 #4a3020 #9a6a3a #e8c07a", "#5a4028 #201410 #ffe0a0", {"sun_top": "#fff0c0", "sun_low": "#e0903a", "sun_size": 0.16, "stars": 0, "smog": 0.45, "smog_colour": "#a07a4a", "decor": false, "blocks": [1.15, 0.95, 0.7]}],
		"solid": [[-1220, 480, 2440, 160], [-70, 330, 140, 150]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP], "hung": [[-800, 170, 380, 50]], "crate": [[-770, -10, 40, 180], [-490, -10, 40, 180], [-660, 90, 80, 80], [-1000, 400, 80, 80]]},
		"hung": [[-190, 60, 380, 50]], "crate": [[-20, -120, 40, 180]], "power": [[-110, 0], [110, 0]], "power_pair": [[-610, 420]]},
	# Two bridges are the only way across to the keep. Shoot one out from under someone.
	"17_drawbridge": {"title": "Drawbridge Keep", "mood": ["Cold castle", "#06101c #14304a #3a6a8a #a8d0e0", "#1a3a54 #08141f #e0f8ff", {"sun_top": "#ffffff", "sun_low": "#9ac8e8", "sun_size": 0.1, "stars": 1, "clouds": 0.3, "cloud_colour": "#5a80a0", "decor": false, "blocks": [0.8, 0.95, 1.15]}],
		"restock": 7.0, "solid": [[-260, 480, 520, 160], [-260, 170, 520, 50], [-40, 220, 80, 130]],
		"pair": {"solid": [LOW, HIGH, [-260, 20, 40, 150]], "ledge": [HOP, STEP, [-440, 330, 120]], "hung": [[-1190, 480, 420, 40], [-740, 480, 420, 40], [-860, 100, 400, 40]]},
		"power": [[0, 120], [-150, 430], [150, 430]]},
	# Doorways everywhere, and a press hangs over each way out.
	"18_portal_press": {"title": "Portal Press", "mood": ["Laboratory glow", "#020c0a #062420 #0c4a3c #2aa078", "#0a3428 #020c0a #7affc8", {"sun_size": 0.0, "stars": 0.4, "smog": 0.2, "smog_colour": "#1a6a4a", "decor": false, "blocks": [0.7, 1.15, 0.95]}],
		"solid": [[-1220, 480, 2440, 160], [-50, 150, 100, 330], [-300, -170, 600, 50]], "restock": 6.0,
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-420, 300, 220], [-780, 130, 260], [-520, -10, 180]], "hung": [[-240, -30, 160, 90], [-1010, 60, 160, 90]]},
		"portal": [[-150, 420, "a"], [200, -230, "a"], [150, 420, "b"], [-200, -230, "b"], [-930, 420, "c"], [930, 420, "c"]], "power": [[0, -230], [0, 100]]},
	# Fight upstairs on a floor that will not last. Whatever stands on it comes down too.
	"19_glass_ceiling": {"title": "Glass Ceiling", "mood": ["Greenhouse", "#0c2420 #1c5a4a #5ab08a #e0f0b0", "#2a6a54 #0c2820 #f0ffd0", {"sun_top": "#ffffe0", "sun_low": "#b8e07a", "sun_size": 0.18, "stars": 0, "clouds": 0.3, "cloud_colour": "#b0e0c0", "decor": false, "blocks": [0.8, 1.15, 0.9]}],
		"solid": [[-1220, 480, 2440, 160]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-690, 290, 200]], "fade": [[-1240, 0, 230], [-1000, 0, 230], [-760, 0, 230], [-520, 0, 230], [-280, 0, 270]], "crate": [[-930, -80, 80, 80], [-670, -200, 44, 200], [-420, -80, 80, 80]]},
		"crate": [[-60, -120, 120, 120]], "ledge": [[-120, 180, 240]], "power": [[0, 130]], "power_pair": [[-540, -60]]},
	# Hardly any floor, only springs. Fight in mid-air, and mind the weights.
	"20_spring_fever": {"title": "Spring Fever", "mood": ["Bubblegum sky", "#3a5ad0 #7a9af0 #ffb0e0 #fff0c0", "#6a8ae0 #3a4ab0 #ffffff", {"sun_top": "#fffbe0", "sun_low": "#ffb0c0", "sun_size": 0.2, "stars": 0, "clouds": 0.8, "cloud_colour": "#ffe0f4", "blocks": [1.1, 1.0, 1.25]}],
		"solid": [[-110, 500, 220, 60]], "restock": 5.0,
		"pair": {"solid": [LOW, HIGH, [-1040, 520, 200, 60], [-580, 520, 200, 60]], "ledge": [HOP, [-800, 60, 200], [-460, -120, 200]], "spring": [[-1300, 480, 500, -1700], [-940, 520, 0, -1950], [-480, 520, 0, -2050]], "hung": [[-1000, -300, 120, 70], [-560, -420, 120, 70]]},
		"spring": [[0, 500, 0, -2100]], "ledge": [[-110, 20, 220]], "power": [[0, -260]], "power_pair": [[-700, 0]]},
	# Towers of loose boxes. Your cover is only as good as the last shot.
	"21_box_fort": {"title": "Box Fort", "mood": ["Toy room", "#14304a #2a6a8a #f0b05a #ffe8b0", "#3a7a94 #14303c #fff4d0", {"sun_top": "#ffffff", "sun_low": "#ffd06a", "sun_size": 0.14, "stars": 0, "decor": false, "blocks": [0.95, 1.05, 1.2]}],
		"solid": [[-1220, 480, 2440, 160]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-680, 130, 260]],
			"crate": [[-880, 410, 70, 70], [-880, 340, 70, 70], [-880, 270, 70, 70], [-560, 410, 70, 70], [-480, 410, 70, 70], [-520, 340, 70, 70], [-250, 410, 70, 70], [-250, 340, 70, 70], [-250, 270, 70, 70], [-250, 200, 70, 70], [-600, 60, 70, 70]]},
		"crate": [[-150, 380, 300, 100], [-35, 310, 70, 70]], "power": [[0, 250]], "power_pair": [[-385, 430]]},
	# Two deep shafts plugged by hanging weights. Climb the walls and pull the plug.
	"22_twin_shafts": {"title": "Twin Shafts", "mood": ["Deep mine", "#040406 #0e0c14 #241c2c #5a3a4a", "#1a1420 #040406 #ffb87a", {"sun_size": 0.0, "stars": 0, "smog": 0.5, "smog_colour": "#3a2a3a", "decor": false, "blocks": [1.0, 0.85, 1.1]}],
		"solid": [[-1220, 480, 2440, 160], [-150, -120, 300, 420]], "restock": 8.0,
		"pair": {"solid": [LOW, HIGH, [-760, -120, 280, 420]], "ledge": [HOP, STEP, [-1010, 10, 180], [-480, 100, 100]], "hung": [[-440, -80, 250, 70]]},
		"ledge": [[-120, -300, 240]], "power": [[0, 390], [0, -360]], "power_pair": [[-620, -180]]},
	# Three decks of belt, each running against the next.
	"23_crossed_currents": {"title": "Crossed Currents", "mood": ["Deep current", "#001024 #003a5a #0080a0 #50e0d0", "#005a7a #001a30 #a0fff0", {"sun_size": 0.0, "stars": 0.3, "smog": 0.15, "smog_colour": "#0a7a8a", "decor": false, "blocks": [0.7, 1.05, 1.2]}],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP], "crate": [[-640, 380, 60, 60]]}, "restock": 3.0,
		"belt": [[-1020, 440, 940, 50, -210], [80, 440, 940, 50, 210], [-820, 260, 760, 40, 240], [60, 260, 760, 40, -240], [-620, 60, 1240, 40, 150], [-300, -130, 600, 40, -200]],
		"power": [[0, 0], [0, -190]], "power_pair": [[-560, 210]]},
	# No ground at all between the sides: only lanterns, each on its own cable.
	"24_lantern_canopy": {"title": "Lantern Canopy", "mood": ["Festival night", "#08041a #1c0c3a #4a1a4a #c0502a", "#2a1038 #08041a #ffc86a", {"sun_top": "#fff4c0", "sun_low": "#ffb04a", "sun_size": 0.09, "stars": 1, "blocks": [1.15, 0.9, 0.9]}],
		"restock": 4.0, "pair": {"solid": [LOW, HIGH], "ledge": [HOP], "hung": [[-1130, 400, 170, 60], [-840, 300, 170, 60], [-840, 520, 170, 60], [-550, 180, 170, 60], [-550, 430, 170, 60], [-290, 60, 150, 60], [-290, 330, 150, 60]]},
		"hung": [[-80, 480, 160, 60], [-80, 190, 160, 60], [-80, -70, 160, 60]], "power": [[0, 130], [0, -130]], "power_pair": [[-465, 120]]},
	# A mountain with pillars on its shoulders. King of the hill, until the hill comes down.
	"25_avalanche_peak": {"title": "Avalanche Peak", "mood": ["Alpine noon", "#2a5a9a #6aa0d8 #c0e0f8 #ffffff", "#8ab8e0 #3a6aa0 #ffffff", {"sun_top": "#ffffff", "sun_low": "#fff0c0", "sun_size": 0.1, "stars": 0, "clouds": 0.5, "cloud_colour": "#ffffff", "decor": false, "blocks": [1.0, 1.15, 1.35]}],
		"solid": [[-1220, 480, 2440, 160], [-620, 340, 1240, 140], [-390, 200, 780, 140], [-170, 60, 340, 140]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP, STEP, [-820, 100, 240]], "crate": [[-160, -120, 40, 180], [-380, 20, 40, 180], [-600, 150, 40, 190], [-300, 130, 70, 70], [-500, 270, 70, 70]]},
		"power": [[0, 0]], "power_pair": [[-700, 40]]},
	# Rocks pour through the neck without end. Cross under it if you dare.
	"26_hourglass": {"title": "Hourglass", "mood": ["Desert dusk", "#2a1030 #7a3050 #e08050 #ffe0a0", "#a06040 #4a2030 #fff0c0", {"sun_top": "#ffffe0", "sun_low": "#ffa04a", "sun_size": 0.34, "stars": 0, "decor": false, "blocks": [1.3, 1.05, 0.75]}],
		"restock": 1.2, "solid": [],
		"pair": {"solid": [LOW, HIGH, [-1220, 480, 1100, 160], [-420, -140, 300, 50]], "belt": [[-420, -190, 300, 50, 120]], "ledge": [HOP, STEP, [-760, 20, 230], [-520, 300, 240]], "crate": [[-360, -900, 60, 60], [-280, -1300, 60, 60], [-220, -1800, 60, 60]]},
		"ledge": [[-120, 190, 240]], "power": [[0, 130]], "power_pair": [[-640, -40]]},
	# Three floors of tiles, one under the other. Everything ends up at the bottom, where springs send you back.
	"27_layer_cake": {"title": "Layer Cake", "mood": ["Sugar frosting", "#6a3a8a #c06ab0 #ffb0c0 #fff0e0", "#d08ac0 #7a4a9a #ffffff", {"sun_top": "#ffffff", "sun_low": "#ffd0e0", "sun_size": 0.12, "stars": 0, "clouds": 0.4, "cloud_colour": "#ffe8f0", "blocks": [1.3, 1.0, 1.2]}],
		"gravity": 0.75, "solid": [[-1220, 580, 2440, 60]],
		"pair": {"solid": [LOW, HIGH], "ledge": [HOP], "spring": [[-1100, 580, 0, -1900], [-420, 580, 0, -2100]],
			"fade": [[-1000, 330, 230], [-740, 330, 230], [-480, 330, 230], [-220, 330, 200], [-860, 110, 230], [-600, 110, 230], [-340, 110, 230], [-740, -110, 230], [-480, -110, 230], [-220, -110, 200]],
			"crate": [[-660, -180, 70, 70], [-560, 30, 80, 80]]},
		"power": [[0, -170], [0, 530]], "power_pair": [[-600, -170]]},
}
var map: Arena

func _init() -> void:
	var force := "force" in OS.get_cmdline_user_args()
	var file := "res://themes/neon/moods.json"
	var moods := FileAccess.get_file_as_string(file).strip_edges()
	var known: Dictionary = JSON.parse_string(moods)
	for id in LEVELS:
		var path := "res://content/arenas/%s.tscn" % id
		if force or not FileAccess.file_exists(path):
			build(LEVELS[id])
			var ps := PackedScene.new()
			ps.pack(map)
			ResourceSaver.save(ps, path)
			map.free()
		if not known.has(id): moods = moods.trim_suffix("}").strip_edges() + ",\n\t\"%s\": %s\n}" % [id, JSON.stringify(mood(LEVELS[id].mood))]
	FileAccess.open(file, FileAccess.WRITE).store_string(moods + "\n")
	quit()

func mood(m: Array) -> Dictionary:
	var sea: PackedStringArray = m[2].split(" ")
	var d := {"note": m[0], "sky": Array(m[1].split(" ")), "sea_near": sea[0], "sea_far": sea[1], "glint": sea[2]}
	# The skyline takes the colour of the sky low down, darkened.
	var c := Color(d.sky[2]).lerp(Color.WHITE, 0.25)
	d.far = [snappedf(c.r * 1.3, 0.01), snappedf(c.g * 1.3, 0.01), snappedf(c.b * 1.3, 0.01)]
	d.near = [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01)]
	d.merge(m[3])
	return d

func build(m: Dictionary) -> void:
	map = Arena.new()
	map.name = "Arena"
	map.title = m.title
	map.bounds = Rect2(-1600, -800, 3200, 1600)
	map.gravity = m.get("gravity", 1.0)
	map.wind = m.get("wind", 0.0)
	map.restock = m.get("restock", 0.0)
	map.block_texture = load("res://content/arenas/block_denim.png")
	map.ledge_texture = load("res://content/arenas/ledge_ribbon.png")
	map.backdrop = [load("res://content/arenas/backdrop_far.png"), load("res://content/arenas/backdrop_near.png")] as Array[Texture2D]
	put_all(m, 1)
	put_all(m.pair, 1)
	put_all(m.pair, -1)
	for s in STARTS:
		for side in [1, -1]: add(ArenaSpawn.new(), "Spawn", Vector2(s[0] * side, s[1]))
	for p in m.get("portal", []):
		var n := ArenaPortal.new()
		n.link = p[2]
		add(n, "Portal", Vector2(p[0], p[1]))
	for p in m.get("power", []): add(ArenaPowerup.new(), "Powerup", Vector2(p[0], p[1]))
	for p in m.get("power_pair", []):
		for side in [1, -1]: add(ArenaPowerup.new(), "Powerup", Vector2(p[0] * side, p[1]))

func put_all(m: Dictionary, side: int) -> void:
	for kind in ["solid", "ledge", "fade", "pulse", "belt"]:
		for r in m.get(kind, []):
			var b := ArenaBlock.new()
			b.one_way = kind in ["ledge", "fade", "pulse"]
			b.size = Vector2(r[2], 28 if b.one_way else r[3])
			b.fades = kind in ["fade", "pulse"]
			if kind == "pulse": b.pulse = r[3]
			if kind == "belt": b.belt = r[4] * side
			add(b, kind.capitalize(), Vector2(r[0] if side > 0 else -r[0] - r[2], r[1]))
	for kind in ["crate", "hung"]:
		for r in m.get(kind, []):
			var c := ArenaCrate.new()
			c.size = Vector2(r[2], r[3])
			c.hung = kind == "hung"
			add(c, kind.capitalize(), Vector2(r[0] if side > 0 else -r[0] - r[2], r[1]))
	for r in m.get("spring", []):
		var s := ArenaSpring.new()
		s.launch = Vector2(r[2] * side, r[3])
		add(s, "Spring", Vector2(r[0] * side, r[1]))

func add(n: Node2D, label: String, at: Vector2) -> void:
	n.position = at
	map.add_child(n, true)
	n.name = label + str(map.get_child_count())
	n.owner = map
