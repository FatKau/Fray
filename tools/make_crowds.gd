extends SceneTree
## Writes the two crowds heard behind the lobby's gates into content/sfx, each one a loop without a seam.
##   godot --headless --path . -s tools/make_crowds.gd
## Everything is laid on a ring: a voice that runs past the end goes on at the start, and every filter and echo is run
## round twice with only the second lap kept, so the start already holds what rings on from the end.
const RATE := 22050
const TABLE := 512
const LEVEL := 0.11             # how strong the free-for-all is on average
## What each vowel lets through: [Hz, width, strength].
const VOWELS := {
	"aah": [[800.0, 200.0, 1.0], [1300.0, 240.0, 0.7], [2600.0, 400.0, 0.3]],
	"ohh": [[470.0, 150.0, 1.2], [840.0, 180.0, 0.6], [2400.0, 350.0, 0.08]],
	"woo": [[340.0, 130.0, 1.4], [780.0, 170.0, 0.4], [2300.0, 350.0, 0.05]],
}
var _rng := RandomNumberGenerator.new()
var _mix: PackedFloat32Array

func _init() -> void:
	_free_for_all()
	_temple()
	quit()

func _between(a: float, b: float) -> float: return _rng.randf_range(a, b)

func _start(seconds: float, seed_: int) -> void:
	_rng.seed = seed_
	_mix = PackedFloat32Array()
	_mix.resize(int(seconds * RATE))

## Rowdy and loose: people shout whenever they like, and now and then something happens that many of them like.
func _free_for_all() -> void:
	const LONG := 14.0
	_start(LONG, 4101)
	var moments := [[2.1, 1.0], [6.4, 0.6], [9.6, 0.85]]
	_wash(900.0, 0.16, moments, 1.1)
	for i in 170: _anyone(_between(0.0, LONG), _between(0.25, 0.6))
	for m in moments:
		for i in int(34 * m[1]): _anyone(m[0] + _rng.randfn(0.0, 0.55), _between(0.3, 0.75))
	for i in 90: _clap(_between(0.0, LONG), _between(0.1, 0.35))
	for m in moments:
		for i in int(40 * m[1]): _clap(m[0] + 0.7 + absf(_rng.randfn(0.0, 0.8)), _between(0.15, 0.4))
	_whistle(3.0, 0.8)
	_whistle(10.7, 0.55)
	_save("cheer_ffa", 2900.0, LEVEL)

func _anyone(at: float, loud: float) -> void:
	var deep := _rng.randf() < 0.6
	var hz := _between(150, 270) if deep else _between(270, 450)
	var head := _between(0.88, 1.05) if deep else _between(1.05, 1.22)
	if _rng.randf() < 0.3: _voice("woo", at, _between(0.5, 1.1), hz * 1.25, head, loud * 0.9, _between(1.25, 1.6))
	else: _voice("aah", at, _between(0.6, 1.7), hz, head, loud, _between(1.05, 1.25))

## The same sort of people, but they cheer together in slow waves, and the far side answers the near one.
func _temple() -> void:
	const LONG := 15.0
	_start(LONG, 7207)
	# When, how strongly, and whether it is the far side.
	var waves := [[1.6, 1.0, false], [4.9, 0.75, true], [8.9, 0.85, false], [12.0, 0.7, true]]
	_wash(560.0, 0.16, waves, 1.3)
	for i in 170: _choir(i * LONG / 170.0 + _between(0.0, 0.3), _between(0.22, 0.5), _rng.randf() < 0.5)
	for w in waves:
		for i in int(40 * w[1]): _choir(w[0] - 0.7 + _rng.randfn(0.0, 0.3), _between(0.3, 0.65), w[2])
	for i in 45: _clap(_between(0.0, LONG), _between(0.06, 0.2))
	# Low voices carry less, so these are a little stronger to sound as loud.
	_save("cheer_temple", 2300.0, LEVEL * 1.15)

func _choir(at: float, loud: float, far: bool) -> void:
	var deep := _rng.randf() < 0.7
	var hz := (_between(115, 210) if deep else _between(210, 340)) * (0.89 if far else 1.0)
	var head := (_between(0.86, 1.02) if deep else _between(1.02, 1.16)) * (0.95 if far else 1.0)
	_voice("aah" if _rng.randf() < 0.12 else "ohh", at, _between(1.3, 2.6), hz, head, loud * (0.8 if far else 1.0), _between(1.04, 1.16))

## One person: the mouth opens from "oo" into the vowel, while the voice climbs by `lift` and sinks again.
func _voice(vowel: String, at: float, length: float, hz: float, head: float, loud: float, lift: float) -> void:
	var shut := _cycle("woo", hz, head)
	var open := _cycle(vowel, hz * lift, head)
	var first := int(at * RATE)
	var count := int(length * RATE)
	var phase := _rng.randf()
	var shake := _between(4.2, 6.8)
	var deep := _between(0.004, 0.02)
	var turn := _rng.randf() * TAU
	var peak := _between(0.25, 0.5)
	var rise := _between(0.1, 0.22)
	var wander := 0.0
	for i in count:
		var t := i / float(count)
		# Nobody holds a note quite steady.
		if i % 256 == 0: wander = wander * 0.9 + _between(-0.004, 0.004)
		var climb := sin(PI * 0.5 * t / peak) if t < peak else cos(PI * 0.5 * (t - peak) / (1.0 - peak))
		phase = fposmod(phase + hz * lerpf(0.92, lift, climb) * (1.0 + wander + deep * sin(turn + i * TAU * shake / RATE)) / RATE, 1.0)
		var k := int(phase * TABLE)
		var env := smoothstep(0.0, rise, t) * smoothstep(1.0, 0.45, t)
		_mix[posmod(first + i, _mix.size())] += lerpf(shut[k], open[k], smoothstep(0.0, 0.25, t)) * env * loud

## One turn of a voice, all of them equally strong. Worked out beforehand, as there are hundreds of voices.
func _cycle(vowel: String, hz: float, head: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(TABLE)
	var power := 0.0
	for k in range(1, int(4500.0 / hz) + 1):
		var g := 0.04
		for f in VOWELS[vowel]: g += exp(-pow((hz * k / head - f[0]) / f[1], 2.0)) * f[2]
		g /= sqrt(k)
		power += g * g * 0.5
		# Each overtone starts somewhere else, or they would all peak at once and buzz.
		var off := _rng.randf() * TAU
		for i in TABLE: out[i] += sin(off + TAU * k * i / TABLE) * g
	for i in TABLE: out[i] /= sqrt(power)
	return out

## Hundreds more, too far off to tell apart: a band of noise that swells with every moment and falls back slowly.
func _wash(hz: float, loud: float, moments: Array, slow: float) -> void:
	var n := _mix.size()
	var air := PackedFloat32Array()
	air.resize(n)
	for i in n: air[i] = _between(-1, 1)
	air = _pass(_pass(air, hz * 1.6, false), hz * 0.6, true)
	for i in n:
		var t := i / float(RATE)
		var swell := 0.45 + 0.08 * sin(TAU * 3.0 * i / n) + 0.06 * sin(TAU * 7.0 * i / n + 1.0)
		for m in moments:
			var since := fposmod(t - m[0] + n / float(RATE) * 0.5, n / float(RATE)) - n / float(RATE) * 0.5
			swell += m[1] * exp(-pow(since / (slow * (0.6 if since < 0.0 else 1.3)), 2.0))
		_mix[i] += air[i] * swell * loud * 10.0

func _clap(at: float, loud: float) -> void:
	var tone := 1.0 - exp(-TAU * _between(1100, 2200) / RATE)
	var fade := _between(0.007, 0.016) * RATE
	var low := 0.0
	var lower := 0.0
	for i in int(fade * 6.0):
		low += (_between(-1, 1) - low) * tone
		lower += (low - lower) * tone * 0.4
		_mix[posmod(int(at * RATE) + i, _mix.size())] += (low - lower) * 12.0 * loud * minf(1.0, i / 12.0) * exp(-i / fade)

## Two fingers in the mouth: up, over and down.
func _whistle(at: float, loud: float) -> void:
	var count := int(0.75 * RATE)
	var phase := 0.0
	for i in count:
		var t := i / float(count)
		phase += (1450.0 + 650.0 * sin(PI * pow(t, 0.8)) + 12.0 * sin(t * 40.0)) / RATE
		_mix[posmod(int(at * RATE) + i, _mix.size())] += sin(phase * TAU) * pow(sin(PI * t), 0.7) * loud

## Lets through what is below hz, or with `high` what is above it. Two laps, for the seam.
func _pass(from: PackedFloat32Array, hz: float, high: bool) -> PackedFloat32Array:
	var w := TAU * hz / RATE
	var a := sin(w) / sqrt(2.0)
	var c := cos(w)
	var b1 := -(1.0 + c) if high else 1.0 - c
	var b0 := absf(b1) * 0.5
	var out := from.duplicate()
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for lap in 2:
		for i in from.size():
			var x := from[i]
			var y := (b0 * (x + x2) + b1 * x1 + 2.0 * c * y1 - (1.0 - a) * y2) / (1.0 + a)
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			out[i] = y
	return out

## The stone hall between them and us: some of every sound arrives late and blurred.
func _hall(from: PackedFloat32Array) -> PackedFloat32Array:
	var n := from.size()
	var out := from.duplicate()
	for d in [811, 1031, 1277, 1523]:
		var back := PackedFloat32Array()
		back.resize(n)
		var dull := 0.0
		for lap in 2:
			for i in n:
				dull += (back[posmod(i - d, n)] - dull) * 0.5
				back[i] = from[i] + dull * 0.78
		for i in n: out[i] += (back[i] - from[i]) * 0.3
	return out

func _save(name_: String, dull: float, level: float) -> void:
	# Far away: no hiss, no rumble.
	_mix = _pass(_pass(_pass(_hall(_mix), dull, false), dull * 1.3, false), 110.0, true)
	var power := 0.0
	for v in _mix: power += v * v
	var gain := level / sqrt(power / _mix.size())
	var data := PackedByteArray()
	data.resize(_mix.size() * 2)
	# Leaves all but the loudest peaks alone.
	for i in _mix.size(): data.encode_s16(i * 2, int(roundf(tanh(_mix[i] * gain) * 32000)))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.save_to_wav("res://content/sfx/%s.wav" % name_)
