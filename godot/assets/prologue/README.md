# Prologue production assets

This directory contains the accepted runtime art for the complete Sea of Debris
prologue. It is not limited to the current four-room playable slice.

## Layout

- `backgrounds/` — accepted 16:9 workshop, training-ground, and final-ship scenes.
- `items/` — physical map, Blueprint, scroll states, table, and training target.
- `resonators/` — accepted isolated Resonator sprites with runtime alpha.
- `actors/` — Astyrim's Adventure master and neutral top-down anchor.

The source packages and their inventory are kept in `sprites_new_wave/`. The
runtime copies retain the accepted source dimensions and names. The five
Resonator cutouts received a second chroma-key cleanup on 2026-08-15 to remove
green islands inside handles and gaps. The Green/Celtic variant used a protected
hard-key pass so its intentional green materials were not desaturated.

Astyrim's top-down anchor is the neutral Arena pose. The accepted runtime animation set lives in
`actors/astarim_boss/`: `astarim_move_sheet.png`, `astarim_resonator_action_sheet.png`, and
`astarim_defeat_sheet.png`. These sheets contain only unique action phases and do not duplicate
the neutral anchor frame.

The top-down Arena backgrounds live in `../arena/`: `prologue_training_bg.png` is used by the
three training Arenas, and `prologue_astarim_ship_bg.png` is used by the final Astyrim fight.
The perspective `astarim_training_ground_16x9.png` and `astarim_final_ship_16x9.png` remain
Adventure backgrounds.

## Map disc glow masks

`items/map_disc_glow_masks/` contains sixteen map-sized transparent PNG masks in the stable
disc order used by `MapDocument`. The RGB channels do not define the effect; runtime glow color
and width come from `AlphaMaskGlow`, while only each file's alpha silhouette is significant.
`tools/generate_map_disc_glow_masks.py` reproduces the masks from blockout camera v4
(`eye=[0, -7.0, 13.4]`, `f=4.95`) and aligns the projection to the actual painted map sheet.
The generator also keeps v6-v8 as comparison presets; all variants are registered to the same
sixteen disc centers, so switching a preset changes the silhouette angle without moving the targets.
