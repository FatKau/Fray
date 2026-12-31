class_name EdgeView extends Node2D
## The edge of the map: past this line there is nothing left to land on, and blocking throws you back.
## A faint dashed line of light that wakes up around whoever comes near it.
const NEAR := 420.0            # how close someone has to be for the line to light up
const DASH := 24.0
var sim: Sim
var colours: Array = []
var _t := 0.0

func _ready() -> void:
	z_index = -1      # behind the blocks, in front of the city

func _process(dt: float) -> void:
	_t += dt
	visible = sim.arena_idx >= 0 and sim.phase in [Sim.Phase.COUNTDOWN, Sim.Phase.FIGHT]
	if visible: queue_redraw()

func _draw() -> void:
	var b: Rect2 = sim.arena().bounds
	var floor_ := sim.edge_floor()
	# Down each side as far as the floor line, then along underneath.
	_line(Vector2(b.position.x, b.position.y - 400.0), Vector2(b.position.x, floor_), Vector2.LEFT)
	_line(Vector2(b.end.x, b.position.y - 400.0), Vector2(b.end.x, floor_), Vector2.RIGHT)
	_line(Vector2(b.position.x, floor_), Vector2(b.end.x, floor_), Vector2.DOWN, Style.PINK if sim.arena().get("shark_depth", 0.0) != 0.0 else Style.CYAN)

func _line(from: Vector2, to: Vector2, out: Vector2, base := Style.CYAN) -> void:
	var way := (to - from).normalized()
	var n := int(from.distance_to(to) / (DASH * 2.0))
	for i in n:
		var p := from + way * (i * DASH * 2.0 + DASH * 0.5)
		var glow := 0.0
		var c := base
		for f in sim.fighters:
			if not f.alive: continue
			var k := clampf(1.0 - p.distance_to(f.pos) / NEAR, 0.0, 1.0)
			if k > glow:
				glow = k
				c = Hdr.beam(colours[f.id].lerp(Style.LIGHT, 0.35), k * 0.7)
		# A slow pulse runs along it.
		var a := 0.42 + 0.1 * sin(i * 0.5 - _t * 2.0) + glow * 0.5
		var size := Vector2(DASH, 6.0 + glow * 4.0) if way.x != 0.0 else Vector2(6.0 + glow * 4.0, DASH)
		draw_rect(Rect2(p - size * 0.5, size), Color(c, a))
		# Beyond it the light falls away in steps.
		if glow > 0.0:
			for j in range(1, 5): draw_rect(Rect2(p + out * j * 14.0 - size * 0.5, size), Color(c, glow * 0.22 * (1.0 - j / 5.0)))
