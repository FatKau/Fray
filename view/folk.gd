class_name Folk extends Node2D
## The locals of the lobby. They stroll about their own stretch of it, stop to look at anyone who comes near, and say
## what is in content/hub/voices. Nothing bumps into them, but shots and blasts hurt them:
## they burst like a fighter and are back a few seconds later. That is worked out here, outside the match's own rules.
## Their art is made like the fighters' (tools/make_folk.gd) and moves with the same FighterSkin.
## The Hub keeps them from one rebuild of its world to the next. Feet at the origin.
const WHO := {                 # where each one wanders, and how fast (px a second)
	"frog": {"from": -400.0, "to": 1500.0, "pace": 44.0},
	"wizard": {"from": -420.0, "to": 560.0, "pace": 21.0},
	"mouse": {"from": 950.0, "to": 2960.0, "pace": 50.0},
	"lady": {"from": 3975.0, "to": 4305.0, "pace": 30.0},      # the Firing Range's target: see host
	"sage": {"from": -400.0, "to": 4440.0, "pace": 105.0},
}
const NEAR := 135.0            # someone this close gets their attention
const EARSHOT := 650.0         # and this close, they may hear one talking to itself
const LOOK := {                # rim light, lit parts, and how high the head comes
	"frog": [Color("46ffa0"), Color("ff3f6a"), 92.0],
	"wizard": [Color("b58cff"), Color("ffcf4a"), 122.0],
	"lady": [Color("ff7fe0"), Color("ffd97a"), 126.0],
	"mouse": [Color("5fe6ff"), Color("ffb84a"), 94.0],
	"sage": [Color("b6ff5a"), Color("ff6ad5"), 100.0],
}
const HP := 100.0
const AWAY := 4.0              # seconds before a dead one is back
const RECENT := 10             # bubbles that nobody repeats
static var _lately: Array = []
static var voices := "res://content/hub/voices/"      # one folder of recordings each: .wav, .ogg or .mp3

var id := ""
var x := 0.0                   # on the first lap
var garden: Garden
var voice := AudioStreamPlayer.new()      # belongs to the Hub, so a rebuild does not cut a line short
var chatter: Chatter           # chirps for the lines nobody has recorded
var skin: FighterSkin
var lines: Array = []          # {text, sound}; either may be missing
var ouch: Array = []           # said when hit
var again: Array = []          # and on coming back
var hp := HP
var gone := 0.0                # seconds until it is back
var _safe := 0.0               # nothing hurts it just after
var _sore := 0.0               # seconds since it was last hit, counting down from 5
var _flash := 0.0
var _left: Array = []          # not said yet this time round
var _words := ""
var _show := 0.0               # seconds the bubble has left
var _bubble := Node2D.new()
var _hands: Array[Sprite2D] = []
var _faces: Array[Texture2D] = []         # everyday, talking
var _gag := ""                 # "rude" while the frog is being rude
var _gag_t := 0.0
var _next_gag := 5.0
var laters: Array = []         # the wizard's parting words
var host: SimFighter           # a fighter to be, rather than walking about on its own: it takes the hits and does the moving
var stand: FighterView         # and what draws it
var often: Array = []          # favourites, said every other time or so
var fx: FxHub                  # the match's effects
var _fuse := 0.0               # seconds until the wizard goes up
var _next_fuse := 45.0
var _fire := Node2D.new()
var _cane: Sprite2D
var _y := 0.0                  # where its feet are
var _route: Array = []         # parkour still to do: spots to reach, by a hop or a jog
var _bound := false            # on the way to start some
var _next_run := 30.0
var _from := Vector2.ZERO
var _hop := 0.0                # how far through this hop or jog
var _air := ""
var _spin := 0.0               # how far round the cane is
var _twirl := 0.0              # turns still to go
var _t := 0.0
var _way := 1.0
var _goal := 0.0
var _rest := 1.0
var _move := 0.0               # 0 standing, 1 walking
var _heed := 0.0               # seconds of attention left
var _bored := 0.0              # and before it can be caught again
var _cheer := 0.0
var _quiet := 3.0              # seconds until it may speak again
var _rng := RandomNumberGenerator.new()

func _init(who: String) -> void:
	id = who
	chatter = Chatter.new(id)
	add_child(chatter)
	texture_filter = TEXTURE_FILTER_NEAREST
	_rng.randomize()
	x = _rng.randf_range(WHO[id].from, WHO[id].to)
	_goal = x
	_way = 1.0 if _rng.randf() < 0.5 else -1.0
	var all := repertoire(id)
	lines = all.lines
	ouch = all.hurt
	again = all.back
	often = all.often
	laters = all.laters
	_next_fuse = _rng.randf_range(35.0, 80.0)
	var dir := "res://themes/neon/folk/" + id + "/"
	skin = look(id)
	skin.position.y = -36.0
	add_child(skin)
	_faces = [load(dir + "face.png"), load(dir + "talk.png")]
	if ResourceLoader.exists(dir + "hand.png"):
		for i in 2:
			var h := Sprite2D.new()
			h.texture = load(dir + "hand.png")
			h.scale = Vector2(0.5, 0.5)
			add_child(h)
			_hands.append(h)
	if ResourceLoader.exists(dir + "cane.png"):
		_cane = Sprite2D.new()
		_cane.texture = load(dir + "cane.png")
		_cane.scale = Vector2(0.5, 0.5)
		add_child(_cane)
	_fire.draw.connect(_draw_fire)
	add_child(_fire)
	_bubble.draw.connect(_draw_bubble)
	_bubble.z_index = 6
	add_child(_bubble)

func _ready() -> void:
	x = _spot(_anywhere)
	_goal = x
	finish(skin, id)

static func look(who: String) -> FighterSkin: return load("res://themes/neon/folk/%s/skin.tscn" % who).instantiate()

## Once it is in the tree: colours, and hats, veils and daggers, which are layers like the fighters' outfits.
static func finish(s: FighterSkin, who: String) -> void:
	s.set_dye(LOOK[who][0])
	s._wear_gear("own")
	s._param("skin_trim", LOOK[who][1])

## From here on it is this fighter, seen through this view.
func inhabit(f: SimFighter, v: FighterView) -> void:
	host = f
	stand = v
	hp = f.hp / f.stats.max_hp * HP
	gone = 0.0 if f.alive else 1.0
	skin.visible = false
	v.become(id)

static func _plain(s: String) -> String: return RegEx.create_from_string("[^a-z0-9]").sub(s.to_lower(), "", true)

## Its bubbles and its recordings, paired up where a file is named after a line.
static func repertoire(who: String) -> Dictionary:
	var out := {"lines": [], "hurt": [], "back": [], "laters": [], "often": []}
	var file := voices.path_join("lines.json")
	if FileAccess.file_exists(file):
		var d = JSON.parse_string(FileAccess.get_file_as_string(file))
		if d is Dictionary:
			for part in [["anyone", "lines"], [who, "lines"], ["hurt", "hurt"], ["back", "back"], ["laters", "laters"], [who + "_often", "often"]]:
				for w in d.get(part[0], []): if not w in d.get(who + "_skips", []): out[part[1]].append({"text": str(w), "sound": null})
	var heard := recordings(who)
	for name_ in heard:
		var match_: Array = (out.lines + out.hurt + out.back + out.laters + out.often).filter(func(l): return _plain(l.text) == _plain(name_))
		if match_.is_empty(): out.lines.append({"text": "", "sound": heard[name_]})
		else: match_[0].sound = heard[name_]
	return out

## File name without its ending -> sound.
static func recordings(who: String) -> Dictionary:
	var out := {}
	var dir := voices.path_join(who)
	var seen := {}
	if not DirAccess.dir_exists_absolute(dir): return out
	for f in DirAccess.get_files_at(dir):
		var file := dir.path_join(f.trim_suffix(".import"))
		if seen.has(file) or not file.get_extension().to_lower() in ["wav", "ogg", "mp3"]: continue
		seen[file] = true
		var s: AudioStream
		if ResourceLoader.exists(file): s = load(file)
		else:      # dropped in while Godot was closed, so not imported yet
			match file.get_extension().to_lower():
				"wav": s = AudioStreamWAV.load_from_file(file)
				"ogg": s = AudioStreamOggVorbis.load_from_file(file)
				"mp3": s = AudioStreamMP3.load_from_file(file)
		if s != null: out[file.get_file().get_basename()] = s
	return out

static func ground(at: float) -> float:
	for s in Hub.SLOPES:
		if at > s[0].x and at < s[1].x: return lerpf(s[0].y, s[1].y, (at - s[0].x) / (s[1].x - s[0].x))
	return Ruins.LOW if at >= 880.0 and at <= 3560.0 else Ruins.HIGH

## Every line comes round once before any is repeated, and one that somebody has just used waits its turn.
func say() -> void:
	if lines.is_empty() or not voice.is_inside_tree(): return
	if not often.is_empty() and _rng.randf() < 0.5 and not often.any(func(l): return l.text == _words):
		_speak(_pick(often))
		return
	if _left.is_empty(): _left = lines.duplicate()
	var fresh := _left.filter(func(l): return l.text == "" or not l.text in _lately)
	# Down to what the others have just said: start the round again, without those.
	if fresh.is_empty():
		_left = lines.duplicate()
		fresh = _left.filter(func(l): return l.text == "" or not l.text in _lately)
	var l: Dictionary = _pick(fresh if not fresh.is_empty() else _left)
	_left.erase(l)
	_speak(l)

func _pick(from: Array) -> Dictionary: return from[_rng.randi() % from.size()]

func _speak(l: Dictionary) -> void:
	if not voice.is_inside_tree(): return
	if l.text != "":
		_lately.erase(l.text)
		_lately.append(l.text)
		if _lately.size() > RECENT: _lately.pop_front()
	voice.stop()
	voice.stream = l.sound
	if l.sound != null: voice.play()
	_words = l.text
	_show = maxf(2.6, 1.2 + _words.length() * 0.07) if _words != "" else 0.0

## Where it can be hit, hat and all.
func body() -> Rect2: return Rect2(x - 27.0, _y - LOOK[id][2] * 0.86, 54.0, LOOK[id][2] * 0.86)

## True if it was there to be hurt. dir is the way the shot was going.
func hurt(damage: float, dir: Vector2) -> bool:
	if gone > 0.0 or _safe > 0.0: return false
	hp -= damage
	_flash = 1.0
	_sore = 5.0
	skin.squash(0.3)
	if hp <= 0.0:
		_die(dir)
		return true
	_heed = 0.0
	_gag = ""
	if not ouch.is_empty() and _show < 2.0 and _fuse <= 0.0: _speak(_pick(ouch))
	return true

func _die(dir: Vector2) -> void:
	var at := position + Vector2(0, -36)
	fx.play({"type": "burst", "pos": at, "dir": dir}, LOOK[id][0])
	skin.set_flash(0.0)
	skin.set_wear(0.35)
	for s in [skin.body, _cane] + skin.gear + _hands: Burst.spawn(fx, s, dir)
	voice.stop()
	chatter.stop()
	_show = 0.0
	_gag = ""
	gone = AWAY
	_fuse = 0.0
	_route.clear()
	_bound = false
	_air = ""
	visible = false

const ROOM := 420.0            # beyond this, more distance is no better
## The roomiest of a few places: away from where the others are or are heading. Not strict, so paths still cross.
func _spot(suggest: Callable) -> float:
	var best := x
	var most := -INF
	for i in 5:
		var at: float = suggest.call()
		var room := ROOM
		for n in get_parent().get_children():
			if n is Folk and n != self and n.gone <= 0.0: room = minf(room, minf(absf(n._goal - at), absf(n.x - at) + 60.0))
		room += _rng.randf_range(0.0, 90.0)
		if room > most:
			most = room
			best = at
	return best

func _anywhere() -> float: return _rng.randf_range(WHO[id].from, WHO[id].to)

## Back somewhere along its own stretch, good as new.
func _return() -> void:
	gone = 0.0
	hp = HP
	_flash = 0.0
	_sore = 0.0
	_safe = 1.0
	_heed = 0.0
	_bored = 6.0
	_quiet = 20.0
	x = _spot(_anywhere)
	_goal = x
	_rest = 3.0
	# New scraps of the old one may still be falling with this material: it only gets repaired now.
	skin.set_wear(0.0)
	skin.set_flash(0.0)
	skin.squash(-0.7)
	visible = true
	if not again.is_empty(): _speak(_pick(again))

func talking() -> bool: return voice.playing or _show > 0.0

## Takes after its fighter. False while that is dead.
func _follow() -> bool:
	x = Garden.nearest(host.pos.x, 4140.0)
	_goal = x
	position = host.pos + Vector2(0, host.half.y)
	visible = host.alive
	if not host.alive:
		if gone <= 0.0:
			voice.stop()
			chatter.stop()
			_show = 0.0
		gone = 1.0
		return false
	var now: float = host.hp / host.stats.max_hp * HP
	if gone > 0.0:
		gone = 0.0
		if not again.is_empty(): _speak(_pick(again))
	elif now < hp - 1.0 and not ouch.is_empty() and _show < 2.0: _speak(_pick(ouch))
	hp = now
	return true

func _process(dt: float) -> void:
	_t += dt
	if host != null:
		if not _follow(): return
	elif gone > 0.0:
		gone -= dt
		if gone > 0.0: return
		_return()
	_safe -= dt
	_sore -= dt
	if host == null and _sore <= 0.0 and hp < HP: hp = minf(HP, hp + dt * 40.0)
	_flash = move_toward(_flash, 0.0, dt * 7.0)
	skin.set_flash(_flash * 0.8)
	skin.set_wear(clampf(1.0 - hp / HP, 0.0, 1.0) * 0.6)
	queue_redraw()
	var talking := talking()
	_show = maxf(_show, 0.3) if voice.playing and _words != "" else _show - dt
	var closest := INF
	var away := INF                # the same, however far above or below
	var side := 0.0
	var folk: Array = garden.sim.fighters
	for i in folk.size() - 1:      # the last is the practice target
		var gap := Garden.nearest(folk[i].pos.x, x) - x
		away = minf(away, Vector2(gap, folk[i].pos.y - position.y).length())
		if absf(folk[i].pos.y - position.y) < 260.0 and absf(gap) < closest:
			closest = absf(gap)
			side = signf(gap)
	voice.volume_db = lerpf(0.0, -26.0, clampf((closest - 250.0) / 900.0, 0.0, 1.0))
	_bored -= dt
	_heed -= dt
	if not talking: _quiet -= dt
	var alone: bool = not get_parent().get_children().any(func(n): return n is Folk and n != self and n.talking())
	if closest < NEAR and _bored <= 0.0:
		_heed = 4.5
		_bored = 13.0
		if _quiet <= 6.0 and alone and not talking:
			say()
			_quiet = 14.0
	elif closest < EARSHOT and _quiet <= 0.0 and alone and not talking:
		say()
		_quiet = _rng.randf_range(25.0, 50.0)
	var still := _heed > 0.0 or talking and closest < EARSHOT
	if still and closest < NEAR * 1.6 and side != 0.0 and closest > 12.0: _way = side
	_cheer = move_toward(_cheer, 1.0 if _heed > 0.0 else 0.0, dt * 4.0)
	var going := false
	if id == "sage" and _route.is_empty():
		_next_run -= dt
		if _next_run <= 0.0 and not _bound and x > 2640.0:
			_bound = true
			_rest = 0.0
			_goal = RUN[0].x if x < 4140.0 else RUN[-1].x
	if not _route.is_empty(): going = _parkour(dt)
	elif host == null and not still:
		if _rest > 0.0: _rest -= dt
		elif _bound and absf(_goal - x) < 3.0: _set_off()
		elif absf(_goal - x) < 3.0:
			_rest = _rng.randf_range(2.0, 7.0)
			# A little way on, more often than across the whole stretch. Someone brisk goes further.
			var far: float = 520.0 * maxf(1.0, WHO[id].pace / 50.0)
			_goal = _spot(func(): return clampf(x + _rng.randf_range(120.0, far) * (1.0 if _rng.randf() < 0.5 else -1.0), WHO[id].from, WHO[id].to))
		else:
			going = true
			_way = signf(_goal - x)
			x += _way * WHO[id].pace * dt
	_move = move_toward(_move, 1.0 if going else 0.0, dt * 5.0)
	if host == null:
		if _route.is_empty(): _y = ground(x)
		position = Vector2(garden._by_cam(x), _y)
	_pose(dt, going, closest, away)

func _pose(dt: float, going: bool, closest: float, away: float) -> void:
	if id == "frog": _antics(dt, closest)
	if id == "wizard" and _combust(dt, closest): return
	# Their stride is the fighters' own, slowed to a stroll.
	skin.animate(_air if _air != "" else "run" if going else "idle", Vector2(_way * 40.0, 0), Vector2(_way * 0.4, 0), dt * (WHO[id].pace / 88.0 if going else 0.8))
	var mouth := talking() and Chatter.flap(_t) and (_show > 0.5 or voice.playing)
	chatter.mouth(mouth and voice.stream == null, away)
	skin._plain = _faces[1 if mouth else 0]
	skin.face.texture = skin._plain
	if stand != null: stand.skin._plain = skin._plain
	var bob := sin(_t * 2.6) * 1.5
	if _cane != null: _swagger(dt)
	if id == "frog":
		var up := smoothstep(0.0, 1.0, maxf(_cheer, 1.0 if _gag == "rude" else 0.0))
		for i in 2:
			var s := i * 2.0 - 1.0
			_hands[i].flip_h = s < 0.0
			var low := Vector2(s * 31.0 + sin(_t * 8.5 + i * PI) * 4.0 * _move, -24.0 + bob)
			var high := Vector2(s * 41.0, -50.0 + sin(_t * 9.0 + i) * 2.5)
			_hands[i].position = low.lerp(high, up)
	_bubble.position = Vector2(0, -LOOK[id][2] - (9.0 if hp < HP else 0.0))
	_bubble.visible = _show > 0.0 and _words != ""
	if _bubble.visible: _bubble.queue_redraw()

## The floating steps either side of the Firing Range, left to right, from the ground and back to it.
const RUN := [Vector2(3690, 0), Vector2(3785, 360), Vector2(3815, 245), Vector2(3945, 130), Vector2(4335, 130), Vector2(4465, 245), Vector2(4485, 360), Vector2(4390, 0)]

## Up two steps, and then either down again or over the top and down the far side.
func _set_off() -> void:
	_bound = false
	_next_run = _rng.randf_range(45.0, 100.0)
	var line := RUN.duplicate()
	if x > 4140.0: line.reverse()
	_route = line.slice(1) if _rng.randf() < 0.5 else [line[1], line[2], line[1], line[0]]
	_from = Vector2(x, ground(x))
	_hop = -0.25

## One step of it: gather, then hop, or jog where the next spot is level. True while jogging.
func _parkour(dt: float) -> bool:
	var to: Vector2 = _route[0]
	if to.y == 0.0: to.y = ground(to.x)
	var level: bool = is_equal_approx(to.y, _from.y)
	_way = signf(to.x - _from.x)
	_hop += dt / (absf(to.x - _from.x) / 170.0 if level else 0.62)
	var u := clampf(_hop, 0.0, 1.0)
	var at := _from.lerp(to, u)
	if _hop > 0.0 and not level:
		if _air == "": _twirl = TAU
		at.y -= 4.0 * 62.0 * u * (1.0 - u)
		_air = "jump" if u < 0.6 else "fall"
	x = at.x
	_y = at.y
	if _hop < 1.0: return level and _hop > 0.0
	_from = to
	_route.pop_front()
	_hop = -_rng.randf_range(0.25, 0.7)
	if not level: skin.squash(0.4)
	_air = ""
	if _route.is_empty():
		_goal = x
		_rest = 1.5
	return false

## A strut with a lot of hip in it. The cane swings with each step, with a full twirl every few, and on standing still
## it is planted with a flourish now and then.
func _swagger(dt: float) -> void:
	skin.rotation = sin(_t * 8.0) * 0.09 * _move
	if _twirl <= 0.0 and _rng.randf() < dt * (0.55 if _move > 0.5 else 0.2): _twirl = TAU * (1 + _rng.randi() % 3)
	if _twirl > 0.0:
		var turn := minf(_twirl, dt * 13.0)
		_twirl -= turn
		_spin += turn
	else: _spin = 0.0
	_cane.flip_h = _way < 0.0
	_cane.rotation = _way * (_spin + sin(_t * 8.0) * 0.75 * _move)
	# Up and out of the way of the face while it goes round.
	var lift := 12.0 * _move + (10.0 if _twirl > 0.0 else 0.0)
	var want := Vector2(_way * (44.0 + (8.0 if _twirl > 0.0 else 0.0)), -34.0 - lift + sin(_t * 16.0) * 2.0 * _move)
	_cane.position = _cane.position.lerp(want, 1.0 - exp(-14.0 * dt))

## When there is someone to see it, the frog may let his manners slip.
func _antics(dt: float, closest: float) -> void:
	_next_gag -= dt
	_gag_t -= dt
	if _gag_t <= 0.0: _gag = ""
	if _gag == "" and _next_gag <= 0.0 and closest < EARSHOT:
		_gag = "rude"
		_gag_t = 2.2
		_next_gag = _rng.randf_range(12.0, 28.0)
	for h in _hands: h.texture = _hand(_gag == "rude")

## Once in a while, with someone there to see it, the wizard says his goodbyes and goes up in flames.
## True once he is gone.
const FUSE := 2.6
func _combust(dt: float, closest: float) -> bool:
	if _fuse > 0.0:
		_fuse -= dt
		_heed = 0.0
		_rest = 1.0
		var lit := 1.0 - _fuse / FUSE
		skin.position.x = sin(_t * 70.0) * 2.5 * lit
		_fire.queue_redraw()
		if _fuse > 0.0: return false
		skin.position.x = 0.0
		_fire.queue_redraw()
		fx.play({"type": "explode", "pos": position + Vector2(0, -50), "radius": 110.0})
		_die(Vector2.UP * 0.6)
		return true
	_next_fuse -= dt
	if _next_fuse <= 0.0 and closest < EARSHOT and not talking():
		_fuse = FUSE
		_next_fuse = _rng.randf_range(90.0, 180.0)
		if not laters.is_empty(): _speak(_pick(laters))
	return false

## Pixel flames that climb from his boots to his hat.
func _draw_fire() -> void:
	if _fuse <= 0.0: return
	var lit := 1.0 - _fuse / FUSE
	for i in 9:
		var at := Vector2((i - 4) * 7.0, -(i * 37 % 50) * lit)
		var tall := (0.35 + lit) * (1.0 + 0.25 * sin(_t * 13.0 + i * 2.0))
		for k in 4:
			var w := (13.0 - k * 3.0) * (0.6 + lit * 0.7)
			_fire.draw_rect(Rect2((at + Vector2(sin(_t * 11.0 + k + i) * k - w * 0.5, -(9.0 + k * 9.0) * tall)).snappedf(2.0), Vector2(w, 11.0 * tall).snappedf(2.0)), [Color("ff3f6a"), Color("ff8a3c"), Color("ffc53a"), Color("fff6c4")][k])

func _hand(rude: bool) -> Texture2D: return load("res://themes/neon/folk/frog/%s.png" % ("rude" if rude else "hand"))

## A slim health bar, only while it is hurt.
func _draw() -> void:
	if hp >= HP: return
	var at := Vector2(-26, -LOOK[id][2] - 5.0)
	draw_rect(Rect2(at, Vector2(52, 7)), Style.INK)
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(50.0 * maxf(0.0, hp / HP), 5)), LOOK[id][0])

func _draw_bubble() -> void: speech(_bubble, _words, _show, LOOK[id][0])

## A pixel speech bubble, kept readable as the camera pulls out.
static func speech(on: Node2D, words: String, show_: float, colour: Color) -> void:
	var font := ThemeDB.fallback_font
	var size_ := 19
	var w := roundf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x) + 26.0
	var zoom := clampf(0.85 / maxf(0.1, on.get_viewport().get_canvas_transform().get_scale().x), 1.0, 1.6)
	var pop := smoothstep(0.0, 0.12, show_)
	on.scale = Vector2.ONE * zoom * pop
	var r := Rect2(-w * 0.5, -46, w, 34)
	for k in [[3.0, Style.INK], [0.0, Style.LIGHT]]:
		var g: Rect2 = r.grow(k[0])
		# Stepped corners.
		on.draw_rect(g.grow_individual(-6, 0, -6, 0), k[1])
		on.draw_rect(g.grow_individual(-3, -3, -3, -3), k[1])
		on.draw_rect(g.grow_individual(0, -6, 0, -6), k[1])
	on.draw_rect(Rect2(-9, -12, 18, 5), Style.INK)
	on.draw_rect(Rect2(-6, -7, 12, 5), Style.INK)
	on.draw_rect(Rect2(-6, -14, 12, 6), Style.LIGHT)
	on.draw_rect(Rect2(-3, -8, 6, 4), Style.LIGHT)
	on.draw_rect(Rect2(r.position + Vector2(6, 31), Vector2(w - 12.0, 3)), colour.lerp(Style.LIGHT, 0.45))
	on.draw_string(font, r.position + Vector2(13, 23), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, Style.INK)
