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

func to_data() -> Dictionary:
	var d := {"title": title, "bounds": bounds, "blocks": [], "spawns": [], "powerups": [], "springs": [], "portals": [], "crates": [], "ghosts": [], "gravity": gravity, "wind": wind, "restock": restock}
	for n in find_children("*", "Node2D", true, false):
		var at: Vector2 = _offset(n)
		if n is ArenaBlock and n.ghost: d.ghosts.append({"rect": Rect2(at, n.size), "one_way": false})
		elif n is ArenaBlock: d.blocks.append({"rect": Rect2(at, n.size), "one_way": n.one_way, "fades": n.fades, "belt": n.belt, "pulse": n.pulse})
		elif n is ArenaSpawn: d.spawns.append(at)
		elif n is ArenaPowerup: d.powerups.append(at)
		elif n is ArenaSpring: d.springs.append({"pos": at, "launch": n.launch})
		elif n is ArenaPortal: d.portals.append({"pos": at, "link": n.link, "to": -1})
		elif n is ArenaCrate: d.crates.append({"rect": Rect2(at, n.size), "hung": n.hung})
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
