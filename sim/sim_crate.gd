class_name SimCrate extends SimBase
## A block with weight. Hung ones stay put until their cable is shot through.
var id := 0
var pos := Vector2.ZERO        # centre
var half := Vector2(30, 30)
var vel := Vector2.ZERO
var hung := false
var anchor := 0.0              # damage the cable can still take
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
var home := Vector2.ZERO
var home_half := Vector2.ZERO
var home_hung := false

func rect() -> Rect2: return Rect2(pos - half, half * 2.0)

## Heavier blocks are harder to shove.
func mass() -> float: return maxf(1.0, half.x * half.y / 900.0)

## Twice as tall as wide: it can be toppled.
func tall() -> bool: return half.y >= half.x * 2.0
