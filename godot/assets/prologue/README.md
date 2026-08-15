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

Astyrim's top-down anchor is the neutral Arena pose. Future `move`,
`resonator_action`, and `defeat` sheets must not duplicate that neutral frame.
