class_name SimFighter extends SimBase
# All timers are in ticks (60 per second).
var id := 0
var team := 0
var class_id := ""
var cards: Array = []
var borrowed := ""             # a patch picked up on the map: it works like a card, but only until the end of the round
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
var back_t := 0                # flying back onto the map: ticks left, untouchable until then
var back_on := -1              # the moving block being flown back to, or -1
var hazard_t := 0              # until this runs out, spikes and the like cannot hurt again
var snag_t := 0                # caught in a hedge
var breath := Tuning.BREATH    # seconds of air left, under the sea
var round_ := -1               # which curved ground is underfoot, or -1
var lunge := Vector2.ZERO      # which way, seen from above
var back_from := Vector2.ZERO
var back_to := Vector2.ZERO
var tap_way := 0               # sideways direction held last tick, for spotting a double tap
var tap_last := 0              # direction of the last tap
var tap_t := 0                 # how long a second tap still counts
var dash_t := 0                # ticks left of a dash
var dash_cd := 0
var crouch := false            # holding down on the ground
var down_t := 0                # sandbox: time since bursting
var buffs := {"damage": 0, "rapid": 0, "chain": 0}

# Skills, see powers.gd
var burst_n := 0               # shots of a burst still to come
var burst_t := 0
var burst_dmg := 0.0
var burst_big := false
var echo_t := 0                # until the shield comes up again by itself
var charge_t := 0              # shield charge: ticks left
var charge_to := Vector2.RIGHT
var loaded := false            # the next shot carries the block skills
var daze_t := 0
var daze_rest := 0             # cannot be stunned again yet
var mute_t := 0                # cannot shoot or block
var drive_t := 0               # carried along by a Booster Round
var drive := Vector2.ZERO
var brawl_t := 0
var rush_t := 0
var still_t := 0               # standing still; below 0 while the Event Horizon is up
var vent_t := 0
var debt := 0.0                # damage taken but not felt yet
var debt_t := 0
var debt_src := -1
var rebooted := false          # has used up this round's second life

# Picking a patch
var stage := 0                 # 0 not picking, 1 choosing a patch, 2 choosing who gets it, 3 done, 4 waiting for their turn
var hand: Array = []
var cursor := 0
var give := 0

# Previous input, for edges
var prev_buttons := 0
var prev_mx := 0
var prev_my := 0

func rect() -> Rect2:
	return Rect2(pos - half, half * 2.0)
var carry := 0.0               # sideways drift from a belt underfoot, or the wind
