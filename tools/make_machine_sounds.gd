extends SceneTree
## Writes the two machine loops into content/sfx: the observatory's motor and the server room's bleeps.
##   godot --headless --path . -s tools/make_machine_sounds.gd
## Nothing in them breaks at the join: every tone fits a whole number of cycles, whatever runs past the end carries on
## at the start, and the noise is faded into itself.
const RATE := 22050
const NOTES := [440.0, 523.3, 587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7]      # they agree with each other in any order
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 11
	_save("observatory", _observatory(12.0), 0.3)
	_rng.seed = 24
	_save("servers", _servers(14.0), 0.3)
	quit()

func _blank(secs: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(secs * RATE))
	return a

## A soft hill, 1 at `mid` and 0 beyond `wide` seconds either side, going round the loop.
func _hill(t: float, mid: float, wide: float, secs: float) -> float:
	var d := absf(fposmod(t - mid + secs * 0.5, secs) - secs * 0.5)
	return 0.5 + 0.5 * cos(PI * d / wide) if d < wide else 0.0

## Air between two cutoffs, its end faded over its start.
func _air(n: int, low_hz: float, high_hz: float) -> PackedFloat32Array:
	var fold := RATE / 2
	var a := PackedFloat32Array()
	a.resize(n + fold)
	var top := 1.0 - exp(-TAU * high_hz / RATE)
	var bottom := 1.0 - exp(-TAU * low_hz / RATE)
	var x := 0.0
	var y := 0.0
	var z := 0.0
	for i in range(-RATE, n + fold):       # a second to settle first
		x += (_rng.randf_range(-1, 1) - x) * top
		y += (x - y) * top
		z += (y - z) * bottom
		if i >= 0: a[i] = y - z
	for i in fold:
		var k := i / float(fold)
		a[i] = a[i] * sqrt(k) + a[n + i] * sqrt(1.0 - k)
	a.resize(n)
	return a

## The dome's motor purrs, the telescope's sings quietly above it, and a gear ticks as they turn.
func _observatory(secs: float) -> PackedFloat32Array:
	var out := _blank(secs)
	var n := out.size()
	var speed := PackedFloat32Array()      # glides up, then later sinks and recovers
	var sum := 0.0
	for i in n:
		var t := i / float(RATE)
		speed.append(1.0 + 0.32 * _hill(t, 4.2, 1.9, secs) - 0.2 * _hill(t, 9.3, 1.5, secs))
		sum += speed[i]
	var air := _air(n, 300.0, 900.0)
	var turn := 0.0                        # 0 to 1, once round the loop, faster when the motor is
	var ticks := []
	for i in n:
		var a := turn * TAU
		var v := 0.0
		for h in [[1, 0.5], [2, 0.34], [3, 0.2], [4, 0.1], [6, 0.06]]: v += sin(a * 1056 * h[0]) * h[1]       # about 88 Hz
		v *= 0.85 + 0.15 * sin(a * 40)
		var sing := sin(a * 4224 + 0.5 * sin(a * 66)) + 0.3 * sin(a * 8448)                                # about 350 Hz
		v += sing * 0.16 * (0.75 + 0.25 * sin(a * 17))
		v += air[i] * 1.6 * (0.8 + 0.2 * sin(a * 132))
		out[i] = v * (0.75 + 0.25 * speed[i])
		var was := turn
		turn += speed[i] / sum
		if int(turn * 26.0) > int(was * 26.0) and ticks.size() < 25: ticks.append(i)
	ticks.append(0)
	for k in ticks.size(): _tick(out, ticks[k], 0.34 if k % 2 else 0.24, 1150.0 if k % 2 else 930.0)
	print("observatory: %d ticks" % ticks.size())
	return out

func _tick(out: PackedFloat32Array, at: int, loud: float, hz: float) -> void:
	for i in int(0.06 * RATE):
		var t := i / float(RATE)
		out[(at + i) % out.size()] += (sin(t * hz * TAU) + 0.4 * sin(t * hz * 1.52 * TAU)) * loud * minf(1.0, t / 0.002) * exp(-t * 85.0) * (1.0 - t / 0.06)

## Fans, and over them little groups of bleeps with gaps of every length between.
func _servers(secs: float) -> PackedFloat32Array:
	var out := _blank(secs)
	var n := out.size()
	var air := _air(n, 90.0, 420.0)
	for i in n:
		var t := i / float(RATE)
		out[i] = air[i] * 0.45 + (sin(t * 100.0 * TAU) * 0.035 + sin(t * 200.0 * TAU) * 0.018) * (0.9 + 0.1 * sin(t * TAU * 3.0 / secs))
	var count := 0
	var t := 0.4
	while t < secs - 0.8:
		var kind := _rng.randi() % 4
		var note := _rng.randi() % 5
		var loud := _rng.randf_range(0.16, 0.3)
		if kind == 0:                      # a bloop, sliding up or down
			var up := _rng.randf() < 0.5
			_bleep(out, t, 0.2, 260.0 if up else 520.0, 520.0 if up else 260.0, loud * 1.2)
			count += 1
			t += 0.2
		else:                              # a question, an answer, or one thing said over and over
			var gap := _rng.randf_range(0.1, 0.17)
			for k in _rng.randi_range(2, 5):
				var hz: float = NOTES[note if kind == 1 else (note + k * 3) % 5 if kind == 2 else _rng.randi() % NOTES.size()]
				_bleep(out, t, gap * 0.8, hz, hz, loud)
				count += 1
				t += gap
		t += _rng.randf_range(0.5, 2.0)
	print("servers: %d bleeps, %.1f a second" % [count, count / secs])
	return out

func _bleep(out: PackedFloat32Array, at: float, long: float, from: float, to: float, loud: float) -> void:
	var first := int(at * RATE)
	var phase := 0.0
	for i in int(long * RATE):
		var u := i / (long * RATE)
		phase += from * pow(to / from, u) / RATE
		var env := minf(1.0, u * long / 0.008) * pow(cos(u * PI * 0.5), 0.8)
		out[(first + i) % out.size()] += (sin(phase * TAU) + 0.16 * sin(phase * 2.0 * TAU) + 0.06 * sin(phase * 3.0 * TAU)) * loud * env

func _save(name_: String, mix: PackedFloat32Array, peak: float) -> void:
	var mean := 0.0
	for v in mix: mean += v / mix.size()
	var top := 0.001
	for v in mix: top = maxf(top, absf(v - mean))
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size(): data.encode_s16(i * 2, roundi((mix[i] - mean) / top * peak * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.save_to_wav("res://content/sfx/%s.wav" % name_)
