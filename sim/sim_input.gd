class_name SimInput extends RefCounted
## One player's input for one tick. Integers only, so it is cheap and exact to send online.
const JUMP := 1
const SHOOT := 2
const BLOCK := 4
const DASH := 8        # the dash button (controller square)
const PAD := 16        # this input is from a controller, which dashes by button and not by double tap
const TAUNT := 32     # looks and sound only: the simulation ignores it
const DONE := 64      # everyone has rated the level: the round need not wait any longer

var mx := 0       # -127..127
var my := 0       # -127..127, positive is down
var aim := 0      # 0..65535, a full turn
var buttons := 0

static func make(move: Vector2, aim_dir: Vector2, btns: int) -> SimInput:
	var i := SimInput.new()
	i.mx = clampi(roundi(move.x * 127.0), -127, 127)
	i.my = clampi(roundi(move.y * 127.0), -127, 127)
	i.aim = roundi(aim_dir.angle() / TAU * 65536.0) & 0xffff
	i.buttons = btns
	return i

func aim_dir() -> Vector2:
	return Vector2.from_angle(aim * TAU / 65536.0)

func to_array() -> PackedInt32Array:
	return PackedInt32Array([mx, my, aim, buttons])

static func from_array(a: PackedInt32Array) -> SimInput:
	var i := SimInput.new()
	i.mx = a[0]; i.my = a[1]; i.aim = a[2]; i.buttons = a[3]
	return i
