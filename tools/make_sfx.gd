extends SceneTree
## Writes the game's sounds into content/sfx. Existing files are kept: add `-- force` to redo them all.
##   godot --headless --path . -s tools/make_sfx.gd
## Layers: ["v", from Hz, to Hz, start, length, volume, head size] is a voice going "ah",
##         ["o", ...] is the same voice going "ooh".
##         ["t", from Hz, to Hz, start, length, volume] is a pitched tone,
##         ["n", from cutoff, to cutoff, start, length, volume] is filtered noise.
##         ["w", from Hz, to Hz, start, length, volume] is a warbling whistle that swells and fades,
##         ["s", from cutoff, to cutoff, start, length, volume] is a hiss chopped by something spinning.
##         ["m", from cutoff, to cutoff, start, length, volume] is muffled noise, for soft thuds.
##         ["h", from cutoff, to cutoff, start, length, volume] is a band of air that swells and fades.
##         ["q", from Hz, to Hz, start, length, volume] is a stepped square wave, like an old console,
##         ["l", cutoff, cutoff, start, length, volume] is a steady band of air made to loop.
##         ["r", cutoff, cutoff, start, length, volume] is falling water made to loop: soft rain with drops in it.
const RATE := 44100
var _synth := false             # tones with a detuned shimmer

## name: [peak level, drive, layers]
const SOUNDS := {
	# Weapons: heavier means lower, longer, louder, with more thump.
	"shoot_light": [0.38, 1.2, [["t", 900, 320, 0.0, 0.07, 0.6], ["n", 9000, 2500, 0.0, 0.04, 0.5]]],
	"shoot": [0.55, 1.6, [["t", 420, 90, 0.0, 0.14, 0.9], ["t", 1100, 300, 0.0, 0.05, 0.35], ["n", 7000, 900, 0.0, 0.10, 0.7]]],
	"shoot_heavy": [0.9, 2.6, [["t", 180, 38, 0.0, 0.38, 1.0], ["t", 420, 70, 0.0, 0.16, 0.6], ["n", 5000, 200, 0.0, 0.30, 0.9], ["n", 12000, 6000, 0.0, 0.03, 0.6], ["t", 55, 35, 0.05, 0.40, 0.6]]],
	"hit_light": [0.42, 1.4, [["t", 340, 160, 0.0, 0.07, 0.7], ["n", 4000, 900, 0.0, 0.06, 0.6]]],
	"hit": [0.65, 1.8, [["t", 220, 70, 0.0, 0.14, 1.0], ["n", 3500, 400, 0.0, 0.11, 0.8]]],
	"hit_heavy": [0.92, 2.8, [["t", 150, 35, 0.0, 0.32, 1.0], ["n", 6000, 250, 0.0, 0.22, 0.9], ["n", 1500, 100, 0.04, 0.28, 0.5], ["t", 620, 200, 0.0, 0.05, 0.4]]],
	"explode": [0.95, 3.0, [["t", 120, 28, 0.0, 0.65, 1.0], ["n", 6000, 120, 0.0, 0.60, 1.0], ["n", 900, 60, 0.08, 0.60, 0.7]]],
	"burst": [0.95, 2.6, [["t", 200, 30, 0.0, 0.60, 1.0], ["n", 9000, 200, 0.0, 0.45, 0.9], ["t", 880, 110, 0.02, 0.30, 0.35], ["n", 2000, 300, 0.20, 0.40, 0.4]]],
	"chain": [0.55, 2.0, [["n", 12000, 3000, 0.0, 0.05, 0.9], ["t", 1900, 500, 0.0, 0.12, 0.5], ["n", 10000, 2000, 0.06, 0.05, 0.7], ["n", 9000, 1500, 0.12, 0.08, 0.5]]],
	# Each character has a voice of its own when shooting.
	# Simple and soft, one idea each. Dolphin: a little rising "ee-ee".
	"shot_mitten": [0.22, 1.0, [["w", 1400, 2500, 0.0, 0.08, 0.9], ["w", 1800, 2900, 0.085, 0.07, 0.7]]],
	# Ninja: one quiet swish.
	"shot_pincushion": [0.17, 1.0, [["h", 600, 1700, 0.0, 0.16, 1.0]]],
	# Marble bust: a dull stone "tok".
	"shot_duffel": [0.3, 1.0, [["t", 210, 110, 0.0, 0.10, 1.0], ["m", 900, 300, 0.0, 0.06, 0.6]]],
	# Kitsune: a soft two-note chime.
	"shot_cosy": [0.18, 1.0, [["t", 988, 988, 0.0, 0.16, 0.8], ["t", 1319, 1319, 0.05, 0.18, 0.6]]],
	# Footsteps: felt more than heard. Muffled low thuds, told apart by weight and length.
	# The dolphin has no steps: this is one seamless rush of water, held while it moves.
	"glide_mitten": [0.05, 1.0, [["l", 600, 600, 0.0, 1.6, 1.0]]],
	"step_pincushion": [0.04, 1.0, [["m", 650, 250, 0.0, 0.04, 1.0]]],
	"step_duffel": [0.11, 1.0, [["t", 95, 50, 0.0, 0.09, 1.0], ["m", 500, 150, 0.0, 0.07, 0.8]]],
	"step_cosy": [0.055, 1.0, [["m", 420, 160, 0.0, 0.065, 1.0], ["t", 130, 80, 0.0, 0.04, 0.35]]],
	# Taunts: a mocking laugh each, ending in a long drawn-out "haaaa".
	# David: slow, deep and smug.
	"taunt_duffel": [0.5, 1.2, [["h", 1500, 900, 0.0, 0.08, 0.5], ["v", 135, 115, 0.05, 0.20, 0.8, 0.85], ["h", 1500, 900, 0.25, 0.08, 0.5], ["v", 130, 110, 0.30, 0.20, 0.8, 0.85], ["h", 1500, 900, 0.50, 0.08, 0.6], ["v", 150, 92, 0.55, 0.75, 1.0, 0.85]]],
	# Ninja: a quick nasal snigger.
	"taunt_pincushion": [0.42, 1.2, [["v", 230, 205, 0.0, 0.10, 0.7, 1.05], ["v", 245, 215, 0.13, 0.10, 0.75, 1.05], ["v", 260, 225, 0.26, 0.10, 0.8, 1.05], ["h", 2600, 1500, 0.37, 0.07, 0.5], ["v", 290, 190, 0.41, 0.55, 1.0, 1.05]]],
	# Dolphin: a squeaky chatter that slides up.
	"taunt_mitten": [0.36, 1.0, [["v", 520, 600, 0.0, 0.08, 0.7, 1.5], ["v", 560, 650, 0.10, 0.08, 0.75, 1.5], ["v", 600, 700, 0.20, 0.08, 0.8, 1.5], ["v", 640, 760, 0.30, 0.08, 0.85, 1.5], ["v", 520, 840, 0.41, 0.60, 1.0, 1.5], ["w", 1500, 2600, 0.45, 0.50, 0.2]]],
	# Kitsune: a sly one that swoops down.
	"taunt_cosy": [0.4, 1.1, [["h", 2400, 1400, 0.0, 0.07, 0.45], ["v", 340, 390, 0.04, 0.15, 0.75, 1.25], ["h", 2400, 1400, 0.20, 0.07, 0.45], ["v", 480, 270, 0.25, 0.85, 1.0, 1.25]]],
	# Hurt: a short "ooo" from each. David: a deep winded groan, with a knock on stone.
	"hurt_duffel": [0.55, 1.2, [["t", 180, 80, 0.0, 0.09, 0.6], ["o", 165, 88, 0.02, 0.42, 1.0, 0.85], ["h", 700, 400, 0.24, 0.20, 0.25]]],
	# Ninja: clipped, through gritted teeth.
	"hurt_pincushion": [0.45, 1.2, [["h", 2200, 1200, 0.0, 0.05, 0.35], ["o", 285, 200, 0.02, 0.20, 1.0, 1.05]]],
	# Dolphin: a squeaky "oo-oo" with a whistle in it.
	"hurt_mitten": [0.4, 1.0, [["o", 700, 560, 0.0, 0.12, 0.9, 1.6], ["o", 620, 400, 0.13, 0.26, 1.0, 1.6], ["w", 2300, 1300, 0.02, 0.26, 0.16]]],
	# Kitsune: a wounded little yelp that wilts.
	"hurt_cosy": [0.42, 1.1, [["o", 380, 520, 0.0, 0.10, 0.85, 1.25], ["o", 520, 300, 0.08, 0.32, 1.0, 1.25]]],
	# Furniture going to pieces: a splintering crack and bits coming down.
	"smash": [0.6, 1.8, [["n", 8000, 900, 0.0, 0.16, 0.9], ["t", 240, 70, 0.0, 0.12, 0.6], ["n", 3000, 600, 0.06, 0.20, 0.5], ["t", 1500, 700, 0.02, 0.07, 0.25]]],
	# Every gun has the same bark under its owner's own sound, and a small dry echo of it where the bullet lands.
	"whoosh": [0.6, 1.0, [["l", 1700, 1700, 0.0, 1.6, 1.0]]],
	"waterfall": [0.5, 1.0, [["r", 2200, 2200, 0.0, 6.1, 1.0]]],
	"gun": [0.5, 2.0, [["t", 310, 52, 0.0, 0.13, 1.0], ["q", 900, 160, 0.0, 0.05, 0.28], ["n", 8500, 700, 0.0, 0.09, 0.85], ["m", 1100, 180, 0.03, 0.20, 0.5]]],
	"gun_hit": [0.2, 1.3, [["t", 420, 120, 0.0, 0.05, 0.7], ["n", 5200, 900, 0.0, 0.05, 0.7], ["m", 700, 200, 0.02, 0.09, 0.4]]],
	# The shield is back: the same two glassy notes for everyone.
	"shield_ready": [0.26, 1.0, [["t", 1175, 1175, 0.0, 0.14, 0.6], ["t", 1760, 1760, 0.07, 0.30, 0.7], ["t", 3520, 3520, 0.07, 0.18, 0.15], ["h", 3000, 7000, 0.0, 0.16, 0.25]]],
	# Blown to pixels: a crack, a boom, then a broken-down arcade scale with sparks falling out of it.
	"obliterate": [0.95, 2.4, [["n", 14000, 5000, 0.0, 0.05, 0.9], ["t", 170, 26, 0.09, 0.62, 1.0], ["n", 7000, 160, 0.09, 0.40, 0.8],
		["q", 1568, 98, 0.10, 0.62, 0.34], ["q", 1046, 65, 0.16, 0.62, 0.22], ["q", 2093, 3136, 0.62, 0.05, 0.12], ["q", 1568, 2349, 0.71, 0.05, 0.10], ["q", 2637, 1760, 0.80, 0.07, 0.08]]],
	# Leaps: each with a whip of wind on the way up. David: stone grinding off the floor.
	"jump_duffel": [0.36, 1.2, [["t", 88, 150, 0.0, 0.13, 1.0], ["m", 900, 350, 0.0, 0.09, 0.8], ["h", 380, 1900, 0.03, 0.30, 0.75]]],
	# Ninja: almost only air, quick and thin.
	"jump_pincushion": [0.26, 1.0, [["h", 1100, 6500, 0.0, 0.17, 1.0], ["t", 520, 940, 0.0, 0.05, 0.14]]],
	# Dolphin: a wet pop and a rising chirp.
	"jump_mitten": [0.27, 1.0, [["t", 260, 760, 0.0, 0.06, 0.7], ["w", 1300, 2700, 0.03, 0.14, 0.38], ["h", 700, 3600, 0.02, 0.23, 0.65]]],
	# Kitsune: a bell and a flick of the tail.
	"jump_cosy": [0.27, 1.0, [["t", 659, 880, 0.0, 0.14, 0.42], ["t", 1319, 1760, 0.03, 0.12, 0.16], ["h", 800, 4200, 0.01, 0.24, 0.8]]],
	# The locals talking: one tiny chirp for each flap of the mouth. view/chatter.gd gives everyone their own pitch.
	"chirp_up": [0.3, 1.0, [["w", 760, 1120, 0.0, 0.055, 0.9], ["o", 400, 520, 0.0, 0.055, 0.35, 1.25]]],
	"chirp_down": [0.3, 1.0, [["w", 1080, 780, 0.0, 0.055, 0.9], ["o", 520, 400, 0.0, 0.055, 0.35, 1.25]]],
	"chirp_bend": [0.3, 1.0, [["w", 860, 980, 0.0, 0.055, 0.9], ["o", 460, 430, 0.0, 0.055, 0.35, 1.25]]],
	# The lift to the lair: a hum winding down, then a soft double chime.
	"lift": [0.4, 1.2, [["t", 160, 58, 0.0, 0.9, 0.9], ["m", 500, 120, 0.0, 0.8, 0.35], ["t", 988, 988, 0.85, 0.22, 0.3], ["t", 740, 740, 1.0, 0.35, 0.3]]],
	# Movement: soft and short, so it never covers the guns.
	"jump": [0.28, 1.0, [["t", 220, 460, 0.0, 0.11, 0.8], ["n", 2500, 700, 0.0, 0.06, 0.3]]],
	"air_jump": [0.3, 1.0, [["t", 340, 720, 0.0, 0.13, 0.8], ["n", 5000, 1500, 0.0, 0.09, 0.3]]],
	"wall_jump": [0.34, 1.1, [["t", 200, 520, 0.0, 0.12, 0.8], ["n", 3000, 500, 0.0, 0.07, 0.6]]],
	"land": [0.3, 1.2, [["t", 130, 60, 0.0, 0.08, 0.8], ["n", 1200, 200, 0.0, 0.08, 0.6]]],
	"spring": [0.5, 1.3, [["t", 160, 950, 0.0, 0.22, 0.9], ["t", 320, 1400, 0.04, 0.18, 0.4]]],
	"teleport": [0.5, 1.4, [["t", 1400, 220, 0.0, 0.22, 0.6], ["t", 220, 1500, 0.10, 0.24, 0.6], ["n", 8000, 2000, 0.0, 0.30, 0.3]]],
	"fall": [0.55, 1.4, [["t", 700, 80, 0.0, 0.45, 0.8], ["t", 90, 40, 0.30, 0.25, 0.8]]],
	# Defence and pickups.
	"block": [0.5, 1.5, [["t", 520, 780, 0.0, 0.18, 0.7], ["t", 1040, 1560, 0.0, 0.14, 0.3], ["n", 6000, 2000, 0.0, 0.05, 0.4]]],
	"reflect": [0.65, 1.8, [["t", 1500, 1450, 0.0, 0.30, 0.6], ["t", 2250, 2200, 0.0, 0.22, 0.4], ["n", 12000, 4000, 0.0, 0.04, 0.8]]],
	"bounce": [0.32, 1.2, [["t", 720, 380, 0.0, 0.08, 0.9]]],
	"shot_wall": [0.3, 1.3, [["t", 180, 90, 0.0, 0.06, 0.7], ["n", 2500, 500, 0.0, 0.07, 0.8]]],
	"reload": [0.32, 1.2, [["n", 7000, 3000, 0.0, 0.03, 0.9], ["n", 5000, 2000, 0.07, 0.04, 0.9], ["t", 600, 900, 0.07, 0.06, 0.4]]],
	"heal": [0.4, 1.0, [["t", 523, 523, 0.0, 0.16, 0.6], ["t", 659, 659, 0.07, 0.16, 0.6], ["t", 784, 784, 0.14, 0.22, 0.6]]],
	"pickup": [0.5, 1.1, [["t", 660, 660, 0.0, 0.10, 0.7], ["t", 990, 990, 0.06, 0.12, 0.7], ["t", 1320, 1320, 0.12, 0.20, 0.6]]],
	"pickup_spawn": [0.25, 1.0, [["t", 440, 660, 0.0, 0.22, 0.6], ["t", 880, 1320, 0.05, 0.18, 0.3]]],
	# The shark. Close to its water: two low notes, twice over. Then a rush of water as it charges, and jaws.
	"shark_near": [0.6, 1.6, [["t", 82, 80, 0.0, 0.22, 1.0], ["t", 87, 85, 0.24, 0.26, 1.0], ["t", 82, 80, 0.55, 0.22, 1.0], ["t", 87, 85, 0.79, 0.34, 1.0], ["t", 164, 160, 0.0, 0.18, 0.4], ["t", 174, 170, 0.24, 0.22, 0.4], ["t", 164, 160, 0.55, 0.18, 0.4], ["t", 174, 170, 0.79, 0.28, 0.4]]],
	"shark_charge": [0.7, 1.6, [["h", 300, 2200, 0.0, 0.65, 1.0], ["t", 58, 130, 0.0, 0.55, 0.8], ["m", 700, 200, 0.0, 0.5, 0.6]]],
	"chomp": [0.95, 2.6, [["n", 9000, 1500, 0.0, 0.05, 1.0], ["t", 210, 48, 0.0, 0.22, 1.0], ["n", 5000, 500, 0.09, 0.10, 0.8], ["m", 900, 120, 0.05, 0.45, 0.8], ["h", 1800, 400, 0.12, 0.4, 0.5]]],
	# Menus and announcements.
	"class_change": [0.42, 1.0, [["t", 1047, 1047, 0.0, 0.35, 0.6], ["t", 1319, 1319, 0.07, 0.35, 0.55], ["t", 1568, 1568, 0.14, 0.40, 0.5], ["t", 2093, 2093, 0.21, 0.55, 0.45], ["t", 523, 523, 0.0, 0.45, 0.3]]],
	"pick_move": [0.22, 1.0, [["t", 760, 700, 0.0, 0.04, 0.8], ["n", 5000, 3000, 0.0, 0.015, 0.4]]],
	"pick": [0.45, 1.2, [["t", 523, 523, 0.0, 0.10, 0.7], ["t", 1046, 1046, 0.07, 0.22, 0.7]]],
	"fight": [0.7, 1.8, [["t", 90, 40, 0.0, 0.35, 1.0], ["t", 440, 440, 0.0, 0.14, 0.5], ["t", 660, 660, 0.10, 0.14, 0.5], ["t", 880, 880, 0.20, 0.35, 0.6], ["n", 5000, 500, 0.0, 0.15, 0.4]]],
	"round_end": [0.55, 1.3, [["t", 784, 784, 0.0, 0.18, 0.6], ["t", 659, 659, 0.13, 0.18, 0.6], ["t", 523, 523, 0.26, 0.45, 0.7]]],
	"match_end": [0.7, 1.4, [["t", 523, 523, 0.0, 0.18, 0.6], ["t", 659, 659, 0.14, 0.18, 0.6], ["t", 784, 784, 0.28, 0.18, 0.6], ["t", 1046, 1046, 0.42, 0.75, 0.7], ["t", 523, 523, 0.42, 0.75, 0.4], ["t", 90, 45, 0.42, 0.40, 0.8]]],
	"fray_start": [0.7, 2.2, [["t", 110, 82, 0.0, 0.80, 0.8], ["t", 156, 116, 0.0, 0.80, 0.6], ["n", 800, 2500, 0.0, 0.80, 0.3]]],
}

func _init() -> void:
	var force := "force" in OS.get_cmdline_user_args()
	var neon := "neon" in OS.get_cmdline_user_args()
	_synth = neon
	var dir := "res://themes/neon/sfx/" if neon else "res://content/sfx/"
	var rng := RandomNumberGenerator.new()
	for n in SOUNDS:
		var path: String = dir + n + ".wav"
		if FileAccess.file_exists(path) and not force: continue
		rng.seed = hash(n)
		_save(path, SOUNDS[n], rng)
	quit()

func _save(path: String, spec: Array, rng: RandomNumberGenerator) -> void:
	var length := 0.0
	for l in spec[2]: length = maxf(length, l[3] + l[4])
	var mix := PackedFloat32Array()
	mix.resize(int(length * RATE))
	for l in spec[2]:
		var first := int(l[3] * RATE)
		var count := int(l[4] * RATE)
		var phase := 0.0
		var low := 0.0
		var lower := 0.0
		var held := 0.0
		for i in mini(count, mix.size() - first):
			var t := i / float(count)
			var hz: float = l[1] * pow(float(l[2]) / l[1], t)
			var v: float
			if l[0] == "t":
				phase += hz / RATE
				v = sin(phase * TAU)
				if _synth: v = v * 0.85 + sin(phase * 2.01 * TAU) * 0.15
			elif l[0] == "q":
				# An old console: a square wave whose pitch falls in ten steps, held to a coarse sample rate.
				phase += l[1] * pow(float(l[2]) / l[1], floorf(t * 10.0) / 9.0) / RATE
				v = 0.7 if fposmod(phase, 1.0) < 0.5 else -0.7
				if i % 7 != 0: v = held
				held = v
			elif l[0] == "w":
				phase += hz * (1.0 + 0.07 * sin(i / float(RATE) * TAU * 55.0)) / RATE
				v = sin(phase * TAU) * 0.85 + sin(phase * 2.0 * TAU) * 0.15
			elif l[0] in ["v", "o"]:
				# A voice saying "ah": harmonics shaped by the mouth. The seventh number is the size of the head, higher is smaller.
				phase += hz * (1.0 + 0.025 * sin(i / float(RATE) * TAU * 6.5)) / RATE
				v = 0.0
				for k in range(1, mini(30, int(5000.0 / hz)) + 1): v += sin(phase * k * TAU) / k * _mouth(hz * k / l[6], l[0] == "o")
			elif l[0] == "l":
				var k := 1.0 - exp(-TAU * hz / RATE)
				low += (rng.randf_range(-1, 1) - low) * k
				lower += (low - lower) * k * 0.35
				# Two slow ripples, a whole number of them to the loop.
				v = (low - lower) * 2.2 * (0.8 + 0.2 * sin(i / float(RATE) * TAU * 2.0 / 1.5))
			elif l[0] == "r":
				var k := 1.0 - exp(-TAU * hz / RATE)
				low += (rng.randf_range(-1, 1) - low) * k
				lower += (low - lower) * k * 0.08
				if rng.randf() < 90.0 / RATE: held = rng.randf_range(0.1, 0.5)
				held *= 0.9965
				phase += (1500.0 + 2500.0 * held) / RATE
				# One slow swell to the loop.
				v = (low - lower) * 1.8 * (0.9 + 0.1 * sin(i / float(RATE) * TAU / 6.0)) + sin(phase * TAU) * held * 0.16
			elif l[0] == "h":
				# Low-passed, with the rumble taken back out: what is left is the whoosh.
				var k := 1.0 - exp(-TAU * hz / RATE)
				low += (rng.randf_range(-1, 1) - low) * k
				lower += (low - lower) * k * 0.35
				v = (low - lower) * 2.2
			elif l[0] == "m":
				# Filtered twice, which takes the hiss right off.
				var k := 1.0 - exp(-TAU * hz / RATE)
				low += (rng.randf_range(-1, 1) - low) * k
				lower += (low - lower) * k
				v = lower * 3.0
			else:
				low += (rng.randf_range(-1, 1) - low) * (1.0 - exp(-TAU * hz / RATE))
				v = low * 1.6
				if l[0] == "s": v *= 0.35 + 0.65 * absf(sin(i / float(RATE) * TAU * 21.0))
			# Fast attack, curved decay, no click at either end.
			var env := minf(1.0, i / 60.0) * pow(1.0 - t, 2.2)
			if l[0] in ["w", "s"]: env = pow(sin(PI * t), 0.8)
			if l[0] == "h": env = pow(sin(PI * t), 1.6)
			if l[0] in ["l", "r"]: env = 1.0
			if l[0] in ["v", "o"]: env = minf(1.0, t / 0.1) * minf(1.0, (1.0 - t) / 0.4)
			mix[first + i] += v * l[5] * env
	# A loop: fold the last tenth of a second over the first, so there is no seam.
	if spec[2][0][0] in ["l", "r"]:
		var fold := int(0.1 * RATE)
		for i in fold: mix[i] = lerpf(mix[mix.size() - fold + i], mix[i], i / float(fold))
		mix.resize(mix.size() - fold)
	# Level the layers first, then warm them only slightly: hard saturation sounds like clipping.
	var raw := 0.001
	for v in mix: raw = maxf(raw, absf(v))
	var drive: float = 0.5 + (spec[1] - 1.0) * 0.3
	var peak := 0.001
	for i in mix.size():
		mix[i] = tanh(mix[i] / raw * drive) / tanh(drive)
		peak = maxf(peak, absf(mix[i]))
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size(): data.encode_s16(i * 2, int(mix[i] / peak * spec[0] * 0.7 * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.save_to_wav(path)

## How strongly a grinning "ah" lets each pitch through.
## Rounded lips let through only the low part.
func _mouth(hz: float, round_ := false) -> float:
	var g := 0.02 if round_ else 0.05
	var shape := [[360.0, 130.0, 1.6], [760.0, 160.0, 0.6], [2300.0, 300.0, 0.03]] if round_ else [[850.0, 220.0, 1.0], [1550.0, 260.0, 0.9], [2700.0, 400.0, 0.6]]
	for f in shape: g += exp(-pow((hz - f[0]) / f[1], 2.0)) * f[2] * hz / 500.0
	return g
