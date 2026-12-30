# Fray (working title)

2 to 4 player same-sofa arena shooter. Godot 4.8, GDScript. Open `project.godot` and press F5.

| | Move | Aim | Jump | Shoot | Block |
|---|---|---|---|---|---|
| Keyboard + mouse | WASD | Mouse | Space or W | Left click | Right click or Shift |
| Arrow keys | Arrows | Arrows | / | . | , |
| Controller | Left stick | Right stick | A or LB | RT, RB or X | LT or B |

Down + jump drops through a ribbon ledge. Holding down falls faster. Esc or Start pauses, F11 is full screen. F3 shows or hides the map name (dev mode, on by default).

Hold towards a wall to hang on it for about 1.7 seconds. Jump while holding to hop straight up it, or let go (or push away) and jump to leap off. Either gives you an air jump back. Holding down lets go.

Falling off the map kills you. Whoever hit you in the last 5 seconds gets the credit.

Firing range: choose it in your lobby panel. Tab or controller Y opens the menu for classes, patches and how the target moves.

In the lobby, jump joins and confirms, block goes back or leaves your seat, Esc or controller Back quits (it asks first).

## Where things are

- `sim/`: the whole game as plain data, 60 ticks a second. **All feel and balance numbers are in `sim/tuning.gd`.**
- `input/`: devices, bots, saved records.
- `view/`: shows the simulation and never changes it.
- `content/`: classes, patches, maps, art and sound. See `ART_GUIDE.md`.
- `tools/art_bench.tscn`: preview art without a match (open it and press F6).

## Adding things without code

- **Patch:** add an entry to `content/patches/patches.json`. `add` and `mul` use the stat names in `Tuning.BASE`.
  `needs` is `rivals` (3 or more sides) or `team` (2v2 only). `max` limits how many one fighter can hold (3 if left out).
  `gives` and `wants` are free words that link patches: a patch works with anything that gives what it wants. Linked patches turn up more and are named on the card.
  `payoff` patches are only dealt once the team has something they want.
- **Class stats:** `content/classes/classes.json`. `lean` makes a patch type turn up more often. `gives` links the class to patches.
- **Map:** duplicate a scene in `content/arenas/`. It joins the rotation by itself. Needs at least 4 spawns, each on top of a block. `ArenaSpring` throws fighters, two `ArenaPortal` nodes with the same `link` teleport fighters and shots. Run `tests/maps.gd` to check that nobody can be hit from another start.

## Tests

`run_tests.ps1` runs everything. `tests/balance.gd` plays bot matches and counts wins per class.

## Rules online play will rely on

Only `Sim.step(frames)` changes the game. Randomness comes from `Sim.rand()`. Every variable in a `SimBase` class is
saved in snapshots automatically. `Sim.snapshot()` and `load_snapshot()` are what a host would send. Player input is four integers.

Records are saved in `user://records.json` (Project > Open User Data Folder).
