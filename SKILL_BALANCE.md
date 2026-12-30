# Skill balance, from bot games

35459 rounds. In each, one side holds the patch and the other does not; same class, same bot skill (0.6).
**Edge** is win rate minus what chance would give (50% in 1v1 and 2v2, 25% free-for-all). Differences under about 3 points are noise.

## How to tweak

- How often a patch is offered: its `rarity` in `content/patches/patches.json`. Weights are `RARITY_WEIGHT` in `sim/tuning.gd`.
- How the skill handicap treats it: its number in `content/patches/balance.json` (above 0 goes to whoever is behind).
- Its effect: its `add` and `mul` in `patches.json`.

Bots can't judge movement, blocking or teamwork the way people do, so patches that need those are probably underrated.

| # | Skill (neon) | Skill (sewing) | Rarity | Held | Won | Lost | Edge | Strength |
|--:|---|---|---|--:|--:|--:|--:|--:|
| 1 | Last Round | Last Button | legendary | 823 | 441 | 382 | +3.6 | +1.94 |
| 2 | Titan Frame | Double Lined | legendary | 820 | 429 | 391 | +2.3 | +1.25 |
| 3 | Arc Relay | Static Cling | legendary | 820 | 224 | 596 | +2.3 | +1.25 |
| 4 | Cryo Gel | Sticky Tape | legendary | 818 | 426 | 392 | +2.1 | +1.12 |
| 5 | Mag Anchors | Curtain Weights | mythical | 815 | 424 | 391 | +2.0 | +1.10 |
| 6 | Shock Boots | Wool Socks | mythical | 819 | 425 | 394 | +1.9 | +1.02 |
| 7 | Vampire Chip | Bobbin Thief | mythical | 821 | 425 | 396 | +1.8 | +0.96 |
| 8 | Overclock | Running Stitch | mythical | 821 | 425 | 396 | +1.8 | +0.96 |
| 9 | Tungsten Rounds | Sharp Needle | mythical | 820 | 424 | 396 | +1.7 | +0.92 |
| 10 | Rifled Barrel | Long Thread | mythical | 820 | 422 | 398 | +1.5 | +0.79 |
| 11 | Aegis Projector | Big Quilt | rare | 822 | 421 | 401 | +1.2 | +0.66 |
| 12 | Spike Armour | Loose Pins | rare | 819 | 419 | 400 | +1.2 | +0.63 |
| 13 | Smartlink | Magnet Pin | rare | 819 | 418 | 401 | +1.0 | +0.56 |
| 14 | Bank Shot | Trick Shot | rare | 821 | 419 | 402 | +1.0 | +0.56 |
| 15 | Fast Capacitor | Quick Hem | rare | 817 | 416 | 401 | +0.9 | +0.50 |
| 16 | Thermal Bomb | Tinderbox | rare | 821 | 212 | 609 | +0.8 | +0.45 |
| 17 | Drum Mag | Full Bobbin | rare | 823 | 417 | 406 | +0.7 | +0.36 |
| 18 | Micro Rockets | Popper | rare | 820 | 415 | 405 | +0.6 | +0.33 |
| 19 | Heavyweight | Heavy Hitter | rare | 817 | 413 | 404 | +0.6 | +0.30 |
| 20 | Compact Chassis | Pocket Size | uncommon | 819 | 414 | 405 | +0.5 | +0.30 |
| 21 | Overshield | Overstuffed | uncommon | 818 | 413 | 405 | +0.5 | +0.27 |
| 22 | Chrome Plating | Extra Stuffing | uncommon | 820 | 414 | 406 | +0.5 | +0.27 |
| 23 | Thrust Reload | Spring Loaded | uncommon | 819 | 413 | 406 | +0.4 | +0.23 |
| 24 | Nano Link | Shared Thread | uncommon | 823 | 415 | 408 | +0.4 | +0.23 |
| 25 | Lock On | Pinned Down | uncommon | 823 | 415 | 408 | +0.4 | +0.23 |
| 26 | Railslug | Heavy Button | uncommon | 819 | 409 | 410 | -0.1 | -0.03 |
| 27 | Coolant Flush | Warm Tea | uncommon | 821 | 409 | 412 | -0.2 | -0.09 |
| 28 | Air Superiority | Drop Stitch | uncommon | 822 | 407 | 415 | -0.5 | -0.26 |
| 29 | Accelerant | Dry Lint | uncommon | 820 | 406 | 414 | -0.5 | -0.26 |
| 30 | Hardlight Wall | Long Hem | uncommon | 812 | 402 | 410 | -0.5 | -0.26 |
| 31 | Scav Drone | Magpie | common | 819 | 401 | 418 | -1.0 | -0.56 |
| 32 | Auto Loader | Quick Thread | common | 824 | 402 | 422 | -1.2 | -0.65 |
| 33 | Jet Boots | Spring Heel | common | 819 | 398 | 421 | -1.4 | -0.75 |
| 34 | Wide Bore | Coat Button | common | 815 | 396 | 419 | -1.4 | -0.76 |
| 35 | Counter Protocol | Press Stud | common | 818 | 397 | 421 | -1.5 | -0.79 |
| 36 | Nanobots | Self-Mending | common | 818 | 396 | 422 | -1.6 | -0.85 |
| 37 | Ricochet Slugs | Rubber Button | common | 825 | 396 | 429 | -2.0 | -1.07 |
| 38 | Salvage Rig | Scrap Bag | common | 820 | 185 | 635 | -2.4 | -1.31 |
| 39 | Plasma Core | Hot Iron | common | 824 | 391 | 433 | -2.5 | -1.37 |
| 40 | Minigun Protocol | Sewing Machine | common | 824 | 390 | 434 | -2.7 | -1.44 |
| 41 | Lone Wolf | Odd One Out | common | 819 | 182 | 637 | -2.8 | -1.49 |
| 42 | Coil Accelerator | Elastic Band | common | 824 | 377 | 447 | -4.2 | -2.29 |
| 43 | Scatter Array | Wide Stitch | common | 821 | 365 | 456 | -5.5 | -2.99 |

## Skill handicap tuning

A strong bot (0.95) against a weak one (0.25), first to 5, about 500 matches per row. The weak bot's hands lean to strong patches, the strong bot's to weak ones.

| Gain | Matches | Weak bot wins matches | Weak bot wins rounds | Weak bot's Elo gap |
|--:|--:|--:|--:|--:|
| 0 (off) | 500 | 43.2% | 47.4% | -18 |
| 0.5 | 498 | 40.0% | 46.5% | -24 |
| 1 | 495 | 45.1% | 47.7% | -16 |
| 2 | 493 | 50.9% | 49.3% | -5 |
| 3.5 | 491 | 61.5% | 53.4% | +24 |
| 6 | 488 | 64.1% | 54.5% | +31 |

**Chosen gain: 2** (`SKILL_GAIN` in `sim/tuning.gd`). Match results are only good to about ±4 points.

Caveat: these two bots are closer in ability than their settings suggest (43% with no help), so this is tuned for a small gap. A much better human will still win; raise the gain if so.

The patch ranking above was measured before bounces began losing speed, so Ricochet Slugs and Bank Shot may now be weaker than shown.
