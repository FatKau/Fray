class_name Powder
## A powder barrel: a shot or a blast lights it, it fizzes for a moment, then takes out whoever is near, friend or foe.
const TOUGH := 20.0            # shot damage before it catches
const FUSE := 36               # ticks from catching to going off: time enough to get away
const BLAST := 240.0
const HIT := 55.0

static func light(m: Sim, c: SimCrate, damage: float, by: int) -> void:
	if c.fuse > 0: return
	c.lean += damage
	if c.lean < TOUGH: return
	c.fuse = FUSE
	c.lit_by = by
	m._ev("fuse", c.pos)

## One tick nearer. True once it has gone off.
static func burn(m: Sim, c: SimCrate) -> bool:
	c.fuse -= 1
	if c.fuse > 0: return false
	var at := c.pos
	c.pos.y = m.arena().bounds.end.y + 1000.0      # spent: cleared away with whatever fell off the map
	c.lean = 0.0
	m._ev("explode", at, {"radius": BLAST})
	for o in m.crates:
		if o == c or o.gone > 0: continue
		var r: Rect2 = o.rect()
		if o.hung:
			if at.distance_to(o.pos + o.peg) < BLAST: m._unhang(o)
		elif at.distance_to(at.clamp(r.position, r.end)) < BLAST: m._strike(o, HIT, (o.pos - at).normalized(), c.lit_by)
	for b in m._fixed:
		if b.has("mover") and at.distance_to(at.clamp(b.rect.position, b.rect.end)) < BLAST: m._wear(b.mover, HIT)
	for f in m.fighters:
		var r: Rect2 = f.rect()
		var d := at.distance_to(at.clamp(r.position, r.end))
		if not f.alive or d > BLAST or m._cover(f) != null: continue
		# Whoever lit it gets the credit, but not for their own side.
		var by: int = c.lit_by if c.lit_by >= 0 and m.fighters[c.lit_by].team != f.team else -1
		m._hurt(f, HIT * lerpf(1.0, 0.4, d / BLAST), by, "explode", (f.pos - at).normalized() * 900.0)
	return true
