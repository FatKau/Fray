class_name Tuning
## Every feel and balance number in one place. Distances are px, times are seconds unless noted.
const TICK := 1.0 / 60.0

const BASE := {
	"max_hp": 100.0, "damage": 35.0, "ammo": 3.0, "reload": 2.2, "fire_gap": 0.4,
	"speed": 558.0, "jump": 1270.0, "jumps": 1.0, "size": 1.0, "knock_resist": 0.0,
	"shot_speed": 1680.0, "range": 1.0, "shot_size": 9.0, "knock": 660.0, "pellets": 1.0, "spread": 0.0,
	"bounce": 0.0, "pierce": 0.0, "explode": 0.0, "burn": 0.0, "slow": 0.0, "homing": 0.0,
	"lifesteal": 0.0, "regen": 0.0, "thorns": 0.0,
	"block_time": 0.3, "block_cd": 4.0, "block_heal": 0.0, "block_heal_allies": 0.0,
	"block_zap": 0.0, "block_cover": 0.0,
	"chain": 0.0, "outnumbered": 0.0, "scrap_heal": 0.0, "ally_regen": 0.0,
	"burn_burst": 0.0, "vs_burn": 0.0, "vs_slow": 0.0, "bounce_dmg": 0.0, "far_dmg": 0.0, "bulk": 0.0, "overheal": 0.0,
	"block_load": 0.0, "last_shot": 0.0, "hit_ammo": 0.0, "jump_ammo": 0.0, "air_dmg": 0.0,
	"ignore_shield": 0.0, "poison": 0.0, "bounce_home": 0.0,
	# What these do is in powers.gd.
	"burst": 0.0, "hp_cost": 0.0, "daze": 0.0, "fuse": 0.0, "thrust": 0.0, "drill": 0.0, "steer": 0.0, "cloud": 0.0, "sneak": 0.0,
	"echo": 0.0, "frost": 0.0, "mend_field": 0.0, "bombs": 0.0, "emp": 0.0, "implode": 0.0, "shock": 0.0, "overpower": 0.0,
	"radar": 0.0, "charge": 0.0, "blink": 0.0, "mute": 0.0, "tesla": 0.0, "saw": 0.0, "nova": 0.0,
	"brawl": 0.0, "chase": 0.0, "horizon": 0.0, "chill": 0.0, "payload": 0.0, "siphon": 0.0, "reboot": 0.0, "vent": 0.0,
	"refresh": 0.0, "failsafe": 0.0, "rush": 0.0, "decay": 0.0, "pristine": 0.0,
}
# Damage a skill does by itself, given as a share of a bullet's, so it grows with everything that makes bullets stronger.
const SHARES := ["burn", "burn_burst", "poison", "block_zap", "cloud", "tesla", "saw", "nova", "horizon", "siphon", "vent"]
const HITBOX := Vector2(60, 72)

# Movement
const GROUND_ACCEL := 7500.0
const AIR_ACCEL := 5400.0
const GROUND_FRICTION := 6500.0
const AIR_FRICTION := 1300.0
const HURT_FRICTION := 1400.0     # ground drag while reeling from a hit, so the knock carries you
const HURT_CONTROL := 0.35        # share of steering left while reeling
const HIT_POP := 320.0            # little hop when a hit lands on someone standing
const SLIP_ACCEL := 0.45           # Dolphin: share of the usual ground acceleration
const SLIP_LEAST := 2600.0         # but it never gets going slower than this, or it would lose to everyone it can outrun
const SLIP_FRICTION := 1600.0      # and how fast it slides to a stop (others: GROUND_FRICTION)
const CROUCH_SPEED := 0.4           # share of running speed while squatting
const CROUCH_DUCK := 0.35           # how much of your height drops out of the way of shots
const GRAVITY := 3700.0          # raise together with jump, wall hop and wall jump to keep heights the same
const FALL_GRAVITY := 1.2        # extra pull on the way down
const MAX_FALL := 1450.0
const SAVE_TIME := 32            # ticks to fly back after blocking off the edge
const FAST_FALL := 2100.0
const FAST_FALL_GRAVITY := 2.0
const GLIDE_FALL := 260.0          # top falling speed while the Kitsune holds up or jump
const GLIDE_GRAVITY := 0.35
const DASH_SPEED := 1500.0         # Shinobi: about 140 px
const DASH_TICKS := 7
const DASH_COOLDOWN := 60
const DASH_WINDOW := 14            # ticks between the two taps
const JUMP_CUT := 0.45           # upward speed kept when jump is released early
const COYOTE := 6                # ticks
const JUMP_BUFFER := 7           # ticks
const AIR_JUMP := 0.92           # strength of extra jumps
const GRIP := 100                # ticks you can hang on a wall before slipping; landing or another wall refills it
const GRIP_CATCH := 14000.0      # how hard a grab stops a fall
const WALL_SLIDE := 220.0        # slipping speed once the grip runs out
const WALL_HOP := 1220.0         # jump while holding towards the wall: straight up it
const WALL_HOP_COST := 25        # grip each hop uses
const WALL_COYOTE := 9           # ticks after letting go when a wall jump still works
const WALL_JUMP := Vector2(700, 1220)  # jump without holding towards the wall: away from it
const WALL_LOCK := 5             # ticks of reduced steering after jumping away
const MAX_SPEED := 2400.0
const PORTAL_WAIT := 20          # ticks after leaving a teleporter before you can use one again

# Combat
const SHOT_GRAVITY := 1900.0     # higher makes shots arc more and land sooner; the range stat divides it
# Movement and shots. A class's own percentages go on top of these. "default" was measured frame by frame from a recording of ROUNDS and
# scaled by character height (1.24): 255 px jumps that rise in 0.29 s, a run of 490 px a second that stops dead, faster shots that drop harder.
const FEELS := {
	"classic": {"speed": BASE.speed, "jump": BASE.jump, "shot_speed": BASE.shot_speed, "shot_pull": SHOT_GRAVITY, "gravity": GRAVITY, "fall": FALL_GRAVITY, "max_fall": MAX_FALL,
		"cut": JUMP_CUT, "accel": GROUND_ACCEL, "air_accel": AIR_ACCEL, "friction": GROUND_FRICTION, "turn": 0.0},
	"default": {"speed": 490.0, "jump": 1770.0, "shot_speed": 1985.0, "shot_pull": 3290.0, "gravity": 5900.0, "fall": 0.9, "max_fall": 1900.0,
		"cut": 0.65, "accel": 3300.0, "air_accel": 3300.0, "friction": 7000.0, "turn": 6000.0},
}
const BLAST_MAX := 450.0         # an explosion is as wide as the damage behind it, up to this radius
const SHOT_LIFE := 480           # ticks, only a safety net for shots that never hit anything
const REFLECT_SPEED := 1.15
const CHAIN_RANGE := 520.0
const CHAIN_SHARE := 0.5
const ZAP_RANGE := 460.0
const ALLY_RANGE := 340.0
const BURST_RADIUS := 260.0      # Tinderbox
const BURN_TIME := 3.0
const POISON_TIME := 4.0
const POISON_STACKS := 3
## Percentage bonuses that multiply together when the same one is taken twice.
const COMPOUNDING := ["air_dmg", "vs_burn", "vs_slow", "outnumbered", "bounce_dmg", "last_shot", "block_load", "far_dmg"]
const SLOW_FACTOR := 0.6

# Rounds
const COUNTDOWN := 100           # ticks
const ROUND_END := 210           # ticks
const RESPAWN := 180              # ticks out of play in practice and the garden
const HALVES := 1                 # fights needed to take a round (settings can make it 2)
const FAR_RANGE := 1100.0           # flight distance at which a long-range shot reaches full strength
const FADE_WARN := 90              # ticks a vanishing platform lasts once landed on
const FADE_GRACE := 0                # ticks into a fight before any platform starts to go
const FADE_GONE := 180              # ticks a vanished platform is sure to stay away
const FADE_BACK := 5.0             # after that it returns at a random moment, this many seconds later on average
const HAND := 5
const LINK_WEIGHT := 1.5         # how much likelier a patch is per patch it works with (up to 2)
const CREDIT := 300              # ticks a hit still earns the kill if the victim falls off
const FRAY_AFTER := 60.0         # seconds until everyone starts to unravel
const FRAY_RATE := 0.03          # share of max health per second, growing over time

# Power-ups
const PICKUP_EVERY := {"off": 0, "normal": 660, "lots": 270}  # ticks
const PICKUP_BACK := 300         # ticks until one that is always there is back
const PICKUP_KINDS := ["heal", "damage", "rapid", "shield", "chain", "jump"]
const BUFF_TIME := 480           # ticks
const PICKUP_HEAL := 35.0
const PICKUP_SHIELD := 40.0
const BUFF_DAMAGE := 1.5
const BUFF_CHAIN := 2

## How much less often rarer patches are offered.
const RARITY_WEIGHT := {"common": 1.0, "uncommon": 0.7, "rare": 0.45, "mythical": 0.25, "legendary": 0.12}
## How hard the skill handicap leans the draft. Set by tools/tune_handicap.gd.
const SKILL_GAIN := 2.0

## Share of its speed a shot keeps at each bounce. Arc height and length go with the square of this.
const BOUNCE_KEEP := 0.75

# Moving ground
const ROPE_HP := 140.0             # shot damage a hanging platform takes before its ropes go
const ROPE_FALL := 1900.0          # how fast it drops after that
const ROLL_BUILD := 40.0           # seconds for a rolling log to reach full speed
const ROUND_STICK := 28.0          # walking downhill on curved ground, feet follow it this far
const HAZARD_GAP := 45             # ticks before spikes, balls and falling platforms can hurt the same fighter again
const SPIKE_KNOCK := Vector2(1700, 1900)      # how hard spikes throw whoever has the health to live through them
const DROP_HIT := 25.0             # a shot-down platform landing on someone
const BALL_HIT := 35.0
const BALL_KNOCK := Vector2(1300, 420)
const RAZOR_KNOCK := 2400.0         # for whoever has the health to live through a razor
const HEDGE_HIT := 7.0             # each scratch while a closed hedge has hold of you
const HEDGE_SLOW := 0.4            # share of your speed left while wading out of it
const CANNON_SPEED := 2300.0
const CANNON_FALL := 2200.0
const CANNON_HIT := 35.0
const CANNON_BLAST := 170.0
const CANNON_FUSE := 60            # ticks it aims and sparks before it fires
const WET_ACCEL := 0.35            # share of the usual ground acceleration on a slippery map
const WET_FRICTION := 450.0        # and how fast you slide to a stop (dry: a feel's friction)
# Under the sea
const WATER_GRAVITY := 0.25        # share of a feel's gravity
const WATER_JUMP := 0.65           # and of its jump: slower off the ground, but higher
const WATER_PACE := 0.8            # running speed
const WATER_ACCEL := 0.45          # how quickly you get going and turn
const WATER_DRAG := 500.0          # and drift to a stop off the ground
const WATER_FALL := 460.0          # top sinking speed
const WATER_DIVE := 950.0          # and holding down
const BREATH := 10.0               # seconds you can hold your breath outside a bubble
const BREATH_FILL := 1.5           # seconds in a bubble to get all of it back
const BREATH_LOW := 3.0            # seconds left when the bar starts to flash
const DROWN_RATE := 0.1            # share of max health lost a second once it has run out
const BUBBLE_STAY := [14.0, 22.0]  # seconds a bubble lasts, at random between these
const BUBBLE_GAP := [0.8, 3.0]     # and before it comes up somewhere else
const BUBBLE_WARN := 90            # ticks it shivers before it pops
# The shark
const SHARK_REACH := 150.0         # it eats whoever it gets this close to
const SHARK_HOME := 430.0          # how far below its line it swims about
const SHARK_PACE := 260.0          # swimming about
const SHARK_STALK := 700.0         # and keeping underneath someone who is close to the line
const SHARK_WATCH := 700.0         # how close to the line that is
const SHARK_NEAR := 300.0          # and how close before you hear it
const SHARK_TURN := 18             # ticks it rears round before it charges
const SHARK_SPEED := 2300.0        # charging: far quicker than anyone can dive
const SHARK_ACCEL := 9000.0
# Seen from above
const LUNGE_SPEED := 1150.0        # jump is a short lunge
const LUNGE_TICKS := 8
const LUNGE_REST := 45

# Loose blocks are heavy: they barely move, and hurt when they do.
const CRATE_PUSH := 3.5            # shove from each point of shot damage, divided by the crate's mass
const CRATE_WALK := 0.3            # share of your speed a crate takes when you walk into it
const CRATE_FRICTION := 2600.0
const CRATE_HURT_SPEED := 120.0    # slower than this a moving crate is harmless
const CRATE_HURT := 0.07           # damage per unit of crate speed
const CRATE_HURT_MAX := 45.0
const CHAIR_FRICTION := 260.0      # an office chair rolls on and on
const BREAK_FALL := 700.0          # a lamp that lands faster than this shatters
const TOPPLE_DAMAGE := 70.0        # shot damage a tall crate takes before it goes over; stronger shots get there sooner
const TOPPLE_RUN := 400.0          # running into one at this speed or more knocks it over
const TOPPLE_SHOVE := 1.6           # swing speed (radians a second) from a full-speed run into one
const TOPPLE_SHOT := 0.9            # and from a standard shot; harder hits start it faster
const TOPPLE_HIT := 40.0            # damage from a pillar swinging at full speed
const CRATE_SLIP := 160.0          # sideways nudge for a crate balanced past its support
const WIND_TURN := 840.0           # ticks for the wind to blow one way, then the other
const PULSE := 360                 # ticks in one beat of the timed platforms: half solid, a sixth flickering, a third gone
