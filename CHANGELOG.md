# Changelog

All notable changes to ArrowSpark are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- 49 generated Master levels (`master_generated.json`), 122 to 189 arrows, ahead of the
  Reference Knot. Advanced and Expert now hold 50 levels each (Master grows to 66 with the
  shaped knots below).
- Ski-run level names: every Advanced, Expert and Master level except Dense Weave, Almost a
  Knot and the Reference Knot has a punny name from `tests/level_names.py`.
- A knot measure for developers: `PuzzleAnalyzer.measure_knot` counts the open arrows at every
  move across twelve seeded random plays (average open, open share, share of moves with three
  or fewer open). Generator profiles can range it with `knot_open_average` and
  `knot_tight_share`, and the developer structural report prints it. No gameplay change.
- 16 shaped knots in Master (`master_knots.json`), between the generated Master levels and
  the Reference Knot: long-line knots of 100 to 124 arrows in eight shapes (rectangle,
  circle, hexagon, cross, diamond, heart, star, arrowhead), with 1.5 to 4.3 open arrows per
  move against about 11 on the other generated Master boards and 4.5 on the Reference Knot. Master now holds 66 levels and the catalog 204.
- A knot method for the level generator (scheme gen3, `placement.method: "knot"`): long lines
  first, each placed where it blocks the most free arrows, inside a chosen shape. Developer
  tooling only; existing generated boards are unchanged.

### Changed

- The generated Advanced and Expert levels are rebuilt as full as their boards allow
  (density 0.84 to 0.92), with two more Advanced and three more Expert levels. Their boards
  changed, so best results saved on them before this release are kept but no longer count.
- The puzzle regression launcher retries one known Godot 4.4 crash in its headless import step
  (progress dialog errors, then signal 11) up to twice, with a CI warning each time. Any other
  failure still fails the run. Developer tooling only.

## [0.1.0] - 2026-11-29

First tracked release.

### Added

- Arrow puzzle game for Godot 4.4: a board of multi-cell arrows, each with a head, a direction and
  an ordered tail, that fly off the board when their path is clear. Departure follows the arrow's
  own path, and arrows are drawn as continuous shapes.
- A deterministic rules core (`PuzzleState`, `PuzzleSolver`, `PuzzleAnalyzer`) separate from scenes
  and input, with a solver that proves each level is solvable and an analyzer that measures
  structure and dependency depth.
- 134 levels in five difficulty tiers (Getting Started, Intermediate, Advanced, Expert, Master),
  stored as JSON level packs under `levels/` and checked by the pack format audit. Many are
  produced by a seeded, reproducible level generator and rebuilt with
  `tests/run_level_pack_build.py`.
- Open Move assist and a scoring formula, with a per-session scoreboard.
- Large zoomable board with mouse and keyboard, and modeless touch gestures: tap to act, one-finger
  drag to pan, two-finger pinch to zoom.
- Local player profile with no sign-in: a name, finished levels, best result per level and simple
  play counts, saved on the device only. Includes Continue, a Profile menu and "Best N of M" in
  Level Select.
- Static showcase site in `web/` (Astro, TypeScript) with the game embedded as a Godot Web export,
  admission rules for desktop and touch devices, and the project's build story.
- Headless regression gates: `tests/run_puzzle_regressions.py` and `tests/run_regressions.py`.

### Known limitations

- The mobile web beta has been verified on one real Android phone (Chrome), in both orientations.
  iPhone and other devices and browsers are untested.
- Progress on the web is kept in browser storage and is never sent anywhere.
