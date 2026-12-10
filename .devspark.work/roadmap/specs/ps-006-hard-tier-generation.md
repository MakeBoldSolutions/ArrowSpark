---
id: ps-006
title: Hard-tier level generation
status: active
order: 50
depends_on: [ps-005]
delivery:
  - "PR #28 (3d3a795): 49 generated Master levels (master_generated), 122 to 189 arrows, density 0.85 to 0.91"
  - "PR #31 (630fad8): knot measure (PuzzleAnalyzer.measure_knot) and generator knot ranges"
  - "PR #33 (45dc94a): generator knot method (gen3, eight shapes) and 16 shaped knots in Master (master_knots)"
---

# ps-006: Hard-tier level generation

## Outcome

The generator can produce large, dense boards in the class of the game's hardest levels, and a pack of
them ships.

## Current Reality

As of `16cd762` (2026-12-10, levels unchanged since `45dc94a`): the Master tier holds 49 summit levels, then 16 shaped knots, then the
Reference Knot. The summit levels
meet the size and density part of the owner's target (122 to 189 arrows, density 0.85 to 0.91) but not
the knot: 15 to 25 arrows are playable at the start, and about 11 per move through a play (median,
knot measure), against the Reference Knot's 6 at the start and 4.5 per move. The owner has not played
a sample of them.

The knot measure (PR #31) gives this item a measurable target: generator profiles can range
`knot_open_average` and `knot_tight_share`. Spread placement cannot reach a tight knot, so the
generator now has a knot method (scheme gen3, PR #33, owner request 2026-11-30): long arrows first, each placed where it blocks the most free arrows, chosen from the
innermost free cells, inside one of eight shapes (rectangle, circle, hexagon, cross, diamond, heart,
star, arrowhead). `master_knots.json` adds 16 of them to Master (two per shape, joining rather than
replacing, owner decision 2026-11-30), between the summit boards and the Reference Knot: 100 to 124
arrows, arrow length up to 10, boards 37x31 to 68x59, and 1.5 to 4.3 open arrows per move (Square
Knot 1.45, mostly forced). Profiles ask for at most 4.0 open per move, the star 4.5. Master now holds
66 levels and the catalog 204; the puzzle gate takes about 6 minutes (catalog check about 87 s of its
180 s limit). The real-scene layout check plays all 16 through the game scene. The owner has not
played them yet; the site's evidence page records that as not performed.

A scratchpad prototype (not in the repo) also built fully forced boards (one legal move every turn):
each new arrow crosses the line of the only free arrow, with backtracking. 53 to 77 arrows, about
two-thirds full; whether one move at a time plays as untangling or as a hunt is untested.

Shapes need no rule or pack-format change: arrows only use cells inside the shape, and the rest of the
board stays empty.

## Scope and Independence

In scope: generation methods that reach an agreed hard-tier profile, and one shipped pack of those
boards.

Out of scope: rule changes, and generation at runtime in the game.

Standalone boundary: with later items canceled, the game has a hard-tier pack and its existing packs
are untouched.

## Future Health

The generator stays developer tooling and measures only through `PuzzleSolver` and `PuzzleAnalyzer`.
Dense boards are where solver and analyzer time grows fastest, so generation and gate time need
measuring as part of the work.

## Dependencies and Decisions

Owner decision (2026-11-09): this item delivers the Master tier of the graduated catalog: more than 100
arrows at near 100% density. That answers the open question below on how close to the Reference
Knot the tier should reach (essentially as dense as it), so what remains open is how readable such
boards stay on a phone. The tier structure and its other tiers come from ps-005.

Depends on ps-005 for tuned recipes and a catalog and gates proven at scale. Answered 2026-11-30:
knotted boards join Master as their own pack, and shaped boards ship. Open questions: the target knot
band (the pack sits between 1.5 and 4.3 open per move; fully forced is untested in play), whether the
summit boards stay once knots exist, and how readable the larger shaped boards (up to 68x59, much of
it empty) stay on a phone.

## Completion Expectations

Generated boards meet the agreed profile and are proven solvable. The owner accepts an agreed sample
after playing it on desktop and phone. Gates still finish within their limits.
