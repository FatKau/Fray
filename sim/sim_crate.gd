class_name SimCrate extends SimBase
const PEG := Vector2(36, 36)
## A block with weight. Hung ones stay put until the small block they hang from is shot.
var id := 0
var pos := Vector2.ZERO        # centre
var half := Vector2(30, 30)
var vel := Vector2.ZERO
var hung := false
var peg := Vector2.ZERO        # the small block a hung one hangs from, as an offset from its centre
var grounded := false
var lean := 0.0                # damage a tall one has taken towards going over
var tip := 0                   # ticks into its fall; 0 while standing
var angle := 0.0               # how far over it has swung, in radians
var spin := 0.0                # and how fast
var bounced := false
var tip_dir := 1.0
var struck: Array = []         # who this fall has already hit
var lift := 0.0                # how far it has risen on to something lying in its way
var back := false              # no room to fall: rocking upright again
var stuck := 0.0               # the way it last failed to fall
var carry := 0.0               # drift from a belt or the wind
var gone := 0                  # ticks until it returns, after dropping off the map
var stuff := ""                # "powder" goes off when shot; "crate" and "barrel" are only looks
var fuse := 0                  # ticks until lit powder goes off
var lit_by := -1               # and who lit it
var kind := ""                 # what it is, on maps with furniture
var hp := 0.0                  # shot damage left before it breaks. 0 for blocks that never do
var broken := false
var home := Vector2.ZERO
var home_half := Vector2.ZERO
var home_hung := false

func rect() -> Rect2: return Rect2(pos - half, half * 2.0)

## Where the small block sits in the world.
func peg_rect() -> Rect2: return Rect2(pos + peg - PEG * 0.5, PEG)

## How far above a block this wide it goes by default.
static func peg_height(size: Vector2) -> float: return size.y * 0.5 + clampf(size.x * 0.45, 80.0, 130.0)

## Heavier blocks are harder to shove.
func mass() -> float: return 0.7 if kind == "chair" else maxf(1.0, half.x * half.y / 900.0)      # on wheels

## How hard it hits people: a phone on the head is no sofa.
func heft() -> float: return 1.0 if kind == "" else clampf(mass() / 2.0, 0.35, 1.0)

## Twice as tall as wide: it can be toppled.
func tall() -> bool: return half.y >= half.x * 2.0
