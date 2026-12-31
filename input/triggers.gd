class_name Triggers extends RefCounted
## Adaptive triggers on PS5 controllers: every gun has its own pull. Godot has no way to set them, so a small
## program, input/triggers/triggers.exe, does it (Windows only). Without it, or on any other controller, nothing happens.
const HELPER := "res://input/triggers/triggers.exe"
const SONY := ["3302", "3570"]         # DualSense, DualSense Edge
const RECOIL := 90                     # ms of kick after a shot
## Where the trigger starts to resist, where it gives way (tenths of its travel, a shot goes at 4) and how hard, 1 to 8.
const GUNS := {
	"duffel": [2, 5, 8],               # David: a slow, heavy wall of air
	"pincushion": [3, 4, 5],           # Shinobi: a short, light flick
	"mitten": [2, 4, 4],               # Dolphin: soft and springy
	"cosy": [2, 4, 6]}                 # Kitsune: a clean click
const LIMP := "0500000000000000000000"
static var _pipe: FileAccess
static var _off := false               # no helper to be had
static var _sent := {}                 # "serial side" -> the effect it has now
static var _kick := {}                 # pad -> when its recoil ends, in ms
static var _bump := {}                 # the same for a shot turned away by the shield

static func _hex(bytes: Array) -> String:
	var b := PackedByteArray(bytes)
	b.resize(11)
	return b.hex_encode()

## Resists from one point, then gives way at another, like a real trigger breaking.
static func snap(from: int, to: int, force: int) -> String:
	var zones := (1 << from) | (1 << to)
	return _hex([0x25, zones & 255, zones >> 8, clampi(force, 1, 8) - 1])

## A firm push back from one point to the end of the pull.
static func wall(from: int, force: int) -> String:
	var s := shake(from, force, 1)
	return "21" + s.substr(2, 12) + "00000000"

## Shakes from one point to the end of the pull.
static func shake(from: int, force: int, hz: int) -> String:
	var zones := 0
	var forces := 0
	for i in range(from, 10):
		zones |= 1 << i
		forces |= (clampi(force, 1, 8) - 1) << (3 * i)
	return _hex([0x26, zones & 255, zones >> 8, forces & 255, forces >> 8 & 255, forces >> 16 & 255, forces >> 24 & 255, 0, 0, clampi(hz, 1, 255)])

## How this fighter's gun pulls right now.
static func feel(f: SimFighter, kicking := false) -> String:
	if f.ammo <= 0 and not kicking: return LIMP               # empty: nothing to pull against until it reloads
	var gun: Array = GUNS.get(f.class_id, GUNS.cosy)
	# Harder hitting means a heavier pull, whatever it is that made it so.
	var force := clampi(gun[2] + roundi(log(maxf(0.1, f.stats.damage / Tuning.BASE.damage)) / log(2.0) * 2.0), 1, 8)
	var gap: float = f.stats.fire_gap * (0.5 if f.buffs.rapid > 0 else 1.0)
	if gap < 0.16: return shake(3, clampi(force + 2, 3, 6), roundi(1.0 / gap))     # a machine gun rattles
	return shake(3, clampi(force, 3, 8), 28) if kicking else snap(gun[0], gun[1], force)

## The shield is something solid to lean on while it is ready, hums while it is up, jolts when it turns a shot
## away, and is loose until it has recharged.
static func guard(f: SimFighter, bumped := false) -> String:
	if bumped: return shake(1, 8, 18)
	if f.block_t > 0: return shake(2, 3, 45)
	return LIMP if f.block_cd > 0 else wall(3, 6)

## Call every frame. off: no one is shooting, so all triggers go loose.
static func follow(sim: Sim, sources: Array, frozen: Dictionary, off := false) -> void:
	if _off: return
	for i in sources.size():
		var dev := sources[i] as LocalInput
		if dev == null or dev.kind != "pad": continue
		var f := sim.fighters[i]
		var idle: bool = off or frozen.has(i) or not f.alive or sim.phase != Sim.Phase.FIGHT
		var now := Time.get_ticks_msec()
		var binds := Binds.of("pad")
		for side in [["R", JOY_AXIS_TRIGGER_RIGHT], ["L", JOY_AXIS_TRIGGER_LEFT]]:
			var code := "a:%d" % side[1]
			var effect := LIMP
			if idle: pass
			elif code in binds.get("shoot", []): effect = feel(f, _kick.get(dev.pad, 0) > now)
			elif code in binds.get("block", []): effect = guard(f, _bump.get(dev.pad, 0) > now)
			_send(dev.pad, side[0], effect)

static func kick(dev: Variant) -> void:
	if dev is LocalInput and dev.kind == "pad": _kick[dev.pad] = Time.get_ticks_msec() + RECOIL

static func bump(dev: Variant) -> void:
	if dev is LocalInput and dev.kind == "pad": _bump[dev.pad] = Time.get_ticks_msec() + RECOIL * 2

static func _send(pad: int, side: String, effect: String) -> void:
	var info := Input.get_joy_info(pad)
	if str(info.get("vendor_id", "")) != "1356" or not str(info.get("product_id", "")) in SONY: return
	var key := "%s %s" % [str(info.get("serial_number", "")).to_lower(), side]
	if _sent.get(key, LIMP) == effect: return
	if _pipe == null and not _begin(): return
	_sent[key] = effect
	_pipe.store_line("%s %s" % [key, effect])
	_pipe.flush()

static func _begin() -> bool:
	var path := ProjectSettings.globalize_path(HELPER)
	# In an exported game it is packed away inside, where Windows cannot start it.
	if OS.get_name() == "Windows" and OS.has_feature("template") and FileAccess.file_exists(HELPER):
		path = ProjectSettings.globalize_path("user://triggers.exe")
		if FileAccess.get_md5(path) != FileAccess.get_md5(HELPER):
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f != null: f.store_buffer(FileAccess.get_file_as_bytes(HELPER))
			f = null
	if OS.get_name() != "Windows" or not FileAccess.file_exists(path):
		_off = true
		return false
	_pipe = OS.execute_with_pipe(path, []).get("stdio")
	_off = _pipe == null
	return not _off

## The helper lets go of every trigger when its line to the game closes.
static func stop() -> void:
	if _pipe != null: _pipe.close()
	_pipe = null
	_sent.clear()
	_kick.clear()
	_bump.clear()
