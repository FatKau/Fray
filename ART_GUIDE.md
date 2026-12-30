# Art guide

Everything in `content/` now is a placeholder. **Save over a file with the same name to replace it.** No code changes.
Delete a placeholder and run `tools/make_placeholders.gd` to get it back; it never overwrites files that exist.
Check your work in `tools/art_bench.tscn` (F6).

## Fighters: `content/classes/<class>/`

Draw at twice game size. The hitbox is 60 x 72 in game, so 120 x 144 in the art, centred on the canvas.

| File | Size | Notes |
|---|---|---|
| `body.png` | 256 x 256 | Greyscale; the player colour tints it. Keep the midtone around 80% white. Centre is the anchor. |
| `trim.png` | 256 x 256 | White areas take the trim colour instead of the player colour. |
| `wear.png` | 256 x 256 | Dark frays first, light last, pure white never. |
| `face.png` | 256 x 256 | Full colour, lined up with the body. Slides towards the aim. |
| `../foot.png` | 64 x 48 | Greyscale, shared by both feet. |
| `../weapon.png` | 128 x 64 | Full colour. Muzzle points right, grip at (30, 32). |

`skin.tscn` holds the sprites. You can swap textures, move parts or add nodes, but keep the names
`Body`, `Body/Face`, `FootL`, `FootR` and `Weapon`. A missing one is skipped. Origin (0, 0) is the hitbox centre.

**Animation:** add an `AnimationPlayer` named `AnimationPlayer` with any of `idle`, `run`, `jump`, `fall`, `wall`, `block`, `hurt`, `win`.
Those replace the built-in squash and stretch; missing ones still use it. The code keeps control of weapon aim and left/right flipping.

## Shaders: `shaders/`

| Shader | Settings |
|---|---|
| `felt` | `dye`, `trim`, `stuffing`, `trim_map`, `wear_map`, `wear` 0-1, `flash` 0-1. The game sets dye, trim, wear and flash. |
| `shield` | `colour`, `amount` 0-1 |
| `bolt` | `colour`, `amount` 0-1. UV.x runs along the bolt. |
| `shot` | `speed`, `wobble` |
| `card_sheen` | `strength` |
| `backdrop` | `top`, `bottom` |

The trim colour is a setting on the root of each `skin.tscn`. The burst effect cuts up whatever `Body` texture you use.

## Effects and sounds

Add `content/fx/<event>.tscn` or `content/sfx/<event>.wav` (or `.ogg`). A scene replaces the drawn placeholder for that event.
If the scene's root script has `func setup(event: Dictionary, colour: Color)`, it is called once. Effects are removed after 3 seconds.

- **Fighting:** `shoot` (dir), `hit` (dir, damage), `shot_wall`, `bounce`, `block`, `reflect`, `chain` (to), `explode` (radius), `burst` (dir), `heal`, `reload`
- **Moving:** `jump`, `air_jump`, `wall_jump`, `land` (speed), `fall`, `spring`, `teleport` (to)
- **Match:** `round_start`, `fight`, `round_end`, `fray_start`, `match_end`, `pick_start`, `pick_move`, `pick`, `pickup_spawn`, `pickup` (kind)

`fx/shot.png` (64 x 64) is the button shot: light grey or white, tinted by player.

## Maps: `content/arenas/`

- `block_denim.png` 192 x 192, nine-slice with 48 px margins. `ledge_ribbon.png` 96 x 28, 14 px margins.
- Each map's root node has its own block, ledge and backdrop textures, so maps can look different.
- Backdrops are 1024 x 512, drawn at 2.2 times size, and must tile sideways. List them back to front.

## Interface: `content/ui/`

- `theme.tres` styles all menus. Set its default font here.
- `card.tscn` is the patch card. Rearrange freely but keep nodes named `Title`, `Text`, `Link` (what it works with), `Icon` and `Sheen`.
- Patch icons: `content/patches/icons/<patch id>.png`, square, 128 px or more. Without one, a tinted button shows.
- Power-ups: `content/pickups/` (`heal`, `damage`, `rapid`, `shield`, `chain`), 96 x 96.

## Map gadgets

- `content/arenas/spring.png`: 96 px wide, bottom edge on the ground. Replaces the drawn spring.
- `content/arenas/portal.png`: square. Replaces the drawn teleporter and is tinted per pair.

## Patch logos

- `content/patches/icons/<patch id>.svg`, 128 px square.
- Edit the SVG, or add a `.png` with the same name, which wins. Turn on mipmaps in its import settings.
- They show on pick cards, the owned list, the score strip and the firing range menu. A new patch only needs a file with its id.

## Weapon weight

- `shoot` and `hit` have `_light` and `_heavy` versions, chosen by how much damage the shot does (under 85% or over 150% of a starting gun). Stronger ones also play lower and louder.
- `tools/make_sfx.gd` makes the placeholder sounds. An `.ogg` with the same name wins over the `.wav`.

## Unlockable skins

- `content/cosmetics/<id>.svg`, or a `.png` with the same name, which wins. 128 px square, drawn at the character image scale. Head items rest on y 112; the others are centred.
- `content/cosmetics/skins.json` sets each name, where it sits (`head`, `eyes`, `mouth`, `neck`) and the goal that opens it. New entries show up in the lobby by themselves.

## Neon theme

The game uses the vaporwave theme (`project.godot` `[fray] theme="neon"`). The sewing art is retired: kept on disk, not maintained. Theme files in `themes/neon/` override the same names in `content/` and `shaders/`. `tools/make_neon_art.sh` and `tools/make_neon_pixels.gd` redraw the placeholder art (they overwrite their own files).
