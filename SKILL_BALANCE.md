# Skill balance, from bot games

36589 rounds. In each, one side holds the patch and the other does not; same class, same bot skill (0.6).
**Edge** is win rate minus what chance would give (50% in 1v1 and 2v2, 25% free-for-all). Differences under about 3 points are noise.

## How to tweak

- How often a patch is offered: its `rarity` in `content/patches/patches.json`. Weights are `RARITY_WEIGHT` in `sim/tuning.gd`.
- How the skill handicap treats it: its number in `content/patches/balance.json` (above 0 goes to whoever is behind).
- Its effect: its `add` and `mul` in `patches.json`.

Bots can't judge movement, blocking or teamwork the way people do, so patches that need those are probably underrated.

| # | Skill (neon) | Skill (sewing) | Rarity | Held | Won | Lost | Edge | Strength |
|--:|---|---|---|--:|--:|--:|--:|--:|
| 1 | Wide Bore | Coat Button | legendary | 840 | 462 | 378 | +5.0 | +2.81 |
| 2 | Titan Frame | Double Lined | legendary | 838 | 443 | 395 | +2.9 | +1.64 |
| 3 | Fast Capacitor | Quick Hem | legendary | 834 | 440 | 394 | +2.8 | +1.58 |
| 4 | Railslug | Heavy Button | legendary | 834 | 440 | 394 | +2.8 | +1.58 |
| 5 | target_bounce | Target Bounce | mythical | 838 | 442 | 396 | +2.7 | +1.57 |
| 6 | Arc Relay | Static Cling | mythical | 844 | 233 | 611 | +2.6 | +1.50 |
| 7 | Lock On | Pinned Down | mythical | 834 | 430 | 404 | +1.6 | +0.92 |
| 8 | Coolant Flush | Warm Tea | mythical | 842 | 434 | 408 | +1.5 | +0.91 |
| 9 | Micro Rockets | Popper | mythical | 839 | 432 | 407 | +1.5 | +0.88 |
| 10 | Vampire Chip | Bobbin Thief | mythical | 841 | 433 | 408 | +1.5 | +0.88 |
| 11 | Bank Shot | Trick Shot | rare | 834 | 425 | 409 | +1.0 | +0.59 |
| 12 | Compact Chassis | Pocket Size | rare | 834 | 423 | 411 | +0.7 | +0.46 |
| 13 | Smartlink | Magnet Pin | rare | 837 | 424 | 413 | +0.7 | +0.42 |
| 14 | Overclock | Running Stitch | rare | 832 | 421 | 411 | +0.6 | +0.39 |
| 15 | Thrust Reload | Spring Loaded | rare | 839 | 423 | 416 | +0.4 | +0.29 |
| 16 | Shock Boots | Wool Socks | rare | 839 | 423 | 416 | +0.4 | +0.29 |
| 17 | Counter Protocol | Press Stud | rare | 834 | 420 | 414 | +0.4 | +0.26 |
| 18 | Chrome Plating | Extra Stuffing | rare | 825 | 415 | 410 | +0.3 | +0.23 |
| 19 | Last Round | Last Button | rare | 837 | 419 | 418 | +0.1 | +0.09 |
| 20 | Coil Accelerator | Elastic Band | uncommon | 836 | 417 | 419 | -0.1 | +0.00 |
| 21 | Scav Drone | Magpie | uncommon | 840 | 418 | 422 | -0.2 | -0.07 |
| 22 | Longshot | Far Throw | uncommon | 841 | 417 | 424 | -0.4 | -0.17 |
| 23 | Tungsten Rounds | Sharp Needle | uncommon | 842 | 417 | 425 | -0.5 | -0.20 |
| 24 | Scatter Array | Wide Stitch | uncommon | 842 | 416 | 426 | -0.6 | -0.27 |
| 25 | Air Superiority | Drop Stitch | uncommon | 837 | 413 | 424 | -0.7 | -0.30 |
| 26 | Aegis Projector | Big Quilt | uncommon | 844 | 416 | 428 | -0.7 | -0.33 |
| 27 | Lone Wolf | Odd One Out | uncommon | 839 | 203 | 636 | -0.8 | -0.38 |
| 28 | Overshield | Overstuffed | uncommon | 837 | 411 | 426 | -0.9 | -0.43 |
| 29 | bulwark | Bulwark Plating | uncommon | 840 | 412 | 428 | -1.0 | -0.46 |
| 30 | Hardlight Wall | Long Hem | uncommon | 836 | 410 | 426 | -1.0 | -0.47 |
| 31 | Rifled Barrel | Long Thread | common | 833 | 407 | 426 | -1.1 | -0.57 |
| 32 | Minigun Protocol | Sewing Machine | common | 843 | 411 | 432 | -1.2 | -0.62 |
| 33 | Heavyweight | Heavy Hitter | common | 839 | 406 | 433 | -1.6 | -0.82 |
| 34 | toxin_rounds | Toxin Rounds | common | 835 | 404 | 431 | -1.6 | -0.83 |
| 35 | Spike Armour | Loose Pins | common | 841 | 406 | 435 | -1.7 | -0.89 |
| 36 | Ricochet Slugs | Rubber Button | common | 834 | 401 | 433 | -1.9 | -0.99 |
| 37 | Drum Mag | Full Bobbin | common | 842 | 403 | 439 | -2.1 | -1.12 |
| 38 | Nanobots | Self-Mending | common | 830 | 396 | 434 | -2.3 | -1.20 |
| 39 | Nano Link | Shared Thread | common | 843 | 402 | 441 | -2.3 | -1.21 |
| 40 | Salvage Rig | Scrap Bag | common | 843 | 190 | 653 | -2.5 | -1.29 |
| 41 | Auto Loader | Quick Thread | common | 844 | 401 | 443 | -2.5 | -1.31 |
| 42 | Jet Boots | Spring Heel | common | 841 | 399 | 442 | -2.6 | -1.35 |
| 43 | phase_rounds | Phase Rounds | common | 841 | 389 | 452 | -3.7 | -2.00 |
