@tool
class_name Arena extends Node2D
## Root of a map. Place ArenaBlock, ArenaSpawn, ArenaPowerup, ArenaSpring and ArenaPortal nodes under it.
@export var title := "Arena"
@export var bounds := Rect2(-1300, -750, 2600, 1500):
	set(v): bounds = v; queue_redraw()
## Nine-slice for every block. 48 px margins.
@export var block_texture: Texture2D
@export var ledge_texture: Texture2D
## Back to front. They tile sideways and scroll with the camera.
@export var backdrop: Array[Texture2D] = []
## Pull on fighters and loose blocks: 1 is normal, 0.5 is moon-like.
@export var gravity := 1.0
## Sideways drift in the air, in px a second. It blows one way, then the other.
@export var wind := 0.0
## Seconds until a loose block that dropped off the map comes back. 0 never.
@export var restock := 0.0
## Power-ups drop from where they are placed and ride along on belts.
@export var loose_items := false
## Wet underfoot: slow to get going, slow to stop.
@export var slippery := false
## Seen from above: no gravity, everyone walks in all directions and shots fly straight.
@export var top_down := false
## Under the sea: everyone floats, and runs out of breath outside the air bubbles.
@export var underwater := false
## How many air bubbles there are at a time. Each comes up at an ArenaBubble chosen at random.
@export var bubble_count := 3
## A shark patrols below this height and eats whoever sinks past it. 0 for no shark.
@export var shark_depth := 0.0

func to_data() -> Dictionary:
	var d := {"title": title, "bounds": bounds, "blocks": [], "spawns": [], "powerups": [], "always": [], "springs": [], "portals": [], "crates": [], "ghosts": [], "gravity": gravity, "wind": wind, "restock": restock,
		"rounds": [], "pendulums": [], "cannons": [], "gifts": [], "razors": [], "slippery": slippery, "loose_items": loose_items, "top_down": top_down, "shifting": false,
		"underwater": underwater, "bubble_count": bubble_count, "bubbles": [], "shark_depth": shark_depth}
	var hulls := []
	for n in find_children("*", "Node2D", true, false):
		var at: Vector2 = _offset(n)
		if n is ArenaBlock and n.ghost: d.ghosts.append({"rect": Rect2(at, n.size), "one_way": false})
		elif n is ArenaBlock:
			d.blocks.append({"rect": Rect2(at, n.size), "one_way": n.one_way, "fades": n.fades, "belt": n.belt, "pulse": n.pulse})
			if n is ArenaMover:
				d.blocks[-1].move = n.motion_data()
				d.blocks[-1].spikes = n.spikes
				d.blocks[-1].spike_side = n.spike_side
				d.shifting = d.shifting or n.motion in [ArenaMover.Motion.SWING, ArenaMover.Motion.LIFT]
		elif n is ArenaRound: d.rounds.append({"pos": at, "radius": n.radius, "span": n.span, "one_way": n.one_way, "roll": n.roll, "roll_max": n.roll_max})
		elif n is ArenaSlope:
			d.rounds.append(n.to_ground(at))
			hulls.append_array(n.hull(at))
			d.shifting = d.shifting or n.travel != Vector2.ZERO
		elif n is ArenaPendulum: d.pendulums.append(n.to_data(at))
		elif n is ArenaRazor: d.razors.append({"pos": at, "radius": n.radius})
		elif n is ArenaCannon: d.cannons.append({"pos": at, "every": n.every, "delay": n.delay, "on": -1, "slope": -1})
		elif n is ArenaBubble: d.bubbles.append({"pos": at, "radius": n.radius})
		elif n is ArenaSpawn: d.spawns.append(at)
		elif n is ArenaPowerup:
			if n.always: d.always.append(d.powerups.size())
			d.powerups.append(at)
		elif n is ArenaSpring: d.springs.append({"pos": at, "launch": n.launch})
		elif n is ArenaPortal: d.portals.append({"pos": at, "link": n.link, "to": -1})
		elif n is ArenaCrate: d.crates.append({"rect": Rect2(at, n.size), "hung": n.hung, "stuff": n.stuff, "kind": n.kind if n is ArenaItem else "", "hp": ArenaItem.KINDS[n.kind][1] if n is ArenaItem else 0.0})
		elif n is ArenaGift: d.gifts.append({"pos": at, "patch": n.patch, "title": n.title, "every": n.every, "on": -1, "slope": -1})
	# Nothing underfoot stays put.
	if not d.blocks.is_empty() and d.blocks.all(func(b): return b.has("move")): d.shifting = true
	for c in d.cannons + d.gifts:
		for i in d.rounds.size(): if d.rounds[i].has("slope") and absf(Ground.top_at(d.rounds[i], c.pos.x) - c.pos.y) < 1.0 and absf(c.pos.x - d.rounds[i].pos.x) < d.rounds[i].span: c.slope = i
		for i in d.blocks.size():
			var r: Rect2 = d.blocks[i].rect
			if absf(r.position.y - c.pos.y) < 1.0 and c.pos.x > r.position.x and c.pos.x < r.end.x: c.on = i
	d.blocks.append_array(hulls)      # last, so the other blocks keep their numbers
	for i in d.portals.size():
		for j in d.portals.size():
			if i != j and d.portals[i].link == d.portals[j].link: d.portals[i].to = j
	return d

func _offset(n: Node) -> Vector2:
	var at := Vector2.ZERO
	while n != self:
		if n is Node2D: at += n.position
		n = n.get_parent()
	return at

func _draw() -> void:
	if Engine.is_editor_hint(): draw_rect(bounds, Color(1, 1, 1, 0.4), false, 4.0)
