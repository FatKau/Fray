# Fray (working title)

2 to 4 player same-sofa arena shooter. Godot 4.8, GDScript. Open `project.godot` and press F5.

On Windows, `play_latest.bat` downloads the newest version into `Fray Latest` in your user folder, opens it in Godot, and updates it each time you run it. It works from the desktop too. Leave `auto_play_latest.bat` running to have that happen by itself after each merge into `main`.

| | Move | Aim | Jump | Shoot | Block |
|---|---|---|---|---|---|
| Keyboard + mouse | WASD | Mouse | Space or W | Left click | Right click or Shift |
| Arrow keys | Arrows | Arrows | / | . | , |
| Controller | Left stick | Right stick | A or LB | RT or RB | LT or B |

Shinobi dashes with a double tap, or with square (X on Xbox) on a controller.

Triangle (Y on Xbox), T or M on the arrow keys taunts: a smug grin and a laugh, nothing more.

On Windows, PS5 controllers get adaptive triggers: each gun has its own pull, set in `input/triggers.gd`. A small helper does it, `input/triggers/triggers.exe`, built from the `triggers.cs` beside it with `build.ps1`.

The observatory between the hall and the Colosseum is the Hall of Records. Press down at its door to go in: the three best players stand on plinths, the great screen shows everyone's Elo, and the lectern under it opens pages of graphs and statistics for every named player. Its history starts with the first match played on this version; older profiles keep their totals.

There is a hatch in the floor under the lobby's Firing Range. Press down on it to reach the lair, where the level computer builds, names and saves levels with a controller, mouse or keyboard. F2 opens the same editor from the garden or a paused match. Every piece has its picture in the list, and with a mouse the piece you choose follows the pointer until you click to put it down. New levels are kept in `user://levels`, apart from the game, and join the map setting and the random maps once they have four starts. Changes to the game's own maps are saved straight into `content/arenas`, and Restore original undoes that. Ghost pieces hold up loose blocks but let players and shots through. A hanging block falls when the small block above it is shot.

When a round ends, tap block to give the level up to five stars, or ignore the card. The average shows under the map name, in the lobby's map setting and in the level editor's list, and is saved on this computer.

A finished match shows the winning blow again in slow motion. Jump or Esc skips it.

Blocking when you are off the side of the map or below its floors throws you back to safe ground, unhurt. If block is still recharging, you fall.

Every character has twelve outfits of its own, chosen at the Mirror Pool (press down in its left half for outfits, its right half for classes) or in the panel menu. Three are open from the start and the rest are earned. They are listed in `content/cosmetics/skins.json` and drawn by `tools/make_outfits.gd`.

Down + jump drops through a ribbon ledge. Holding down falls faster. Esc or Start pauses, F11 is full screen. The pause screen, and "Movement and bullets" in the lobby's settings, switch between the Default movement (measured from ROUNDS) and the Classic one, and have sliders for move speed, jump height, bullet speed and bullet distance. F3 shows or hides the map name (dev mode, on by default).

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
- **Map:** duplicate a scene in `content/arenas/`. It joins the rotation by itself. Needs at least 4 spawns, each on top of a block. `ArenaSpring` throws fighters, two `ArenaPortal` nodes with the same `link` teleport fighters and shots. Run `tests/maps.gd` to check that nobody can be hit from another start. Retired maps are in `content/graveyard/`: they are played when Legacy maps is on in the lobby's settings, and moving a file back into `content/arenas/` brings one back.
- **Moving parts:** `ArenaMover` is a block that swings on ropes, rides up and down, drifts across or closes in, with spikes if you like. `ArenaRound` is a log or a rainbow, `ArenaSlope` a deck or a dune, and `ArenaPendulum`, `ArenaRazor` and `ArenaCannon` hurt. `ArenaScenery` paints the surroundings. On the map itself, `slippery`, `top_down`, `loose_items` and `safe_start` (nobody can be shot at first, for maps where starts see each other) change the rules. Positions come from `sim/ground.gd`, and `tests/ground.gd` checks them. `tools/make_sketch_maps.gd` shows how the drawn maps were made.

The lobby shows a build number and the latest change in its bottom left corner while you develop (`view/build_tag.gd`). They come from git: each merge into `main` adds one, and the pull request's title is the text, so write titles that make sense in the game.

## Tests

`run_tests.ps1` runs everything. `tests/balance.gd` plays bot matches and counts wins per class.

## Rules online play will rely on

Only `Sim.step(frames)` changes the game. Randomness comes from `Sim.rand()`. Every variable in a `SimBase` class is
saved in snapshots automatically. `Sim.snapshot()` and `load_snapshot()` are what a host would send. Player input is four integers.

Profiles are saved in `user://records.json`: totals for every match, and a Glicko rating that only ranked matches change (everyone named, no bots, normal health and damage). Outfit progress is in `user://progress.json`. Project > Open User Data Folder shows both.
