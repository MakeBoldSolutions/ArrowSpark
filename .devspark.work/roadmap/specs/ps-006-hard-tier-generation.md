---
id: ps-006
title: Hard-tier level generation
status: active
order: 50
depends_on: [ps-005]
delivery:
  - "PR #28 (3d3a795): 49 generated Master levels (master_generated), 122 to 189 arrows, density 0.85 to 0.91"
  - "PR #31 (630fad8): knot measure (PuzzleAnalyzer.measure_knot) and generator knot ranges"
---

# ps-006: Hard-tier level generation

## Outcome

The generator can produce large, dense boards in the class of the game's hardest levels, and a pack of
them ships.

## Current Reality

As of `630fad8` (2026-11-30): the Master tier holds 49 generated levels before the Reference Knot. They
meet the size and density part of the owner's target (122 to 189 arrows, density 0.85 to 0.91) but not
the knot: 15 to 25 arrows are playable at the start, and about 11 per move through a play (median,
knot measure), against the Reference Knot's 6 at the start and 4.5 per move. The owner has not played
a sample of them.

The knot measure (PR #31) now gives this item a measurable target: generator profiles can range
`knot_open_average` and `knot_tight_share`. The current placement cannot reach a tight knot, so a range
alone only picks the least loose candidate. Scratchpad prototypes (not in the repo) show two placement
methods that can:

- Long-line knots in heart, diamond and star shapes: long arrows first, each placed where it blocks the
  most free arrows, chosen from the innermost free cells. Every seed gave 102 to 114 arrows, average
  length about 13.5, 87 to 93% of the shape full, about 3 to 4.5 open per move. Boards are larger than
  the Reference Knot (58x50 to 75x65 against 46x32).
- Fully forced boards (one legal move every turn): each new arrow crosses the line of the only free
  arrow, with backtracking. 53 to 77 arrows, about two-thirds full; whether one move at a time plays
  as untangling or as a hunt is untested.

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

Depends on ps-005 for tuned recipes and a catalog and gates proven at scale. Open questions: the target
knot band (somewhere between the Reference Knot's 4.5 open per move and fully forced), whether the
knotted method replaces or joins the current Master boards (replacing changes their boards, so saved
bests stop counting), whether shaped boards ship, and how readable the larger boards stay on a phone.

## Completion Expectations

Generated boards meet the agreed profile and are proven solvable. The owner accepts an agreed sample
after playing it on desktop and phone. Gates still finish within their limits.
