class_name SimFighter extends SimBase
# All timers are in ticks (60 per second).
var id := 0
var team := 0
var class_id := ""
var cards: Array = []
var stats: Dictionary = {}
var wins := 0
var halves := 0               # fights won towards the next round
var kills := 0

var pos := Vector2.ZERO        # hitbox centre
var vel := Vector2.ZERO
var half := Vector2(30, 36)
var aim := Vector2.RIGHT
var alive := true
var hp := 100.0
var shield := 0.0
var grounded := false
var wall := 0                  # -1 / 1 when touching a wall in the air
var wall_side := 0             # the wall last touched
var wall_t := 0                # a wall jump still works while this runs
var grip := 0
var hanging := false
var coyote := 0
var jump_buf := 0
var jumps_left := 0
var jump_cut := false          # this jump can still be cut short
var wall_lock := 0
var drop_t := 0
var ammo := 4
var fire_t := 0
var reload_t := 0
var block_t := 0
var block_cd := 0
var hurt_t := 0
var safe_t := 0
var burn_t := 0
var burn_dps := 0.0
var burn_src := -1
var slow_t := 0
var poison_t := 0
var poison_dps := 0.0
var poison_src := -1
var last_hit_by := -1
var hit_t := 0                 # how long the last hit still counts if you fall off
var hits := 0                  # landed shots, for Magpie
var charged := false          # the next shot is boosted by a block
var port_t := 0                # must run out before the next teleport
var tap_way := 0               # sideways direction held last tick, for spotting a double tap
var tap_last := 0              # direction of the last tap
var tap_t := 0                 # how long a second tap still counts
var dash_t := 0                # ticks left of a dash
var dash_cd := 0
var crouch := false            # holding down on the ground
var down_t := 0                # sandbox: time since bursting
var buffs := {"damage": 0, "rapid": 0, "chain": 0}

# Picking a patch
var stage := 0                 # 0 not picking, 1 choosing a patch, 2 choosing who gets it, 3 done
var hand: Array = []
var cursor := 0
var give := 0

# Previous input, for edges
var prev_buttons := 0
var prev_mx := 0
var prev_my := 0

func rect() -> Rect2:
	return Rect2(pos - half, half * 2.0)
