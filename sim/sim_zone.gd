class_name SimZone extends SimBase
## A patch of ground, or of the air round someone, that does something for a while. Kinds are in Powers.step_zone.
var id := 0
var kind := ""
var owner := 0
var team := 0
var pos := Vector2.ZERO
var radius := 100.0
var life := 60
var span := 60                 # how long it had to begin with, for the view
var power := 0.0
var on := -1                   # the fighter it moves with
